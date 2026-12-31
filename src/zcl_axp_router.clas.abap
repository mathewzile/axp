CLASS zcl_axp_router DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_app.

    TYPES:
      BEGIN OF ENUM ty_kind,
        middleware,
        route,
        error,
        mounted,
      END OF ENUM ty_kind,
      BEGIN OF ty_layer,
        kind          TYPE ty_kind,
        method        TYPE string,
        route_id      TYPE i,
        matcher       TYPE REF TO zcl_axp_path_matcher,
        handler       TYPE REF TO zif_axp_handler,
        error_handler TYPE REF TO zif_axp_error_handler,
        sub_setup     TYPE REF TO zif_axp_app_setup,
        mount_depth   TYPE i,
        path          TYPE string,
        meta          TYPE zif_axp_app=>ty_meta,
        subtree       TYPE abap_bool,
      END OF ty_layer,
      ty_listeners TYPE STANDARD TABLE OF REF TO zif_axp_lifecycle WITH EMPTY KEY,
      ty_layers TYPE STANDARD TABLE OF ty_layer WITH EMPTY KEY,
      BEGIN OF ty_param_handler,
        name    TYPE string,
        handler TYPE REF TO zif_axp_handler,
      END OF ty_param_handler,
      ty_param_handlers TYPE STANDARD TABLE OF ty_param_handler WITH EMPTY KEY.

    METHODS constructor
      IMPORTING mounted TYPE abap_bool DEFAULT abap_false.

    METHODS get_listeners
      RETURNING VALUE(result) TYPE ty_listeners.
    METHODS is_csrf_exempt
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS get_layers
      RETURNING VALUE(result) TYPE ty_layers.
    METHODS get_param_handlers
      RETURNING VALUE(result) TYPE ty_param_handlers.

  PRIVATE SECTION.
    DATA layers TYPE ty_layers.
    DATA param_handlers TYPE ty_param_handlers.
    DATA route_count TYPE i.
    DATA listeners TYPE ty_listeners.
    DATA mounted_router TYPE abap_bool.
    DATA exemptions TYPE STANDARD TABLE OF REF TO zcl_axp_path_matcher WITH EMPTY KEY.

    "! Raises when called on a mounted router
    METHODS on_application_only
      IMPORTING what TYPE string.

    METHODS add_route
      IMPORTING method   TYPE string
                path     TYPE string
                handler  TYPE REF TO zif_axp_handler
                handlers TYPE zif_axp_app=>ty_handlers
                meta     TYPE zif_axp_app=>ty_meta.

    "! Appends a path of a mounted router to its mount path
    METHODS joined
      IMPORTING prefix        TYPE string
                path          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_axp_router IMPLEMENTATION.

  METHOD zif_axp_app~use.
    INSERT VALUE #( kind    = middleware
                    matcher = NEW #( pattern = path end = abap_false )
                    handler = handler ) INTO TABLE layers.
  ENDMETHOD.


  METHOD zif_axp_app~use_error.
    INSERT VALUE #( kind          = error
                    error_handler = handler ) INTO TABLE layers.
  ENDMETHOD.


  METHOD constructor.
    mounted_router = mounted.
  ENDMETHOD.


  METHOD zif_axp_app~get.
    add_route( method = `GET` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~post.
    add_route( method = `POST` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~put.
    add_route( method = `PUT` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~patch.
    add_route( method = `PATCH` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~delete.
    add_route( method = `DELETE` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~head.
    add_route( method = `HEAD` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~options.
    add_route( method = `OPTIONS` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~all.
    add_route( method = `*` path = path handler = handler handlers = handlers meta = meta ).
  ENDMETHOD.


  METHOD zif_axp_app~subtree.
    zif_axp_app~mount( path = path router = NEW lcl_one_handler( handler ) ).
    layers[ lines( layers ) ]-subtree = abap_true.
  ENDMETHOD.


  METHOD zif_axp_app~lifecycle.
    on_application_only( `lifecycle( )` ).
    INSERT listener INTO TABLE listeners.
  ENDMETHOD.


  METHOD zif_axp_app~csrf_exempt.
    on_application_only( `csrf_exempt( )` ).
    INSERT NEW #( pattern = path ) INTO TABLE exemptions.
  ENDMETHOD.


  METHOD is_csrf_exempt.
    LOOP AT exemptions INTO DATA(exemption).
      IF exemption->match( path ) = abap_true.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD on_application_only.
    IF mounted_router = abap_true.
      RAISE EXCEPTION NEW zcx_axp_framework_error(
        message = |Call { what } on the application, not in a mounted router| ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_app~install.
    plugin->install( me ).
  ENDMETHOD.


  METHOD get_listeners.
    result = listeners.
  ENDMETHOD.


  METHOD zif_axp_app~list_routes.
    DATA last_route TYPE i.
    LOOP AT layers INTO DATA(layer).
      IF layer-kind = route AND layer-route_id <> last_route.
        " a route with several handlers has several layers
        last_route = layer-route_id.
        INSERT VALUE #( method = layer-method path = layer-path meta = layer-meta ) INTO TABLE result.

      ELSEIF layer-kind = mounted AND layer-subtree = abap_true.
        INSERT VALUE #( method = `*` path = joined( prefix = layer-path path = `/*` ) ) INTO TABLE result.

      ELSEIF layer-kind = mounted.
        DATA(sub_router) = NEW zcl_axp_router( mounted = abap_true ).
        layer-sub_setup->setup( sub_router ).
        LOOP AT sub_router->zif_axp_app~list_routes( ) INTO DATA(sub_route).
          sub_route-path = joined( prefix = layer-path path = sub_route-path ).
          INSERT sub_route INTO TABLE result.
        ENDLOOP.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD joined.
    result = shift_right( val = prefix sub = `/` ).
    IF path <> `/`.
      result = result && path.
    ENDIF.
    IF result IS INITIAL.
      result = `/`.
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_app~route.
    result = NEW zcl_axp_route( app = me path = path ).
  ENDMETHOD.


  METHOD zif_axp_app~mount.
    " the mounted part is cut off by counting segments, so its length must be fixed
    IF path CA `?*`.
      RAISE EXCEPTION NEW zcx_axp_framework_error(
        message = |Optional parameters and wildcards cannot be mounted: { path }| ).
    ENDIF.
    DATA segments TYPE string_table.
    SPLIT path AT `/` INTO TABLE segments.
    DELETE segments WHERE table_line IS INITIAL.

    INSERT VALUE #( kind        = mounted
                    path        = path
                    matcher     = NEW #( pattern = path end = abap_false )
                    sub_setup   = router
                    mount_depth = lines( segments ) ) INTO TABLE layers.
  ENDMETHOD.


  METHOD zif_axp_app~param.
    INSERT VALUE #( name = name handler = handler ) INTO TABLE param_handlers.
  ENDMETHOD.


  METHOD get_param_handlers.
    result = param_handlers.
  ENDMETHOD.


  METHOD add_route.
    DATA(all_handlers) = handlers.
    IF handler IS BOUND.
      INSERT handler INTO TABLE all_handlers.
    ENDIF.
    IF all_handlers IS INITIAL.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = |No handler for { method } { path }| ).
    ENDIF.

    route_count = route_count + 1.
    DATA(matcher) = NEW zcl_axp_path_matcher( path ).
    LOOP AT all_handlers INTO DATA(next_handler).
      INSERT VALUE #( kind     = route
                      method   = method
                      route_id = route_count
                      matcher  = matcher
                      path     = path
                      meta     = meta
                      handler  = next_handler ) INTO TABLE layers.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_layers.
    result = layers.
  ENDMETHOD.

ENDCLASS.
