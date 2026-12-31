CLASS zcl_axp_mw_auth DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    METHODS constructor
      IMPORTING authorization TYPE REF TO zif_axp_authorization.

  PRIVATE SECTION.
    DATA authorization TYPE REF TO zif_axp_authorization.
ENDCLASS.



CLASS zcl_axp_mw_auth IMPLEMENTATION.

  METHOD constructor.
    me->authorization = authorization.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    IF authorization->is_authorized( req ) = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>forbidden( message = `Not authorized` ).
    ENDIF.
    next->call( ).
  ENDMETHOD.

ENDCLASS.
