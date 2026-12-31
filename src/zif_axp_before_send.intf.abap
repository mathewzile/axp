INTERFACE zif_axp_before_send
  PUBLIC .

  "! Called after the pipeline and the rollback; status, headers and body may still change
  METHODS before_send
    IMPORTING req TYPE REF TO zif_axp_request
              res TYPE REF TO zif_axp_response.
ENDINTERFACE.
