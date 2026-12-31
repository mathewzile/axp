INTERFACE zif_axp_response
  PUBLIC .

  METHODS status
    IMPORTING code          TYPE i
    RETURNING VALUE(result) TYPE REF TO zif_axp_response.
  METHODS set
    IMPORTING name          TYPE string
              value         TYPE string
    RETURNING VALUE(result) TYPE REF TO zif_axp_response.
  METHODS type
    IMPORTING content_type  TYPE string
    RETURNING VALUE(result) TYPE REF TO zif_axp_response.

  "! Content negotiation: picks the offered type the client likes best, sets it as the
  "! content type and returns it; 406 if the client accepts none
  METHODS format
    IMPORTING types         TYPE string_table
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_axp_http_error.

  METHODS send
    IMPORTING text TYPE string.
  METHODS send_binary
    IMPORTING data TYPE xstring.
  METHODS json
    IMPORTING data TYPE data.
  METHODS redirect
    IMPORTING url  TYPE string
              code TYPE i DEFAULT 302.
  METHODS end.

  METHODS get_status RETURNING VALUE(result) TYPE i.
  METHODS is_finished RETURNING VALUE(result) TYPE abap_bool.
  "! Hooks run in reverse order of registration, so the first one sees the final response
  METHODS on_before_send
    IMPORTING hook TYPE REF TO zif_axp_before_send.
  METHODS get_header
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string.
  "! The body as bytes; text is UTF-8 encoded
  METHODS get_body
    RETURNING VALUE(result) TYPE xstring.
  "! Only for before-send hooks
  METHODS replace_body
    IMPORTING data TYPE xstring.
ENDINTERFACE.
