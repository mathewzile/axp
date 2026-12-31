CLASS zcl_axp_mw_logger DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
    INTERFACES zif_axp_before_send.
    INTERFACES zif_axp_passive.

    METHODS constructor
      IMPORTING sink       TYPE REF TO zif_axp_log_sink
                min_status TYPE i.

  PRIVATE SECTION.
    DATA sink TYPE REF TO zif_axp_log_sink.
    DATA min_status TYPE i.
    DATA started TYPE utclong.

    METHODS text_of
      IMPORTING req           TYPE REF TO zif_axp_request
                key           TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_axp_mw_logger IMPLEMENTATION.

  METHOD constructor.
    me->sink = sink.
    me->min_status = min_status.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    started = utclong_current( ).
    res->on_before_send( me ).
    next->call( ).
  ENDMETHOD.


  METHOD zif_axp_before_send~before_send.
    IF res->get_status( ) < min_status.
      RETURN.
    ENDIF.
    " the path only: query strings and bodies may hold personal data or secrets
    sink->write( VALUE #(
      request_id  = text_of( req = req key = `axp_request_id` )
      method      = req->get_method( )
      path        = req->get_path( )
      status      = res->get_status( )
      duration_ms = utclong_diff( high = utclong_current( ) low = started ) * 1000
      error       = text_of( req = req key = `axp_error` ) ) ).
  ENDMETHOD.


  METHOD text_of.
    DATA(data) = req->get_data( key ).
    IF data IS BOUND.
      DATA text TYPE REF TO string.
      text ?= data.
      result = text->*.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
