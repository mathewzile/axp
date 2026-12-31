CLASS zcl_axp_mw_etag DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
    INTERFACES zif_axp_before_send.
    INTERFACES zif_axp_passive.
ENDCLASS.



CLASS zcl_axp_mw_etag IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    res->on_before_send( me ).
    next->call( ).
  ENDMETHOD.


  METHOD zif_axp_before_send~before_send.
    DATA(method) = req->get_method( ).
    IF res->get_status( ) <> 200 OR ( method <> `GET` AND method <> `HEAD` ).
      RETURN.
    ENDIF.
    DATA(body) = res->get_body( ).
    IF body IS INITIAL.
      RETURN.
    ENDIF.

    DATA hash TYPE string.
    TRY.
        cl_abap_message_digest=>calculate_hash_for_raw( EXPORTING if_algorithm     = `SHA1`
                                                                  if_data          = body
                                                        IMPORTING ef_hashb64string = hash ).
      CATCH cx_abap_message_digest.
        RETURN.
    ENDTRY.

    " a handler that set its own ETag (an entity version) knows better than a hash of the body
    IF res->get_header( `etag` ) IS NOT INITIAL.
      RETURN.
    ENDIF.
    DATA(tag) = |W/"{ hash }"|.
    res->set( name = `etag` value = tag ).
    DATA(known) = req->header( `if-none-match` ).
    IF known = `*` OR contains( val = known sub = tag ).
      res->status( 304 ).
      res->replace_body( VALUE #( ) ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
