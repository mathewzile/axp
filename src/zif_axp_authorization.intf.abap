INTERFACE zif_axp_authorization
  PUBLIC .

  "! Implemented by the application: ABAP Cloud needs a literal authorization object in
  "! AUTHORITY-CHECK. The request gives access to route parameters for instance checks.
  METHODS is_authorized
    IMPORTING req           TYPE REF TO zif_axp_request
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
