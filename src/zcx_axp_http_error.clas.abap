CLASS zcx_axp_http_error DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_detail,
        code    TYPE string,
        message TYPE string,
        target  TYPE string,
      END OF ty_detail,
      ty_details TYPE STANDARD TABLE OF ty_detail WITH EMPTY KEY.

    DATA status TYPE i READ-ONLY.
    DATA code TYPE string READ-ONLY.
    DATA message TYPE string READ-ONLY.
    DATA target TYPE string READ-ONLY.
    DATA details TYPE ty_details READ-ONLY.

    METHODS constructor
      IMPORTING status   TYPE i DEFAULT 500
                code     TYPE string DEFAULT `INTERNAL_SERVER_ERROR`
                message  TYPE string DEFAULT `Internal server error`
                target   TYPE string OPTIONAL
                details  TYPE ty_details OPTIONAL
                previous LIKE previous OPTIONAL.

    METHODS if_message~get_text REDEFINITION.

    CLASS-METHODS bad_request
      IMPORTING message       TYPE string DEFAULT `Bad request`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS unauthorized
      IMPORTING message       TYPE string DEFAULT `Unauthorized`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS forbidden
      IMPORTING message       TYPE string DEFAULT `Forbidden`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS not_found
      IMPORTING message       TYPE string DEFAULT `Not found`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS method_not_allowed
      IMPORTING message       TYPE string DEFAULT `Method not allowed`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS conflict
      IMPORTING message       TYPE string DEFAULT `Conflict`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS unprocessable
      IMPORTING message       TYPE string DEFAULT `Unprocessable content`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS internal
      IMPORTING message       TYPE string DEFAULT `Internal server error`
                target        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.

  PRIVATE SECTION.
ENDCLASS.



CLASS zcx_axp_http_error IMPLEMENTATION.

  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->status = status.
    me->code = code.
    me->message = message.
    me->target = target.
    me->details = details.
  ENDMETHOD.

  METHOD if_message~get_text.
    result = message.
  ENDMETHOD.

  METHOD bad_request.
    result = NEW #( status = 400 code = `BAD_REQUEST` message = message target = target ).
  ENDMETHOD.

  METHOD unauthorized.
    result = NEW #( status = 401 code = `UNAUTHORIZED` message = message target = target ).
  ENDMETHOD.

  METHOD forbidden.
    result = NEW #( status = 403 code = `FORBIDDEN` message = message target = target ).
  ENDMETHOD.

  METHOD not_found.
    result = NEW #( status = 404 code = `NOT_FOUND` message = message target = target ).
  ENDMETHOD.

  METHOD method_not_allowed.
    result = NEW #( status = 405 code = `METHOD_NOT_ALLOWED` message = message target = target ).
  ENDMETHOD.

  METHOD conflict.
    result = NEW #( status = 409 code = `CONFLICT` message = message target = target ).
  ENDMETHOD.

  METHOD unprocessable.
    result = NEW #( status = 422 code = `UNPROCESSABLE_CONTENT` message = message target = target ).
  ENDMETHOD.

  METHOD internal.
    result = NEW #( status = 500 code = `INTERNAL_SERVER_ERROR` message = message target = target ).
  ENDMETHOD.

ENDCLASS.
