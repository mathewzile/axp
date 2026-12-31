CLASS zcl_axp_demo_routes DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.



CLASS zcl_axp_demo_routes IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    app->use( zcl_axp_mw=>request_id( ) ).
    app->use( zcl_axp_mw=>logger( ) ).
    app->use( zcl_axp_mw=>gzip( ) ).
    app->use( zcl_axp_mw=>etag( ) ).
    app->use( zcl_axp_mw=>body_limit( ) ).

    " every POST, PUT, PATCH and DELETE needs a CSRF token: fetch it with a GET
    app->use( path = `/form` handler = zcl_axp_mw=>urlencoded_body( ) ).
    app->post( path = `/form` handler = NEW lcl_form_echo( ) ).
    " JSON without a fixed structure
    app->post( path = `/tree` handler = NEW lcl_tree_echo( ) ).

    app->mount( path = `/orders` router = NEW zcl_axp_demo_orders( ) ).
    app->mount( path = `/files` router = NEW zcl_axp_demo_files( ) ).
    " proves its origin by signature, so no CSRF token. A real receiver reads its secret
    " from protected storage, not from code
    app->csrf_exempt( `/webhook` ).
    app->post( path     = `/webhook`
               handlers = VALUE #( ( zcl_axp_mw=>signature( `demo-secret-not-for-production` ) )
                                   ( NEW zcl_axp_demo_webhook( ) ) )
               meta     = VALUE #( summary = `Signed webhook` ) ).
    " a plugin that listens to the request lifecycle
    app->install( NEW lcl_powered_by( ) ).
    " one handler for everything below the prefix
    app->subtree( path = `/anything` handler = NEW lcl_where( ) ).
    app->get( path = `/report` handler = NEW lcl_report( ) ).
    app->get( path = `/echo/:value` handler = NEW lcl_echo( ) ).
    app->post( path = `/echo` handler = NEW lcl_body_echo( ) ).
    " POST writes a row and then fails; GET shows that the row did not survive
    app->route( `/rollback-check`
      )->get( handler = NEW lcl_mark_count( )
      )->post( handler = NEW lcl_mark_then_fail( ) ).
  ENDMETHOD.

ENDCLASS.
