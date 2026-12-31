CLASS zcl_axp DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CLASS-METHODS method
      IMPORTING obj           TYPE REF TO object
                meth          TYPE csequence
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
ENDCLASS.



CLASS zcl_axp IMPLEMENTATION.

  METHOD method.
    result = NEW zcl_axp_method_handler( obj = obj meth = meth ).
  ENDMETHOD.

ENDCLASS.
