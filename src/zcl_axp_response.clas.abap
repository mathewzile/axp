"! Buffers the response until the pipeline has finished, then flushes it to the adapter
CLASS zcl_axp_response DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_response.

    "! The request is only needed for format( )
    METHODS constructor
      IMPORTING req TYPE REF TO zif_axp_request OPTIONAL.

    METHODS flush
      IMPORTING adapter   TYPE REF TO zif_axp_adapter
                omit_body TYPE abap_bool DEFAULT abap_false.

    METHODS run_hooks
      IMPORTING req TYPE REF TO zif_axp_request.

    "! Takes over headers and hooks when an error replaces a half-built response
    METHODS adopt
      IMPORTING from TYPE REF TO zcl_axp_response.

  PRIVATE SECTION.
    DATA hooks TYPE STANDARD TABLE OF REF TO zif_axp_before_send WITH EMPTY KEY.
    DATA sending TYPE abap_bool.
    DATA status_code TYPE i VALUE 200.
    DATA headers TYPE zif_axp_adapter=>ty_fields.
    DATA body_text TYPE string.
    DATA body_binary TYPE xstring.
    DATA is_binary TYPE abap_bool.
    DATA finished TYPE abap_bool.
    DATA request TYPE REF TO zif_axp_request.

    METHODS assert_open.
ENDCLASS.



CLASS zcl_axp_response IMPLEMENTATION.

  METHOD constructor.
    request = req.
  ENDMETHOD.


  METHOD zif_axp_response~format.
    IF request IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `format( ) needs the request` ).
    ENDIF.
    result = request->accepts( types ).
    zif_axp_response~set( name = `vary` value = `accept` ).
    IF result IS INITIAL.
      RAISE EXCEPTION NEW zcx_axp_http_error(
        status  = 406
        code    = `NOT_ACCEPTABLE`
        message = |Available: { concat_lines_of( table = types sep = `, ` ) }| ).
    ENDIF.
    zif_axp_response~type( COND #( WHEN result CP `text/*` OR result = `application/json`
                                   THEN |{ result }; charset=utf-8|
                                   ELSE result ) ).
  ENDMETHOD.


  METHOD run_hooks.
    sending = abap_true.
    DATA(index) = lines( hooks ).
    WHILE index > 0.
      hooks[ index ]->before_send( req = req res = me ).
      index = index - 1.
    ENDWHILE.
  ENDMETHOD.


  METHOD adopt.
    headers = from->headers.
    hooks = from->hooks.
    " the old body is gone, so is its type
    DELETE headers WHERE name = `content-type`.
  ENDMETHOD.


  METHOD zif_axp_response~on_before_send.
    INSERT hook INTO TABLE hooks.
  ENDMETHOD.


  METHOD zif_axp_response~get_header.
    result = VALUE #( headers[ name = to_lower( name ) ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD zif_axp_response~get_body.
    IF is_binary = abap_true.
      result = body_binary.
    ELSEIF body_text IS NOT INITIAL.
      result = cl_abap_conv_codepage=>create_out( )->convert( body_text ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_response~replace_body.
    IF sending = abap_false.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `The body can only be replaced before sending` ).
    ENDIF.
    body_binary = data.
    CLEAR body_text.
    is_binary = abap_true.
  ENDMETHOD.


  METHOD assert_open.
    IF finished = abap_true AND sending = abap_false.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `The response has already been sent` ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_response~status.
    assert_open( ).
    status_code = code.
    result = me.
  ENDMETHOD.


  METHOD zif_axp_response~set.
    assert_open( ).
    DATA(key) = to_lower( name ).
    DELETE headers WHERE name = key.
    INSERT VALUE #( name = key value = value ) INTO TABLE headers.
    result = me.
  ENDMETHOD.


  METHOD zif_axp_response~type.
    result = zif_axp_response~set( name = `content-type` value = content_type ).
  ENDMETHOD.


  METHOD zif_axp_response~send.
    assert_open( ).
    IF NOT line_exists( headers[ name = `content-type` ] ).
      zif_axp_response~type( `text/plain; charset=utf-8` ).
    ENDIF.
    body_text = text.
    finished = abap_true.
  ENDMETHOD.


  METHOD zif_axp_response~send_binary.
    assert_open( ).
    IF NOT line_exists( headers[ name = `content-type` ] ).
      zif_axp_response~type( `application/octet-stream` ).
    ENDIF.
    body_binary = data.
    is_binary = abap_true.
    finished = abap_true.
  ENDMETHOD.


  METHOD zif_axp_response~json.
    zif_axp_response~type( `application/json; charset=utf-8` ).
    zif_axp_response~send( zcl_axp_json=>stringify( data ) ).
  ENDMETHOD.


  METHOD zif_axp_response~redirect.
    zif_axp_response~status( code ).
    zif_axp_response~set( name = `location` value = url ).
    zif_axp_response~end( ).
  ENDMETHOD.


  METHOD zif_axp_response~end.
    assert_open( ).
    finished = abap_true.
  ENDMETHOD.


  METHOD zif_axp_response~get_status.
    result = status_code.
  ENDMETHOD.


  METHOD zif_axp_response~is_finished.
    result = finished.
  ENDMETHOD.


  METHOD flush.
    adapter->set_status( status_code ).
    LOOP AT headers INTO DATA(header).
      adapter->set_header( name = header-name value = header-value ).
    ENDLOOP.
    IF omit_body = abap_true.
      RETURN.
    ENDIF.
    IF is_binary = abap_true AND body_binary IS INITIAL.
      RETURN.
    ENDIF.
    IF is_binary = abap_true.
      adapter->set_body_binary( body_binary ).
    ELSEIF body_text IS NOT INITIAL.
      adapter->set_body_text( body_text ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
