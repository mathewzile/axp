CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


"! Answers with the path and base URL it sees, or negotiates a format
CLASS ltd_handler DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS ltd_handler IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    IF req->query( `format` ) IS INITIAL.
      res->send( |{ req->get_base_url( ) }\|{ req->get_path( ) }| ).
    ELSE.
      res->send( res->format( VALUE #( ( `application/json` ) ( `text/csv` ) ) ) ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_sub_setup DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.


CLASS ltd_sub_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->get( path = `/` handler = NEW ltd_handler( ) ).
    app->get( path     = `/:id`
              handlers = VALUE #( ( NEW ltd_handler( ) ) ( NEW ltd_handler( ) ) )
              meta     = VALUE #( summary = `Read one` tags = VALUE #( ( `orders` ) ) ) ).
  ENDMETHOD.
ENDCLASS.


"! A plugin that is also a lifecycle listener and records the events
CLASS ltd_plugin DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_plugin.
    INTERFACES zif_axp_lifecycle.
    DATA events TYPE string_table.
ENDCLASS.


CLASS ltd_plugin IMPLEMENTATION.
  METHOD zif_axp_plugin~install.
    app->lifecycle( me ).
  ENDMETHOD.

  METHOD zif_axp_lifecycle~on_request_start.
    INSERT `start` INTO TABLE events.
  ENDMETHOD.

  METHOD zif_axp_lifecycle~on_before_send.
    INSERT |send { res->get_status( ) }| INTO TABLE events.
    res->set( name = `x-plugin` value = `yes` ).
  ENDMETHOD.

  METHOD zif_axp_lifecycle~on_request_end.
    INSERT `end` INTO TABLE events.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_sink DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_log_sink.
    DATA statuses TYPE STANDARD TABLE OF i WITH EMPTY KEY.
ENDCLASS.


CLASS ltd_sink IMPLEMENTATION.
  METHOD zif_axp_log_sink~write.
    INSERT entry-status INTO TABLE statuses.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_writing_setup DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.


CLASS ltd_writing_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->post( path = `/:id` handler = NEW ltd_handler( ) ).
  ENDMETHOD.
ENDCLASS.


"! The protection as an application gets it by default
CLASS ltc_csrf DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    DATA app TYPE REF TO zcl_axp_app.

    METHODS setup.
    METHODS blocks_changes_everywhere FOR TESTING.
    METHODS lets_reads_and_tokens_pass FOR TESTING.
    METHODS exempts_only_the_named_path FOR TESTING.
    METHODS passive_layers_see_rejects FOR TESTING.

    METHODS status_of
      IMPORTING method        TYPE string DEFAULT `POST`
                path          TYPE string
                token         TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_csrf IMPLEMENTATION.

  METHOD setup.
    app = zcl_axp_app=>create( transaction = NEW ltd_transaction( ) ).
    app->routes( )->post( path = `/a` handler = NEW ltd_handler( ) ).
    app->routes( )->get( path = `/a` handler = NEW ltd_handler( ) ).
    app->routes( )->mount( path = `/m` router = NEW ltd_writing_setup( ) ).
    app->routes( )->subtree( path = `/s` handler = NEW ltd_handler( ) ).
  ENDMETHOD.

  METHOD status_of.
    DATA(adapter) = NEW zcl_axp_adapter_fake(
      method  = method
      path    = path
      headers = COND #( WHEN token IS NOT INITIAL THEN VALUE #( ( name = `x-csrf-token` value = token ) ) ) ).
    app->handle( adapter ).
    result = adapter->status.
  ENDMETHOD.

  METHOD blocks_changes_everywhere.
    LOOP AT VALUE string_table( ( `/a` ) ( `/m/1` ) ( `/s/x` ) ) INTO DATA(path).
      cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( path ) msg = path ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( method = `DELETE` path = `/s` ) ).
    " nothing would run for an unknown path, so it stays what it is
    cl_abap_unit_assert=>assert_equals( exp = 404 act = status_of( `/nothing` ) ).
  ENDMETHOD.

  METHOD lets_reads_and_tokens_pass.
    cl_abap_unit_assert=>assert_equals( exp = 200 act = status_of( method = `GET` path = `/a` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = status_of( path = `/a` token = `valid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = status_of( path = `/m/1` token = `valid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( path = `/a` token = `wrong` ) ).
  ENDMETHOD.

  METHOD exempts_only_the_named_path.
    app->routes( )->csrf_exempt( `/m/1` ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = status_of( `/m/1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( `/m/2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( `/a` ) ).
  ENDMETHOD.

  METHOD passive_layers_see_rejects.
    DATA(sink) = NEW ltd_sink( ).
    app = zcl_axp_app=>create( transaction = NEW ltd_transaction( ) ).
    app->routes( )->use( zcl_axp_mw=>request_id( ) ).
    app->routes( )->use( zcl_axp_mw=>logger( sink = sink ) ).
    app->routes( )->post( path = `/a` handler = NEW ltd_handler( ) ).

    DATA(adapter) = NEW zcl_axp_adapter_fake( method = `POST` path = `/a` ).
    app->handle( adapter ).

    cl_abap_unit_assert=>assert_equals( exp = 403 act = adapter->status ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( adapter->response_headers[ name = `x-request-id` ] ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = VALUE i( sink->statuses[ 1 ] OPTIONAL ) ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_extensions DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    DATA app TYPE REF TO zcl_axp_app.

    METHODS setup.
    METHODS subtree_gets_all_paths FOR TESTING.
    METHODS lists_routes_with_mounts FOR TESTING.
    METHODS route_list_only_in_dev_mode FOR TESTING.
    METHODS plugin_sees_the_lifecycle FOR TESTING.
    METHODS negotiates_the_format FOR TESTING.

    METHODS run
      IMPORTING method        TYPE string DEFAULT `GET`
                path          TYPE string
                query         TYPE string OPTIONAL
                accept        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_adapter_fake.
ENDCLASS.


CLASS ltc_extensions IMPLEMENTATION.

  METHOD setup.
    app = zcl_axp_app=>create( transaction = NEW ltd_transaction( ) csrf = abap_false ).
  ENDMETHOD.

  METHOD run.
    result = NEW #( method  = method
                    path    = path
                    query   = query
                    headers = COND #( WHEN accept IS NOT INITIAL THEN VALUE #( ( name = `accept` value = accept ) ) ) ).
    app->handle( result ).
  ENDMETHOD.

  METHOD subtree_gets_all_paths.
    app->routes( )->subtree( path = `/files` handler = NEW ltd_handler( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `/files|/a/b` act = run( method = `PUT` path = `/files/a/b` )->response_text ).
    cl_abap_unit_assert=>assert_equals( exp = `/files|/` act = run( path = `/files` )->response_text ).
    cl_abap_unit_assert=>assert_equals( exp = 404 act = run( path = `/filesystem` )->status ).
  ENDMETHOD.

  METHOD lists_routes_with_mounts.
    app->routes( )->get( path = `/health` handler = NEW ltd_handler( ) ).
    app->routes( )->mount( path = `/orders` router = NEW ltd_sub_setup( ) ).
    app->routes( )->subtree( path = `/files/` handler = NEW ltd_handler( ) ).

    DATA(actual) = app->routes( )->list_routes( ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `GET /health` ) ( `GET /orders` ) ( `GET /orders/:id` ) ( `* /files/*` ) )
      act = VALUE string_table( FOR route IN actual ( |{ route-method } { route-path }| ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Read one` act = actual[ 3 ]-meta-summary ).
  ENDMETHOD.

  METHOD route_list_only_in_dev_mode.
    cl_abap_unit_assert=>assert_equals( exp = 404 act = run( path = `/_routes` )->status ).

    app = zcl_axp_app=>create( dev_mode = abap_true transaction = NEW ltd_transaction( ) ).
    app->routes( )->mount( path = `/orders` router = NEW ltd_sub_setup( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `[{"method":"GET","path":"/orders"},`
         && `{"method":"GET","path":"/orders/:id","summary":"Read one","tags":["orders"]},`
         && `{"method":"GET","path":"/_routes"}]`
      act = run( path = `/_routes` )->response_text ).
  ENDMETHOD.

  METHOD plugin_sees_the_lifecycle.
    DATA(plugin) = NEW ltd_plugin( ).
    app->routes( )->install( plugin ).
    DATA(actual) = run( path = `/missing` ).

    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `start` ) ( `send 404` ) ( `end` ) )
                                        act = plugin->events ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( actual->response_headers[ name = `x-plugin` ] ) ) ).
  ENDMETHOD.

  METHOD negotiates_the_format.
    app->routes( )->get( path = `/report` handler = NEW ltd_handler( ) ).

    LOOP AT VALUE zif_axp_adapter=>ty_fields(
              ( name = ``                                             value = `application/json` )
              ( name = `*/*`                                          value = `application/json` )
              ( name = `text/csv`                                     value = `text/csv` )
              ( name = `text/*, application/json;q=0.5`               value = `text/csv` )
              ( name = `application/json;q=0, */*;q=0.1`              value = `text/csv` )
              ( name = `text/html,application/xml;q=0.9,*/*;q=0.8`    value = `application/json` ) )
         INTO DATA(case).
      cl_abap_unit_assert=>assert_equals( exp = case-value
                                          act = run( path = `/report` query = `format=1` accept = case-name )->response_text
                                          msg = case-name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 406
                                        act = run( path = `/report` query = `format=1` accept = `image/png` )->status ).
  ENDMETHOD.

ENDCLASS.
