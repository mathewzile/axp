CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_sink DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_log_sink.
    DATA entries TYPE STANDARD TABLE OF zif_axp_log_sink=>ty_entry WITH EMPTY KEY.
ENDCLASS.


CLASS ltd_sink IMPLEMENTATION.
  METHOD zif_axp_log_sink~write.
    INSERT entry INTO TABLE entries.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_deny DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_authorization.
ENDCLASS.


CLASS ltd_deny IMPLEMENTATION.
  METHOD zif_axp_authorization~is_authorized.
    result = xsdbool( req->query( `who` ) = `me` ).
  ENDMETHOD.
ENDCLASS.


"! Answers according to the last path segment
CLASS ltd_handler DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS ltd_handler IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    CASE req->get_path( ).
      WHEN `/form`.
        res->send( |{ req->form( `a` ) };{ req->form( `b` ) }| ).
      WHEN `/big`.
        res->send( repeat( val = `abcdefgh` occ = 500 ) ).
      WHEN `/crash`.
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `boom` ).
      WHEN `/send-then-raise`.
        res->send( `all good` ).
        RAISE EXCEPTION zcx_axp_http_error=>conflict( ).
      WHEN OTHERS.
        res->send( `hello` ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_middleware DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    DATA app TYPE REF TO zcl_axp_app.

    METHODS setup.
    METHODS keeps_a_clean_request_id FOR TESTING.
    METHODS replaces_a_bad_request_id FOR TESTING.
    METHODS limits_body_size FOR TESTING.
    METHODS requires_json FOR TESTING.
    METHODS reads_urlencoded_forms FOR TESTING.
    METHODS answers_304_for_known_etag FOR TESTING.
    METHODS compresses_large_responses FOR TESTING.
    METHODS leaves_small_or_unasked_alone FOR TESTING.
    METHODS blocks_changes_without_token FOR TESTING.
    METHODS blocks_unauthorized_users FOR TESTING.
    METHODS logs_status_and_error FOR TESTING.
    METHODS logs_failures_by_default FOR TESTING.
    METHODS logs_from_the_chosen_level FOR TESTING.
    METHODS error_after_send_is_500 FOR TESTING.

    METHODS use
      IMPORTING middleware TYPE REF TO zif_axp_handler.

    METHODS run
      IMPORTING method        TYPE string DEFAULT `GET`
                path          TYPE string DEFAULT `/a`
                query         TYPE string OPTIONAL
                body          TYPE string OPTIONAL
                headers       TYPE zif_axp_adapter=>ty_fields OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_adapter_fake.

    METHODS header
      IMPORTING response      TYPE REF TO zcl_axp_adapter_fake
                name          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_middleware IMPLEMENTATION.

  METHOD setup.
    app = zcl_axp_app=>create( transaction = NEW ltd_transaction( ) csrf = abap_false ).
  ENDMETHOD.

  METHOD use.
    app->routes( )->use( middleware ).
  ENDMETHOD.

  METHOD run.
    app->routes( )->all( path = `/:any` handler = NEW ltd_handler( ) ).
    result = NEW #( method = method path = path query = query body = body headers = headers ).
    app->handle( result ).
  ENDMETHOD.

  METHOD header.
    result = VALUE #( response->response_headers[ name = name ]-value OPTIONAL ).
  ENDMETHOD.

  METHOD keeps_a_clean_request_id.
    use( zcl_axp_mw=>request_id( ) ).
    DATA(actual) = run( headers = VALUE #( ( name = `x-request-id` value = `abc-123` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `abc-123` act = header( response = actual name = `x-request-id` ) ).
  ENDMETHOD.

  METHOD replaces_a_bad_request_id.
    use( zcl_axp_mw=>request_id( ) ).
    DATA(actual) = run( headers = VALUE #( ( name = `x-request-id` value = `<script>` ) ) ).
    DATA(id) = header( response = actual name = `x-request-id` ).
    cl_abap_unit_assert=>assert_true( xsdbool( strlen( id ) >= 32 AND id <> `<script>` ) ).
  ENDMETHOD.

  METHOD limits_body_size.
    use( zcl_axp_mw=>body_limit( 4 ) ).
    cl_abap_unit_assert=>assert_equals( exp = 413 act = run( method = `POST` body = `12345` )->status ).
  ENDMETHOD.

  METHOD requires_json.
    use( zcl_axp_mw=>json_body( ) ).
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 415 act = run( method = `POST` body = `{}` )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = run( method = `POST` body = `{` headers = json )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = run( method = `POST` body = `{}` headers = json )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = run( )->status ).
  ENDMETHOD.

  METHOD reads_urlencoded_forms.
    use( zcl_axp_mw=>urlencoded_body( ) ).
    DATA(actual) = run(
      method  = `POST`
      path    = `/form`
      body    = `a=1+%26+2&b=x%3Dy`
      headers = VALUE #( ( name = `content-type` value = `application/x-www-form-urlencoded` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1 & 2;x=y` act = actual->response_text ).
  ENDMETHOD.

  METHOD answers_304_for_known_etag.
    use( zcl_axp_mw=>etag( ) ).
    DATA(first) = run( ).
    DATA(tag) = header( response = first name = `etag` ).
    cl_abap_unit_assert=>assert_not_initial( tag ).

    DATA(second) = run( headers = VALUE #( ( name = `if-none-match` value = tag ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 304 act = second->status ).
    cl_abap_unit_assert=>assert_initial( second->response_text ).
    cl_abap_unit_assert=>assert_initial( second->response_binary ).
  ENDMETHOD.

  METHOD compresses_large_responses.
    use( zcl_axp_mw=>gzip( ) ).
    DATA(actual) = run( path    = `/big`
                        headers = VALUE #( ( name = `accept-encoding` value = `gzip, br` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `gzip` act = header( response = actual name = `content-encoding` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( xstrlen( actual->response_binary ) < 200 ) ).
    " gzip magic and, at the end, the original length 4000 in little-endian order
    DATA(binary) = actual->response_binary.
    DATA(end) = xstrlen( binary ) - 4.
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( '1F8B' ) act = CONV xstring( binary(2) ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( 'A00F0000' ) act = CONV xstring( binary+end(4) ) ).
  ENDMETHOD.

  METHOD leaves_small_or_unasked_alone.
    use( zcl_axp_mw=>gzip( ) ).
    DATA(small) = run( headers = VALUE #( ( name = `accept-encoding` value = `gzip` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `hello` act = small->response_text ).
    cl_abap_unit_assert=>assert_initial( header( response = run( path = `/big` ) name = `content-encoding` ) ).
  ENDMETHOD.

  METHOD blocks_changes_without_token.
    use( zcl_axp_mw=>csrf( ) ).
    DATA(refused) = run( method = `POST` ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = refused->status ).
    cl_abap_unit_assert=>assert_equals( exp = `Required` act = header( response = refused name = `x-csrf-token` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 200
      act = run( method = `POST` headers = VALUE #( ( name = `x-csrf-token` value = `valid` ) ) )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = run( )->status ).
  ENDMETHOD.

  METHOD blocks_unauthorized_users.
    use( zcl_axp_mw=>auth_scope( NEW ltd_deny( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = run( )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = run( query = `who=me` )->status ).
  ENDMETHOD.

  METHOD logs_status_and_error.
    DATA(sink) = NEW ltd_sink( ).
    use( zcl_axp_mw=>request_id( ) ).
    use( zcl_axp_mw=>logger( sink = sink ) ).
    run( path = `/crash` query = `secret=1` headers = VALUE #( ( name = `x-request-id` value = `r1` ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( sink->entries ) ).
    DATA(entry) = sink->entries[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `r1` act = entry-request_id ).
    cl_abap_unit_assert=>assert_equals( exp = `/crash` act = entry-path ).
    cl_abap_unit_assert=>assert_equals( exp = 500 act = entry-status ).
    cl_abap_unit_assert=>assert_equals( exp = `boom` act = entry-error ).
  ENDMETHOD.

  METHOD logs_failures_by_default.
    DATA(sink) = NEW ltd_sink( ).
    use( zcl_axp_mw=>logger( sink = sink ) ).
    run( ).
    cl_abap_unit_assert=>assert_initial( sink->entries ).

    run( path = `/send-then-raise` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( sink->entries ) ).
  ENDMETHOD.

  METHOD logs_from_the_chosen_level.
    DATA(everything) = NEW ltd_sink( ).
    DATA(errors) = NEW ltd_sink( ).
    use( zcl_axp_mw=>logger( level = zif_axp_log_sink=>level-all sink = everything ) ).
    use( zcl_axp_mw=>logger( level = zif_axp_log_sink=>level-error sink = errors ) ).
    use( zcl_axp_mw=>body_limit( 4 ) ).
    run( ).
    run( method = `POST` body = `12345` ).

    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( everything->entries ) ).
    cl_abap_unit_assert=>assert_initial( errors->entries ).
  ENDMETHOD.

  METHOD error_after_send_is_500.
    use( zcl_axp_mw=>request_id( ) ).
    DATA(actual) = run( path = `/send-then-raise` ).
    cl_abap_unit_assert=>assert_equals( exp = 500 act = actual->status ).
    cl_abap_unit_assert=>assert_char_cp( exp = `{"error":*` act = actual->response_text ).
    " headers set by middleware survive the replacement
    cl_abap_unit_assert=>assert_not_initial( header( response = actual name = `x-request-id` ) ).
  ENDMETHOD.

ENDCLASS.
