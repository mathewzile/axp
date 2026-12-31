"! Runs requests through the whole pipeline without HTTP:
"! client->get( `/orders/1` )->expect_status( 200 )
CLASS zcl_axp_test_client DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  FOR TESTING.

  PUBLIC SECTION.
    "! csrf_token: send a valid CSRF token with every request that names none, so that
    "! tests are about the handlers; switch off to test the protection itself
    METHODS constructor
      IMPORTING app_setup   TYPE REF TO zif_axp_app_setup
                transaction TYPE REF TO zif_axp_transaction OPTIONAL
                csrf_token  TYPE abap_bool DEFAULT abap_true.

    METHODS request
      IMPORTING method        TYPE string
                url           TYPE string
                body          TYPE string OPTIONAL
                headers       TYPE zif_axp_adapter=>ty_fields OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.

    METHODS get
      IMPORTING url           TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS post
      IMPORTING url           TYPE string
                body          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.

  PRIVATE SECTION.
    DATA app_setup TYPE REF TO zif_axp_app_setup.
    DATA transaction TYPE REF TO zif_axp_transaction.
    DATA csrf_token TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_test_client IMPLEMENTATION.

  METHOD constructor.
    me->app_setup = app_setup.
    me->transaction = transaction.
    me->csrf_token = csrf_token.
  ENDMETHOD.


  METHOD request.
    SPLIT url AT `?` INTO DATA(path) DATA(query).
    DATA(sent) = headers.
    IF csrf_token = abap_true AND NOT line_exists( sent[ name = `x-csrf-token` ] ).
      INSERT VALUE #( name = `x-csrf-token` value = `valid` ) INTO TABLE sent.
    ENDIF.
    DATA(adapter) = NEW zcl_axp_adapter_fake( method  = method
                                              path    = path
                                              query   = query
                                              body    = body
                                              headers = sent ).
    zcl_axp_app=>create( setup = app_setup transaction = transaction )->handle( adapter ).
    result = NEW #( status  = adapter->status
                    body    = adapter->response_text
                    headers = adapter->response_headers ).
  ENDMETHOD.


  METHOD get.
    result = request( method = `GET` url = url ).
  ENDMETHOD.


  METHOD post.
    result = request( method = `POST` url = url body = body ).
  ENDMETHOD.

ENDCLASS.
