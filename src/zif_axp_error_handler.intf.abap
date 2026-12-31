INTERFACE zif_axp_error_handler
  PUBLIC .

  METHODS handle_error
    IMPORTING error TYPE REF TO cx_root
              req   TYPE REF TO zif_axp_request
              res   TYPE REF TO zif_axp_response
              next  TYPE REF TO zif_axp_next.
ENDINTERFACE.
