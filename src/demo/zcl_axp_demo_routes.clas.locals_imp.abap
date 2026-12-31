"! Plugin and lifecycle listener: marks every response
CLASS lcl_powered_by DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_plugin.
    INTERFACES zif_axp_lifecycle.
ENDCLASS.


CLASS lcl_powered_by IMPLEMENTATION.
  METHOD zif_axp_plugin~install.
    app->lifecycle( me ).
  ENDMETHOD.

  METHOD zif_axp_lifecycle~on_before_send.
    res->set( name = `x-powered-by` value = `AXP` ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_where DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_where IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    res->send( |{ req->get_method( ) } { req->get_base_url( ) } { req->get_path( ) }| ).
  ENDMETHOD.
ENDCLASS.


"! The same data as JSON or CSV, whichever the Accept header prefers
CLASS lcl_report DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_report IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    IF res->format( VALUE #( ( `application/json` ) ( `text/csv` ) ) ) = `text/csv`.
      res->send( |item,count\r\nwidget,2\r\n| ).
    ELSE.
      res->send( `[{"item":"widget","count":2}]` ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.


"! Shows what the framework received, to check decoding against a live server
CLASS lcl_echo DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_echo IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    TYPES:
      BEGIN OF ty_echo,
        value TYPE string,
        q     TYPE string,
        url   TYPE string,
      END OF ty_echo.
    res->json( VALUE ty_echo( value = req->param( `value` )
                              q     = req->query( `q` )
                              url   = req->get_original_url( ) ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_mark_count DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_mark_count IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    TYPES:
      BEGIN OF ty_count,
        rows TYPE i,
      END OF ty_count.
    DATA count TYPE ty_count.
    SELECT COUNT(*) FROM zr_axpdemomark INTO @count-rows.
    res->json( count ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_mark_then_fail DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_mark_then_fail IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    INSERT zr_axpdemomark FROM @( VALUE #( markId = `M1` ) ).
    RAISE EXCEPTION zcx_axp_http_error=>conflict( message = |Row written (sy-subrc { sy-subrc }), then failed| ).
  ENDMETHOD.
ENDCLASS.


"! Reads a JSON body into a typed structure and returns it
CLASS lcl_body_echo DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_body_echo IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    TYPES:
      BEGIN OF ty_body,
        order_id   TYPE string,
        order_date TYPE d,
        item_count TYPE i,
        is_open    TYPE abap_bool,
      END OF ty_body.
    DATA body TYPE ty_body.
    IF req->get_method( ) = `POST`.
      req->body_json( CHANGING data = body ).
    ENDIF.
    res->json( body ).
  ENDMETHOD.
ENDCLASS.


"! Returns any JSON object with the number of its members added
CLASS lcl_tree_echo DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_tree_echo IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    DATA body TYPE REF TO zif_axp_json_node.
    req->body_json( CHANGING data = body ).
    IF body->get_kind( ) <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Send a JSON object` ).
    ENDIF.
    body->set( name = `members` value = zcl_axp_json_tree=>number( body->size( ) ) ).
    res->json( body ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_form_echo DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
ENDCLASS.


CLASS lcl_form_echo IMPLEMENTATION.
  METHOD zif_axp_handler~handle.
    res->send( |a={ req->form( `a` ) };b={ req->form( `b` ) }| ).
  ENDMETHOD.
ENDCLASS.
