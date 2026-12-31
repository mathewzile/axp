CLASS zcx_axp_framework_error DEFINITION
  PUBLIC
  INHERITING FROM cx_no_check
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    DATA message TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING message  TYPE string
                previous LIKE previous OPTIONAL.

    METHODS if_message~get_text REDEFINITION.

  PRIVATE SECTION.
ENDCLASS.



CLASS zcx_axp_framework_error IMPLEMENTATION.

  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->message = message.
  ENDMETHOD.

  METHOD if_message~get_text.
    result = message.
  ENDMETHOD.

ENDCLASS.
