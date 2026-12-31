INTERFACE zif_axp_app
  PUBLIC .

  TYPES ty_handlers TYPE STANDARD TABLE OF REF TO zif_axp_handler WITH EMPTY KEY.

  TYPES:
    "! Description of a route, for listings and later $metadata. Nothing enforces it.
    BEGIN OF ty_meta,
      summary TYPE string,
      tags    TYPE string_table,
      scopes  TYPE string_table,
      schema  TYPE REF TO zif_axp_json_node,
    END OF ty_meta,
    BEGIN OF ty_route,
      method TYPE string,
      path   TYPE string,
      meta   TYPE ty_meta,
    END OF ty_route,
    ty_routes TYPE STANDARD TABLE OF ty_route WITH EMPTY KEY.

  "! One handler for a whole path subtree; it sees the path below the prefix
  METHODS subtree
    IMPORTING path    TYPE string
              handler TYPE REF TO zif_axp_handler.
  "! Takes a path out of the CSRF protection, which is on by default. The path is the
  "! full one, matched as a route is (:id and * work). Give it another proof of origin,
  "! such as zcl_axp_mw=>signature( ). Only on the application.
  METHODS csrf_exempt
    IMPORTING path TYPE string.
  "! Only on the application, not in a mounted router
  METHODS lifecycle
    IMPORTING listener TYPE REF TO zif_axp_lifecycle.
  METHODS install
    IMPORTING plugin TYPE REF TO zif_axp_plugin.
  "! The registered routes, including those of mounted routers
  METHODS list_routes
    RETURNING VALUE(result) TYPE ty_routes.

  METHODS use
    IMPORTING handler TYPE REF TO zif_axp_handler
              path    TYPE string DEFAULT `/`.
  METHODS use_error
    IMPORTING handler TYPE REF TO zif_axp_error_handler.

  METHODS get
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS post
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS put
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS patch
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS delete
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  "! Without it, GET routes answer HEAD requests
  METHODS head
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  "! Without it, OPTIONS is answered automatically with an Allow header
  METHODS options
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS all
    IMPORTING path     TYPE string
              handler  TYPE REF TO zif_axp_handler OPTIONAL
              handlers TYPE ty_handlers OPTIONAL
              meta     TYPE ty_meta OPTIONAL.
  METHODS route
    IMPORTING path          TYPE string
    RETURNING VALUE(result) TYPE REF TO zif_axp_route.
  "! Sub-router for a path prefix. Its setup runs only when the prefix matches.
  METHODS mount
    IMPORTING path   TYPE string
              router TYPE REF TO zif_axp_app_setup.
  "! Runs once per request before the first route that has this parameter
  METHODS param
    IMPORTING name    TYPE string
              handler TYPE REF TO zif_axp_handler.
ENDINTERFACE.
