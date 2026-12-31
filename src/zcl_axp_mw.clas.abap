CLASS zcl_axp_mw DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Recommended order: request_id, logger, gzip, etag, body parsers, auth_scope, csrf
    CLASS-METHODS request_id
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! One entry per request whose status is at least level (zif_axp_log_sink=>level); by
    "! default warnings and errors. To the application log unless a sink is given.
    CLASS-METHODS logger
      IMPORTING level         TYPE i DEFAULT zif_axp_log_sink=>level-warning
                sink          TYPE REF TO zif_axp_log_sink OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! 413 above the limit, whatever the content type
    CLASS-METHODS body_limit
      IMPORTING max_bytes     TYPE i DEFAULT 1048576
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! As body_limit, and 415 or 400 for a body that is not JSON
    CLASS-METHODS json_body
      IMPORTING max_bytes     TYPE i DEFAULT 1048576
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! As body_limit, and fills req->form( ) from an urlencoded body
    CLASS-METHODS urlencoded_body
      IMPORTING max_bytes     TYPE i DEFAULT 1048576
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! 403 unless the application's check passes
    CLASS-METHODS auth_scope
      IMPORTING authorization TYPE REF TO zif_axp_authorization
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! Platform CSRF protection. On by default for the whole application; only needed in
    "! an application created with csrf = abap_false.
    CLASS-METHODS csrf
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! 401 unless the header signs the body with the secret; use with app->csrf_exempt( )
    CLASS-METHODS signature
      IMPORTING secret        TYPE string
                header        TYPE string DEFAULT `x-signature`
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    CLASS-METHODS etag
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
    "! Register before etag
    CLASS-METHODS gzip
      IMPORTING min_bytes     TYPE i DEFAULT 1024
      RETURNING VALUE(result) TYPE REF TO zif_axp_handler.
ENDCLASS.



CLASS zcl_axp_mw IMPLEMENTATION.

  METHOD request_id.
    result = NEW zcl_axp_mw_request_id( ).
  ENDMETHOD.


  METHOD logger.
    result = NEW zcl_axp_mw_logger(
      min_status = level
      sink       = COND #( WHEN sink IS BOUND THEN sink ELSE NEW zcl_axp_log_bali( ) ) ).
  ENDMETHOD.


  METHOD body_limit.
    result = NEW zcl_axp_mw_body( mode = zcl_axp_mw_body=>limit_only max_bytes = max_bytes ).
  ENDMETHOD.


  METHOD json_body.
    result = NEW zcl_axp_mw_body( mode = zcl_axp_mw_body=>json max_bytes = max_bytes ).
  ENDMETHOD.


  METHOD urlencoded_body.
    result = NEW zcl_axp_mw_body( mode = zcl_axp_mw_body=>urlencoded max_bytes = max_bytes ).
  ENDMETHOD.


  METHOD auth_scope.
    result = NEW zcl_axp_mw_auth( authorization ).
  ENDMETHOD.


  METHOD csrf.
    result = NEW zcl_axp_mw_csrf( ).
  ENDMETHOD.


  METHOD signature.
    result = NEW zcl_axp_mw_signature( secret = secret header = header ).
  ENDMETHOD.


  METHOD etag.
    result = NEW zcl_axp_mw_etag( ).
  ENDMETHOD.


  METHOD gzip.
    result = NEW zcl_axp_mw_gzip( min_bytes ).
  ENDMETHOD.

ENDCLASS.
