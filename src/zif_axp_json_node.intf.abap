INTERFACE zif_axp_json_node
  PUBLIC .

  "! The values get_kind( ) returns
  CONSTANTS:
    BEGIN OF kind,
      object  TYPE string VALUE `object`,
      array   TYPE string VALUE `array`,
      string  TYPE string VALUE `str`,
      number  TYPE string VALUE `num`,
      boolean TYPE string VALUE `bool`,
      null    TYPE string VALUE `null`,
    END OF kind.

  METHODS get_kind
    RETURNING VALUE(result) TYPE string.
  "! Number of members of an object or items of an array
  METHODS size
    RETURNING VALUE(result) TYPE i.
  METHODS names
    RETURNING VALUE(result) TYPE string_table.
  METHODS has
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE abap_bool.
  "! Member of an object; 400 if it is missing
  METHODS get
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
    RAISING   zcx_axp_http_error.
  "! Item of an array, counted from 1; 400 if there is none
  METHODS at
    IMPORTING index         TYPE i
    RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
    RAISING   zcx_axp_http_error.

  "! 400 if the node is of another kind; the same for as_number and as_boolean
  METHODS as_string
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_axp_http_error.
  METHODS as_number
    RETURNING VALUE(result) TYPE decfloat34
    RAISING   zcx_axp_http_error.
  METHODS as_boolean
    RETURNING VALUE(result) TYPE abap_bool
    RAISING   zcx_axp_http_error.

  "! Adds or replaces a member of an object
  METHODS set
    IMPORTING name          TYPE string
              value         TYPE REF TO zif_axp_json_node
    RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
  "! Appends an item to an array
  METHODS add
    IMPORTING value         TYPE REF TO zif_axp_json_node
    RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
  METHODS remove
    IMPORTING name TYPE string.

  METHODS stringify
    RETURNING VALUE(result) TYPE string.
  "! Fills typed data, with the same checks as zcl_axp_json=>parse
  METHODS to_data
    CHANGING data TYPE data
    RAISING  zcx_axp_http_error.

ENDINTERFACE.
