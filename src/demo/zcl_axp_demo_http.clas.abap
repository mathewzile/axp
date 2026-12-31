CLASS zcl_axp_demo_http DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_http_service_extension.
ENDCLASS.



CLASS zcl_axp_demo_http IMPLEMENTATION.

  METHOD if_http_service_extension~handle_request.
    " the handler class of the HTTP service ZAXP_DEMO_HTTP
    zcl_axp_cloud=>serve( setup    = NEW zcl_axp_demo_routes( )
                          request  = request
                          response = response
                          " a demo on a development system: error details and GET /_routes
                          dev_mode = abap_true ).
  ENDMETHOD.

ENDCLASS.
