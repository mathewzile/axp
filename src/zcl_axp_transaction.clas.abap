"! The server commits before it sends a response, so a failed request must roll back
CLASS zcl_axp_transaction DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.



CLASS zcl_axp_transaction IMPLEMENTATION.

  METHOD zif_axp_transaction~rollback.
    ROLLBACK WORK.
  ENDMETHOD.

ENDCLASS.
