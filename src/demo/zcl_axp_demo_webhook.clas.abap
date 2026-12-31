"! Receives a webhook. zcl_axp_mw=>signature( ) in front of it proves the sender, and the
"! path is exempt from the CSRF protection, which a webhook cannot pass.
CLASS zcl_axp_demo_webhook DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.



CLASS zcl_axp_demo_webhook IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    res->status( 202 )->end( ).
  ENDMETHOD.

ENDCLASS.
