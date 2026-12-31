CLASS zcl_axp_mw_body DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    TYPES:
      BEGIN OF ENUM ty_mode,
        limit_only,
        json,
        urlencoded,
      END OF ENUM ty_mode.

    METHODS constructor
      IMPORTING mode      TYPE ty_mode
                max_bytes TYPE i.

  PRIVATE SECTION.
    DATA mode TYPE ty_mode.
    DATA max_bytes TYPE i.

    METHODS parse_form
      IMPORTING req TYPE REF TO zif_axp_request.

    METHODS decode
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_axp_mw_body IMPLEMENTATION.

  METHOD constructor.
    me->mode = mode.
    me->max_bytes = max_bytes.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    DATA(size) = xstrlen( req->body_binary( ) ).
    IF size > max_bytes.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                              code    = `CONTENT_TOO_LARGE`
                                              message = |The body exceeds { max_bytes } bytes| ).
    ENDIF.

    IF size > 0.
      CASE mode.
        WHEN json.
          IF req->is( `application/json` ) = abap_false.
            RAISE EXCEPTION NEW zcx_axp_http_error( status  = 415
                                                    code    = `UNSUPPORTED_MEDIA_TYPE`
                                                    message = `Content-Type must be application/json` ).
          ENDIF.
          zcl_axp_json=>validate( zcl_axp_json=>decode_utf8( req->body_binary( ) ) ).
        WHEN urlencoded.
          IF req->is( `application/x-www-form-urlencoded` ) = abap_true.
            parse_form( req ).
          ENDIF.
      ENDCASE.
    ENDIF.
    next->call( ).
  ENDMETHOD.


  METHOD parse_form.
    DATA fields TYPE zif_axp_adapter=>ty_fields.
    DATA pairs TYPE string_table.
    SPLIT req->body_text( ) AT `&` INTO TABLE pairs.
    LOOP AT pairs INTO DATA(pair) WHERE table_line IS NOT INITIAL.
      DATA(at) = find( val = pair sub = `=` ).
      DATA(name) = COND string( WHEN at < 0 THEN pair ELSE substring( val = pair len = at ) ).
      DATA(value) = COND string( WHEN at >= 0 THEN substring( val = pair off = at + 1 ) ).
      INSERT VALUE #( name = decode( name ) value = decode( value ) ) INTO TABLE fields.
    ENDLOOP.
    req->set_form( fields ).
  ENDMETHOD.


  METHOD decode.
    result = cl_web_http_utility=>unescape_url( replace( val = value sub = `+` with = ` ` occ = 0 ) ).
  ENDMETHOD.

ENDCLASS.
