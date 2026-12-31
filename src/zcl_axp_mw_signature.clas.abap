"! 401 unless the header holds the HMAC-SHA256 of the body in hex, optionally prefixed
"! sha256=. For webhooks, whose senders cannot fetch a CSRF token. It does not stop a
"! captured call from being repeated.
CLASS zcl_axp_mw_signature DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    METHODS constructor
      IMPORTING secret TYPE string
                header TYPE string.

  PRIVATE SECTION.
    DATA secret TYPE string.
    DATA header TYPE string.

    METHODS signature
      IMPORTING data          TYPE xstring
      RETURNING VALUE(result) TYPE string.

    "! Compares without stopping at the first difference, so timing says nothing
    METHODS same
      IMPORTING expected      TYPE string
                actual        TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_mw_signature IMPLEMENTATION.

  METHOD constructor.
    IF secret IS INITIAL.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `A signature check needs a secret` ).
    ENDIF.
    me->secret = secret.
    me->header = header.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    DATA(body) = req->body_binary( ).
    DATA(sent) = replace( val = to_lower( req->header( header ) ) pcre = `^sha256=` with = `` ).
    IF body IS INITIAL OR same( expected = signature( body ) actual = sent ) = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>unauthorized( message = `Missing or wrong signature` ).
    ENDIF.
    next->call( ).
  ENDMETHOD.


  METHOD signature.
    TRY.
        cl_abap_hmac=>calculate_hmac_for_raw(
          EXPORTING if_algorithm   = `SHA256`
                    if_key         = cl_abap_conv_codepage=>create_out( )->convert( secret )
                    if_data        = data
          IMPORTING ef_hmacstring  = DATA(hmac) ).
        result = to_lower( hmac ).
      CATCH cx_abap_message_digest cx_sy_conversion_codepage INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot sign` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD same.
    IF strlen( actual ) <> strlen( expected ).
      RETURN.
    ENDIF.
    DATA(differences) = 0.
    DO strlen( expected ) TIMES.
      DATA(at) = sy-index - 1.
      IF substring( val = actual off = at len = 1 ) <> substring( val = expected off = at len = 1 ).
        differences = differences + 1.
      ENDIF.
    ENDDO.
    result = xsdbool( differences = 0 ).
  ENDMETHOD.

ENDCLASS.
