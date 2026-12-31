CLASS zcl_axp_mw_gzip DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
    INTERFACES zif_axp_before_send.
    INTERFACES zif_axp_passive.

    METHODS constructor
      IMPORTING min_bytes TYPE i.

  PRIVATE SECTION.
    DATA min_bytes TYPE i.
ENDCLASS.



CLASS zcl_axp_mw_gzip IMPLEMENTATION.

  METHOD constructor.
    me->min_bytes = min_bytes.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    res->on_before_send( me ).
    next->call( ).
  ENDMETHOD.


  METHOD zif_axp_before_send~before_send.
    DATA(status) = res->get_status( ).
    IF status = 204 OR status = 304
       OR NOT contains( val = req->header( `accept-encoding` ) sub = `gzip` case = abap_false )
       OR res->get_header( `content-encoding` ) IS NOT INITIAL.
      RETURN.
    ENDIF.
    DATA(body) = res->get_body( ).
    IF xstrlen( body ) < min_bytes.
      RETURN.
    ENDIF.
    DATA compressed TYPE xstring.
    TRY.
        cl_abap_gzip=>compress_binary_with_header( EXPORTING raw_in   = body
                                                   IMPORTING gzip_out = compressed ).
      CATCH cx_parameter_invalid_range cx_sy_buffer_overflow cx_sy_compression_error.
        " send it uncompressed
        RETURN.
    ENDTRY.
    res->set( name = `content-encoding` value = `gzip` ).
    " keep what content negotiation has put there
    DATA(vary) = res->get_header( `vary` ).
    res->set( name  = `vary`
              value = COND #( WHEN vary IS INITIAL THEN `accept-encoding` ELSE |{ vary }, accept-encoding| ) ).
    res->replace_body( compressed ).
  ENDMETHOD.

ENDCLASS.
