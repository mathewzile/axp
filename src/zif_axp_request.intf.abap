INTERFACE zif_axp_request
  PUBLIC .

  METHODS get_method RETURNING VALUE(result) TYPE string.
  METHODS get_path RETURNING VALUE(result) TYPE string.
  METHODS get_original_url RETURNING VALUE(result) TYPE string.
  "! Mount path stripped from get_path( ); empty outside a mounted router
  METHODS get_base_url RETURNING VALUE(result) TYPE string.
  "! Used by the router; not meant for handlers
  METHODS set_mount
    IMPORTING base_url TYPE string
              path     TYPE string.

  METHODS param
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string.
  METHODS get_params RETURNING VALUE(result) TYPE zif_axp_adapter=>ty_fields.
  "! Used by the router; not meant for handlers
  METHODS set_params
    IMPORTING params TYPE zif_axp_adapter=>ty_fields.

  METHODS query
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string.
  "! Header names are case-insensitive
  METHODS header
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string.
  METHODS is
    IMPORTING content_type  TYPE string
    RETURNING VALUE(result) TYPE abap_bool.

  "! The offered media type the Accept header likes best; empty if it accepts none
  METHODS accepts
    IMPORTING types         TYPE string_table
    RETURNING VALUE(result) TYPE string.

  METHODS body_text RETURNING VALUE(result) TYPE string.
  METHODS body_binary RETURNING VALUE(result) TYPE xstring.
  METHODS body_json
    CHANGING data TYPE data
    RAISING  zcx_axp_http_error.

  METHODS set_data
    IMPORTING key   TYPE string
              value TYPE REF TO data.
  METHODS get_data
    IMPORTING key           TYPE string
    RETURNING VALUE(result) TYPE REF TO data.
  METHODS set_object
    IMPORTING key   TYPE string
              value TYPE REF TO object.
  METHODS get_object
    IMPORTING key           TYPE string
    RETURNING VALUE(result) TYPE REF TO object.
  "! Field of an urlencoded body; filled by the urlencoded body middleware
  METHODS form
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string.
  METHODS set_form
    IMPORTING fields TYPE zif_axp_adapter=>ty_fields.
  "! Runs the platform CSRF protection for this request; false means the token is wrong
  METHODS check_csrf
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
