INTERFACE zif_axp_adapter
  PUBLIC .

  TYPES:
    BEGIN OF ty_field,
      name  TYPE string,
      value TYPE string,
    END OF ty_field,
    ty_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.

  METHODS get_method RETURNING VALUE(result) TYPE string.
  "! Path below the service root, still URL-encoded
  METHODS get_path RETURNING VALUE(result) TYPE string.
  METHODS get_query_string RETURNING VALUE(result) TYPE string.
  METHODS get_header_fields RETURNING VALUE(result) TYPE ty_fields.
  METHODS get_body_text RETURNING VALUE(result) TYPE string.
  METHODS get_body_binary RETURNING VALUE(result) TYPE xstring.

  METHODS set_status
    IMPORTING code TYPE i.
  METHODS set_header
    IMPORTING name  TYPE string
              value TYPE string.
  METHODS set_body_text
    IMPORTING text TYPE string.
  METHODS set_body_binary
    IMPORTING data TYPE xstring.
  "! Answers a token fetch and validates the token of a changing request
  METHODS check_csrf
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
