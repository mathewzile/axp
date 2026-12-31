"! Entry point for an HTTP Service handler class
CLASS zcl_axp_cloud DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CLASS-METHODS serve
      IMPORTING setup    TYPE REF TO zif_axp_app_setup
                request  TYPE REF TO if_web_http_request
                response TYPE REF TO if_web_http_response
                "! Shows error details and adds GET /_routes; not for production
                dev_mode TYPE abap_bool DEFAULT abap_false
                "! CSRF protection for all changing requests; see zcl_axp_app=>create( )
                csrf     TYPE abap_bool DEFAULT abap_true.
ENDCLASS.



CLASS zcl_axp_cloud IMPLEMENTATION.

  METHOD serve.
    zcl_axp_app=>create( setup    = setup
                         dev_mode = dev_mode
                         csrf     = csrf
      )->handle( NEW zcl_axp_adapter_cloud( request  = request
                                            response = response ) ).
  ENDMETHOD.

ENDCLASS.
