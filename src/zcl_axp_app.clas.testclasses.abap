"! Records its tag, then does what its mode says
CLASS ltd_handler DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    CLASS-DATA trace TYPE string.

    METHODS constructor
      IMPORTING tag  TYPE string
                mode TYPE string DEFAULT `next`.

  PRIVATE SECTION.
    DATA tag TYPE string.
    DATA mode TYPE string.
ENDCLASS.


CLASS ltd_handler IMPLEMENTATION.

  METHOD constructor.
    me->tag = tag.
    me->mode = mode.
  ENDMETHOD.

  METHOD zif_axp_handler~handle.
    trace = trace && tag.
    CASE mode.
      WHEN `next`.
        next->call( ).
      WHEN `skip`.
        next->skip_route( ).
      WHEN `send`.
        res->send( |{ tag }:{ req->param( `id` ) }:{ req->query( `q` ) }| ).
      WHEN `fail`.
        next->fail( zcx_axp_http_error=>conflict( ) ).
      WHEN `raise`.
        RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `bad input` ).
      WHEN `twice`.
        res->send( `first` ).
        res->send( `second` ).
      WHEN `silent`.
        RETURN.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.


CLASS ltd_error_handler DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_error_handler.
ENDCLASS.


CLASS ltd_error_handler IMPLEMENTATION.

  METHOD zif_axp_error_handler~handle_error.
    res->status( 418 )->send( `handled` ).
  ENDMETHOD.

ENDCLASS.


CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
    DATA rollbacks TYPE i.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.

  METHOD zif_axp_transaction~rollback.
    rollbacks = rollbacks + 1.
  ENDMETHOD.

ENDCLASS.


"! Sends what the handler can see of the request
CLASS ltd_probe DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS ltd_probe IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    res->send( |{ req->get_base_url( ) };{ req->get_path( ) };{ req->param( `org` ) };{ req->param( `id` ) }| ).
  ENDMETHOD.

ENDCLASS.


CLASS ltd_sub_router DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    CLASS-DATA setups TYPE i.
ENDCLASS.


CLASS ltd_sub_router IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    setups = setups + 1.
    app->get( path = `/items/:id` handler = NEW ltd_probe( ) ).
    app->get( path = `/fail` handler = NEW ltd_handler( tag = `f` mode = `raise` ) ).
  ENDMETHOD.

ENDCLASS.


CLASS ltd_target DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    METHODS read
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response.
    METHODS wrong
      IMPORTING req TYPE REF TO zif_axp_request.
ENDCLASS.


CLASS ltd_target IMPLEMENTATION.

  METHOD read.
    res->send( req->param( `id` ) ).
  ENDMETHOD.

  METHOD wrong.
    RETURN.
  ENDMETHOD.

ENDCLASS.


"! One request including the registration of all routes, averaged over many runs
CLASS ltc_benchmark DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    CONSTANTS limit_microseconds TYPE i VALUE 1000.
    CONSTANTS runs TYPE i VALUE 200.

    METHODS routing_stays_under_1ms FOR TESTING.

    METHODS average
      IMPORTING routes        TYPE i
                path          TYPE string
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_benchmark IMPLEMENTATION.

  METHOD routing_stays_under_1ms.
    DATA(one) = average( routes = 1 path = `/resource1/7` ).
    DATA(first) = average( routes = 100 path = `/resource1/7` ).
    DATA(middle) = average( routes = 100 path = `/resource50/7` ).
    DATA(last) = average( routes = 100 path = `/resource100/7` ).
    DATA(none) = average( routes = 100 path = `/nothing/7` ).
    DATA(report) = |one={ one } first={ first } middle={ middle } last={ last } none={ none }|.
    cl_abap_unit_assert=>assert_true(
      act = xsdbool( last < limit_microseconds AND none < limit_microseconds )
      msg = report ).
  ENDMETHOD.

  METHOD average.
    DATA(handler) = NEW ltd_handler( tag = `` mode = `send` ).
    DATA(paths) = VALUE string_table( FOR i = 1 WHILE i <= routes ( |/resource{ i }/:id| ) ).
    DATA(transaction) = NEW ltd_transaction( ).

    DATA(started) = utclong_current( ).
    DO runs TIMES.
      DATA(app) = zcl_axp_app=>create( transaction = transaction ).
      LOOP AT paths INTO DATA(pattern).
        app->routes( )->get( path = pattern handler = handler ).
      ENDLOOP.
      app->handle( NEW zcl_axp_adapter_fake( method = `GET` path = path ) ).
    ENDDO.
    result = utclong_diff( high = utclong_current( ) low = started ) * 1000000 / runs.
  ENDMETHOD.

