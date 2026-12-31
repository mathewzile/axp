"! Turns a lifecycle listener into a before-send hook
CLASS lcl_before_send DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_before_send.

    METHODS constructor
      IMPORTING listener TYPE REF TO zif_axp_lifecycle.

  PRIVATE SECTION.
    DATA listener TYPE REF TO zif_axp_lifecycle.
ENDCLASS.


CLASS lcl_before_send IMPLEMENTATION.
  METHOD constructor.
    me->listener = listener.
  ENDMETHOD.

  METHOD zif_axp_before_send~before_send.
    listener->on_before_send( req = req res = res ).
  ENDMETHOD.
ENDCLASS.


"! GET /_routes, registered in dev mode only
CLASS lcl_route_list DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    METHODS constructor
      IMPORTING app TYPE REF TO zif_axp_app.

  PRIVATE SECTION.
    DATA app TYPE REF TO zif_axp_app.

    METHODS texts
      IMPORTING values        TYPE string_table
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
ENDCLASS.


CLASS lcl_route_list IMPLEMENTATION.
  METHOD constructor.
    me->app = app.
  ENDMETHOD.

  METHOD zif_axp_handler~handle.
    DATA(list) = zcl_axp_json_tree=>array( ).
    LOOP AT app->list_routes( ) INTO DATA(route).
      DATA(entry) = zcl_axp_json_tree=>object(
        )->set( name = `method` value = zcl_axp_json_tree=>text( route-method )
        )->set( name = `path` value = zcl_axp_json_tree=>text( route-path ) ).
      IF route-meta-summary IS NOT INITIAL.
        entry->set( name = `summary` value = zcl_axp_json_tree=>text( route-meta-summary ) ).
      ENDIF.
      IF route-meta-tags IS NOT INITIAL.
        entry->set( name = `tags` value = texts( route-meta-tags ) ).
      ENDIF.
      IF route-meta-scopes IS NOT INITIAL.
        entry->set( name = `scopes` value = texts( route-meta-scopes ) ).
      ENDIF.
      IF route-meta-schema IS BOUND.
        entry->set( name = `schema` value = route-meta-schema ).
      ENDIF.
      list->add( entry ).
    ENDLOOP.
    res->json( list ).
  ENDMETHOD.

  METHOD texts.
    result = zcl_axp_json_tree=>array( ).
    LOOP AT values INTO DATA(value).
      result->add( zcl_axp_json_tree=>text( value ) ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
