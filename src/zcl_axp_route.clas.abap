CLASS zcl_axp_route DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_route.

    METHODS constructor
      IMPORTING app  TYPE REF TO zif_axp_app
                path TYPE string.

  PRIVATE SECTION.
    DATA app TYPE REF TO zif_axp_app.
    DATA path TYPE string.
ENDCLASS.



CLASS zcl_axp_route IMPLEMENTATION.

  METHOD constructor.
    me->app = app.
    me->path = path.
  ENDMETHOD.


  METHOD zif_axp_route~get.
    app->get( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.


  METHOD zif_axp_route~post.
    app->post( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.


  METHOD zif_axp_route~put.
    app->put( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.


  METHOD zif_axp_route~patch.
    app->patch( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.


  METHOD zif_axp_route~delete.
    app->delete( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.


  METHOD zif_axp_route~all.
    app->all( path = path handler = handler handlers = handlers meta = meta ).
    result = me.
  ENDMETHOD.

ENDCLASS.
