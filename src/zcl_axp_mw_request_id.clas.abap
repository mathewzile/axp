CLASS zcl_axp_mw_request_id DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
    INTERFACES zif_axp_passive.
ENDCLASS.



CLASS zcl_axp_mw_request_id IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    " a caller's id is kept only if it is harmless to repeat in a header and a log
    DATA(id) = req->header( `x-request-id` ).
    IF NOT matches( val = id pcre = `[A-Za-z0-9._-]{1,64}` ).
      TRY.
          id = xco_cp=>uuid( )->value.
        CATCH cx_xco_runtime_exception INTO DATA(error).
          RAISE EXCEPTION NEW zcx_axp_framework_error( message = `No UUID available` previous = error ).
      ENDTRY.
    ENDIF.
    req->set_data( key = `axp_request_id` value = NEW string( id ) ).
    res->set( name = `x-request-id` value = id ).
    next->call( ).
  ENDMETHOD.

ENDCLASS.