ENDCLASS.


CLASS ltc_pipeline DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    DATA app TYPE REF TO zif_axp_app.
    DATA cut TYPE REF TO zcl_axp_app.
    DATA transaction TYPE REF TO ltd_transaction.

    METHODS setup.
    METHODS wrong_method_is_405 FOR TESTING.
    METHODS options_lists_methods FOR TESTING.
    METHODS head_uses_get_without_body FOR TESTING.
    METHODS route_and_all FOR TESTING.
    METHODS mount_strips_prefix FOR TESTING.
    METHODS mount_is_lazy_and_falls_back FOR TESTING.
    METHODS mount_error_reaches_parent FOR TESTING.
    METHODS wildcard_mount_is_rejected FOR TESTING.
    METHODS param_runs_once FOR TESTING.
    METHODS method_as_handler FOR TESTING.
    METHODS wrong_signature_is_rejected FOR TESTING.
    METHODS error_status_rolls_back FOR TESTING.
    METHODS success_keeps_changes FOR TESTING.

    METHODS routes_with_params FOR TESTING.
    METHODS unknown_path_is_404 FOR TESTING.
    METHODS middleware_runs_in_order FOR TESTING.
    METHODS skip_route_leaves_route FOR TESTING.
    METHODS fail_reaches_error_handler FOR TESTING.
    METHODS raised_error_has_odata_shape FOR TESTING.
    METHODS second_send_fails_request FOR TESTING.
    METHODS silent_handler_is_500 FOR TESTING.

    METHODS run
      IMPORTING method        TYPE string DEFAULT `GET`
                path          TYPE string
                query         TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_adapter_fake.
ENDCLASS.


