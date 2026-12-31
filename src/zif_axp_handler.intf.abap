INTERFACE zif_axp_handler
  PUBLIC .

  METHODS handle
    IMPORTING req  TYPE REF TO zif_axp_request
              res  TYPE REF TO zif_axp_response
              next TYPE REF TO zif_axp_next
    RAISING   zcx_axp_http_error.
ENDINTERFACE.
