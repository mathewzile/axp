"! In-memory request and response for unit tests
CLASS zcl_axp_adapter_fake DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_adapter.

    DATA status TYPE i READ-ONLY.
    DATA response_headers TYPE zif_axp_adapter=>ty_fields READ-ONLY.
    DATA response_text TYPE string READ-ONLY.
    DATA response_binary TYPE xstring READ-ONLY.

    METHODS constructor
      IMPORTING method  TYPE string DEFAULT `GET`
                path    TYPE string DEFAULT `/`
                query   TYPE string OPTIONAL
                headers TYPE zif_axp_adapter=>ty_fields OPTIONAL
                body    TYPE string OPTIONAL
                bytes   TYPE xstring OPTIONAL.

  PRIVATE SECTION.
    DATA method TYPE string.
    DATA path TYPE string.
    DATA query TYPE string.
    DATA headers TYPE zif_axp_adapter=>ty_fields.
    DATA body TYPE string.
    "! A body that is no text; body is then empty
    DATA bytes TYPE xstring.
ENDCLASS.



CLASS zcl_axp_adapter_fake IMPLEMENTATION.

  METHOD constructor.
    me->method = method.
    me->path = path.
    me->query = query.
    me->headers = headers.
    me->body = body.
    me->bytes = bytes.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_method.
    result = method.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_path.
    result = path.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_query_string.
    result = query.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_header_fields.
    result = headers.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_body_text.
    result = body.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_body_binary.
    result = COND #( WHEN bytes IS NOT INITIAL THEN bytes
                     ELSE xco_cp=>string( body )->as_xstring( xco_cp_character=>code_page->utf_8 )->value ).
  ENDMETHOD.


  METHOD zif_axp_adapter~check_csrf.
    " stands in for the platform: the token `valid` passes
    result = xsdbool( line_exists( headers[ name = `x-csrf-token` value = `valid` ] ) ).
  ENDMETHOD.


  METHOD zif_axp_adapter~set_status.
    status = code.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_header.
    INSERT VALUE #( name = name value = value ) INTO TABLE response_headers.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_body_text.
    response_text = text.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_body_binary.
    response_binary = data.
  ENDMETHOD.

ENDCLASS.
