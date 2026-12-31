INTERFACE zif_axp_lifecycle
  PUBLIC .

  "! After the setup, before the first middleware. Raising here answers with an error.
  METHODS on_request_start DEFAULT IGNORE
    IMPORTING req TYPE REF TO zif_axp_request
              res TYPE REF TO zif_axp_response.
  "! After all middleware hooks; status, headers and body can still change
  METHODS on_before_send DEFAULT IGNORE
    IMPORTING req TYPE REF TO zif_axp_request
              res TYPE REF TO zif_axp_response.
  "! After the response was handed to the platform; errors here are ignored
  METHODS on_request_end DEFAULT IGNORE
    IMPORTING req TYPE REF TO zif_axp_request
              res TYPE REF TO zif_axp_response.

ENDINTERFACE.
