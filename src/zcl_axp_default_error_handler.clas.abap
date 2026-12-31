"! Writes the OData v4 error shape. Unknown exceptions become a generic 500.
CLASS zcl_axp_default_error_handler DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_error_handler.

    METHODS constructor
      IMPORTING expose_details TYPE abap_bool DEFAULT abap_false.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_error,
        code    TYPE string,
        message TYPE string,
        target  TYPE string,
        details TYPE zcx_axp_http_error=>ty_details,
      END OF ty_error,
      BEGIN OF ty_body,
        error TYPE ty_error,
      END OF ty_body.

    DATA expose_details TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_default_error_handler IMPLEMENTATION.

  METHOD constructor.
    me->expose_details = expose_details.
  ENDMETHOD.


  METHOD zif_axp_error_handler~handle_error.
    IF res->is_finished( ) = abap_true.
      RETURN.
    ENDIF.

    DATA body TYPE ty_body.
    DATA status TYPE i.

    IF error IS INSTANCE OF zcx_axp_http_error.
      DATA(http_error) = CAST zcx_axp_http_error( error ).
      status = http_error->status.
      body-error = VALUE #( code    = http_error->code
                            message = http_error->message
                            target  = http_error->target
                            details = http_error->details ).
    ELSE.
      status = 500.
      body-error = VALUE #( code    = `INTERNAL_SERVER_ERROR`
                            message = `Internal server error` ).
      IF expose_details = abap_true.
        body-error-message = error->get_text( ).
      ENDIF.
    ENDIF.

    " the client does not see why a request failed with 500, the log should
    IF status >= 500.
      req->set_data( key = `axp_error` value = NEW string( error->get_text( ) ) ).
    ENDIF.

    " no cache may give an error out again (the 404 cache of the ICM: see set_status in zcl_axp_adapter_cloud)
    res->set( name = `cache-control` value = `no-store` ).
    res->status( status )->json( body ).
  ENDMETHOD.

ENDCLASS.
