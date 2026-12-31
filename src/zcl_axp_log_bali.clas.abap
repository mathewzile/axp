CLASS zcl_axp_log_bali DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_log_sink.

    METHODS constructor
      IMPORTING object    TYPE csequence DEFAULT `ZAXP_LOG`
                subobject TYPE csequence DEFAULT `REQUEST`.

  PRIVATE SECTION.
    DATA object TYPE string.
    DATA subobject TYPE string.
ENDCLASS.



CLASS zcl_axp_log_bali IMPLEMENTATION.

  METHOD constructor.
    me->object = object.
    me->subobject = subobject.
  ENDMETHOD.


  METHOD zif_axp_log_sink~write.
    TRY.
        DATA(log) = cl_bali_log=>create_with_header(
          header = cl_bali_header_setter=>create( object      = CONV #( object )
                                                  subobject   = CONV #( subobject )
                                                  external_id = CONV #( entry-request_id ) ) ).
        log->add_item( cl_bali_free_text_setter=>create(
          severity = COND #( WHEN entry-status >= 500 THEN if_bali_constants=>c_severity_error
                             WHEN entry-status >= 400 THEN if_bali_constants=>c_severity_warning
                             ELSE if_bali_constants=>c_severity_information )
          text     = CONV #( |{ entry-method } { entry-path } { entry-status } { entry-duration_ms }ms { entry-error }| ) ) ).
        cl_bali_log_db=>get_instance( )->save_log( log ).
      CATCH cx_bali_runtime ##NO_HANDLER.
        " a request must not fail because it could not be logged
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
