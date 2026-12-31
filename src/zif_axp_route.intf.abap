INTERFACE zif_axp_route
  PUBLIC .

  METHODS get
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  METHODS post
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  METHODS put
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  METHODS patch
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  METHODS delete
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  METHODS all
    IMPORTING handler       TYPE REF TO zif_axp_handler OPTIONAL
              handlers      TYPE zif_axp_app=>ty_handlers OPTIONAL
              meta          TYPE zif_axp_app=>ty_meta OPTIONAL
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
ENDINTERFACE.