CLASS ltc_pipeline IMPLEMENTATION.

  METHOD setup.
    CLEAR ltd_handler=>trace.
    CLEAR ltd_sub_router=>setups.
    transaction = NEW #( ).
    " these tests are about the pipeline; the protection is tested in zcl_axp_router
    cut = zcl_axp_app=>create( transaction = transaction csrf = abap_false ).
    app = cut->routes( ).
  ENDMETHOD.

  METHOD wrong_method_is_405.
    app->get( path = `/orders` handler = NEW ltd_handler( tag = `A` mode = `send` ) ).
    DATA(actual) = run( method = `POST` path = `/orders` ).
    cl_abap_unit_assert=>assert_equals( exp = 405 act = actual->status ).
    cl_abap_unit_assert=>assert_equals( exp = `GET, HEAD, OPTIONS`
                                        act = actual->response_headers[ name = `allow` ]-value ).
  ENDMETHOD.

  METHOD options_lists_methods.
    app->get( path = `/orders` handler = NEW ltd_handler( tag = `A` mode = `send` ) ).
    app->post( path = `/orders` handler = NEW ltd_handler( tag = `B` mode = `send` ) ).
    DATA(actual) = run( method = `OPTIONS` path = `/orders` ).
    cl_abap_unit_assert=>assert_equals( exp = 204 act = actual->status ).
    cl_abap_unit_assert=>assert_equals( exp = `GET, HEAD, OPTIONS, POST`
                                        act = actual->response_headers[ name = `allow` ]-value ).
    cl_abap_unit_assert=>assert_initial( ltd_handler=>trace ).
  ENDMETHOD.

  METHOD head_uses_get_without_body.
    app->get( path = `/orders` handler = NEW ltd_handler( tag = `A` mode = `send` ) ).
    DATA(actual) = run( method = `HEAD` path = `/orders` ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = actual->status ).
    cl_abap_unit_assert=>assert_initial( actual->response_text ).
    cl_abap_unit_assert=>assert_equals( exp = `A` act = ltd_handler=>trace ).
  ENDMETHOD.

  METHOD route_and_all.
    app->all( path = `/orders` handler = NEW ltd_handler( `*` ) ).
    app->route( `/orders` )->get( handler = NEW ltd_handler( tag = `G` mode = `send` )
      )->post( handler = NEW ltd_handler( tag = `P` mode = `send` ) ).
    run( method = `POST` path = `/orders` ).
    cl_abap_unit_assert=>assert_equals( exp = `*P` act = ltd_handler=>trace ).
  ENDMETHOD.

  METHOD mount_strips_prefix.
    app->mount( path = `/orgs/:org` router = NEW ltd_sub_router( ) ).
    DATA(actual) = run( `/orgs/acme/items/5` ).
    cl_abap_unit_assert=>assert_equals( exp = `/orgs/acme;/items/5;acme;5` act = actual->response_text ).
  ENDMETHOD.

  METHOD mount_is_lazy_and_falls_back.
    app->mount( path = `/sub` router = NEW ltd_sub_router( ) ).
    app->get( path = `/sub/other` handler = NEW ltd_probe( ) ).
    app->get( path = `/plain` handler = NEW ltd_probe( ) ).

    run( `/plain` ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = ltd_sub_router=>setups ).

    " nothing in the sub-router matches, so the parent continues with its full path
    cl_abap_unit_assert=>assert_equals( exp = `;/sub/other;;` act = run( `/sub/other` )->response_text ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = ltd_sub_router=>setups ).
  ENDMETHOD.

  METHOD mount_error_reaches_parent.
    app->mount( path = `/sub` router = NEW ltd_sub_router( ) ).
    app->use_error( NEW ltd_error_handler( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 418 act = run( `/sub/fail` )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = transaction->rollbacks ).
  ENDMETHOD.

  METHOD wildcard_mount_is_rejected.
    TRY.
        app->mount( path = `/a/*` router = NEW ltd_sub_router( ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_framework_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

  METHOD param_runs_once.
    app->param( name = `id` handler = NEW ltd_handler( `p` ) ).
    app->get( path = `/a/:id` handler = NEW ltd_handler( `1` ) ).
    app->get( path = `/a/:id` handler = NEW ltd_handler( tag = `2` mode = `send` ) ).
    DATA(actual) = run( `/a/7` ).
    cl_abap_unit_assert=>assert_equals( exp = `p12` act = ltd_handler=>trace ).
    cl_abap_unit_assert=>assert_equals( exp = `2:7:` act = actual->response_text ).
  ENDMETHOD.

  METHOD method_as_handler.
    app->get( path = `/a/:id` handler = zcl_axp=>method( obj = NEW ltd_target( ) meth = `read` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `42` act = run( `/a/42` )->response_text ).
  ENDMETHOD.

  METHOD wrong_signature_is_rejected.
    LOOP AT VALUE string_table( ( `wrong` ) ( `missing` ) ) INTO DATA(name).
      TRY.
          zcl_axp=>method( obj = NEW ltd_target( ) meth = name ).
          cl_abap_unit_assert=>fail( name ).
        CATCH zcx_axp_framework_error ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD error_status_rolls_back.
    app->get( path = `/raise` handler = NEW ltd_handler( tag = `1` mode = `raise` ) ).
    run( `/raise` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = transaction->rollbacks ).
  ENDMETHOD.

  METHOD success_keeps_changes.
    app->get( path = `/a` handler = NEW ltd_handler( tag = `1` mode = `send` ) ).
    run( `/a` ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = transaction->rollbacks ).
  ENDMETHOD.

  METHOD run.
    result = NEW #( method = method path = path query = query ).
    cut->handle( result ).
  ENDMETHOD.

  METHOD routes_with_params.
    app->get( path = `/orders/:id` handler = NEW ltd_handler( tag = `A` mode = `send` ) ).
    DATA(actual) = run( path = `/orders/7` query = `q=a%26b+c` ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = actual->status ).
    cl_abap_unit_assert=>assert_equals( exp = `A:7:a&b c` act = actual->response_text ).
  ENDMETHOD.

  METHOD unknown_path_is_404.
    app->get( path = `/orders` handler = NEW ltd_handler( tag = `A` mode = `send` ) ).
    DATA(actual) = run( `/nothing` ).
    cl_abap_unit_assert=>assert_equals( exp = 404 act = actual->status ).
    " no cache may give the 404 out again once the path or row exists
    cl_abap_unit_assert=>assert_equals( exp = `no-store` act = actual->response_headers[ name = `cache-control` ]-value ).
  ENDMETHOD.

  METHOD middleware_runs_in_order.
    app->use( NEW ltd_handler( `1` ) ).
    app->use( handler = NEW ltd_handler( `x` ) path = `/admin` ).
    app->use( NEW ltd_handler( `2` ) ).
    app->get( path = `/orders` handler = NEW ltd_handler( tag = `3` mode = `send` ) ).
    run( `/orders` ).
    cl_abap_unit_assert=>assert_equals( exp = `123` act = ltd_handler=>trace ).
  ENDMETHOD.

  METHOD skip_route_leaves_route.
    app->get( path = `/a` handlers = VALUE #( ( NEW ltd_handler( tag = `1` mode = `skip` ) )
                                              ( NEW ltd_handler( tag = `2` mode = `send` ) ) ) ).
    app->get( path = `/a` handler = NEW ltd_handler( tag = `3` mode = `send` ) ).
    run( `/a` ).
    cl_abap_unit_assert=>assert_equals( exp = `13` act = ltd_handler=>trace ).
  ENDMETHOD.

  METHOD fail_reaches_error_handler.
    app->get( path = `/a` handler = NEW ltd_handler( tag = `1` mode = `fail` ) ).
    app->get( path = `/a` handler = NEW ltd_handler( tag = `2` mode = `send` ) ).
    app->use_error( NEW ltd_error_handler( ) ).
    DATA(actual) = run( `/a` ).
    cl_abap_unit_assert=>assert_equals( exp = 418 act = actual->status ).
    cl_abap_unit_assert=>assert_equals( exp = `1` act = ltd_handler=>trace ).
  ENDMETHOD.

  METHOD raised_error_has_odata_shape.
    app->get( path = `/a` handler = NEW ltd_handler( tag = `1` mode = `raise` ) ).
    DATA(actual) = run( `/a` ).
    cl_abap_unit_assert=>assert_equals( exp = 422 act = actual->status ).
    cl_abap_unit_assert=>assert_char_cp( act = actual->response_text
                                         exp = `{"error":{"code":"UNPROCESSABLE_CONTENT","message":"bad input"*` ).
  ENDMETHOD.

  METHOD second_send_fails_request.
    app->get( path = `/a` handler = NEW ltd_handler( tag = `1` mode = `twice` ) ).
    " the second send fails and the request is rolled back, so it must not report success
    cl_abap_unit_assert=>assert_equals( exp = 500 act = run( `/a` )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = transaction->rollbacks ).
  ENDMETHOD.

  METHOD silent_handler_is_500.
    app->get( path = `/a` handler = NEW ltd_handler( tag = `1` mode = `silent` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 500 act = run( `/a` )->status ).
  ENDMETHOD.

ENDCLASS.
