CLASS zcl_axp_mw_csrf DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.



CLASS zcl_axp_mw_csrf IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    DATA(method) = req->get_method( ).
    IF method = `GET` OR method = `HEAD` OR method = `OPTIONS`.
      IF to_lower( req->header( `x-csrf-token` ) ) = `fetch`.
        req->check_csrf( ).
      ENDIF.
    ELSEIF req->check_csrf( ) = abap_false.
      res->set( name = `x-csrf-token` value = `Required` ).
      RAISE EXCEPTION zcx_axp_http_error=>forbidden( message = `CSRF token missing or invalid` ).
    ENDIF.
    next->call( ).
  ENDMETHOD.

ENDCLASS.
