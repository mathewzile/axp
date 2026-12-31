CLASS ltc_tree DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS round_trips_all_kinds FOR TESTING RAISING zcx_axp_http_error.
    METHODS keeps_escapes_and_unicode FOR TESTING RAISING zcx_axp_http_error.
    METHODS reads_values FOR TESTING RAISING zcx_axp_http_error.
    METHODS builds_a_response FOR TESTING RAISING zcx_axp_http_error.
    METHODS replaces_and_removes FOR TESTING RAISING zcx_axp_http_error.
    METHODS rejects_invalid_json FOR TESTING.
    METHODS rejects_missing_and_wrong_kind FOR TESTING RAISING zcx_axp_http_error.
    METHODS converts_to_and_from_data FOR TESTING RAISING zcx_axp_http_error.
    METHODS works_through_zcl_axp_json FOR TESTING RAISING zcx_axp_http_error.
    METHODS rejects_bytes_not_utf8 FOR TESTING RAISING zcx_axp_http_error.
ENDCLASS.


CLASS ltc_tree IMPLEMENTATION.

  METHOD round_trips_all_kinds.
    DATA(json) = `{"s":"a","n":-1.50,"e":1E+3,"t":true,"f":false,"z":null,"o":{},"a":[],"deep":[{"x":[1,[2]]}]}`.
    cl_abap_unit_assert=>assert_equals( exp = json act = zcl_axp_json_tree=>parse( json )->stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `7` act = zcl_axp_json_tree=>parse( `7` )->stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `""` act = zcl_axp_json_tree=>parse( `""` )->stringify( ) ).
  ENDMETHOD.

  METHOD keeps_escapes_and_unicode.
    DATA(value) = |a "quote" \\ <tag> & Zürich 東京{ cl_abap_char_utilities=>newline }end |.
    DATA(object) = zcl_axp_json_tree=>object( )->set( name = `k"y` value = zcl_axp_json_tree=>text( value ) ).
    DATA(copy) = zcl_axp_json_tree=>parse( object->stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = value act = copy->get( `k"y` )->as_string( ) ).
  ENDMETHOD.

  METHOD reads_values.
    DATA(root) = zcl_axp_json_tree=>parse( `{"name":"x","qty":2.5,"open":true,"items":[10,20],"none":null}` ).
    cl_abap_unit_assert=>assert_equals( exp = `x` act = root->get( `name` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '2.5' ) act = root->get( `qty` )->as_number( ) ).
    cl_abap_unit_assert=>assert_true( root->get( `open` )->as_boolean( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = root->get( `items` )->size( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 20 act = CONV i( root->get( `items` )->at( 2 )->as_number( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = zif_axp_json_node=>kind-null act = root->get( `none` )->get_kind( ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `name` ) ( `qty` ) ( `open` ) ( `items` ) ( `none` ) )
                                        act = root->names( ) ).
  ENDMETHOD.

  METHOD builds_a_response.
    DATA(items) = zcl_axp_json_tree=>array(
      )->add( zcl_axp_json_tree=>number( 1 )
      )->add( zcl_axp_json_tree=>boolean( abap_false )
      )->add( zcl_axp_json_tree=>null( ) ).
    DATA(root) = zcl_axp_json_tree=>object( )->set( name = `@odata.count` value = zcl_axp_json_tree=>number( -3 )
                                        )->set( name = `value` value = items ).
    cl_abap_unit_assert=>assert_equals( exp = `{"@odata.count":-3,"value":[1,false,null]}` act = root->stringify( ) ).
  ENDMETHOD.

  METHOD replaces_and_removes.
    DATA(root) = zcl_axp_json_tree=>parse( `{"a":1,"b":2,"c":3}` ).
    root->set( name = `b` value = zcl_axp_json_tree=>text( `new` ) ).
    root->remove( `a` ).
    cl_abap_unit_assert=>assert_equals( exp = `{"b":"new","c":3}` act = root->stringify( ) ).
    cl_abap_unit_assert=>assert_false( root->has( `a` ) ).
    " the last of two members with one name wins
    cl_abap_unit_assert=>assert_equals( exp = `{"a":2}` act = zcl_axp_json_tree=>parse( `{"a":1,"a":2}` )->stringify( ) ).
  ENDMETHOD.

  METHOD rejects_invalid_json.
    LOOP AT VALUE string_table( ( `` ) ( `{` ) ( `{"a":}` ) ( `{} x` ) ( `<a/>` ) ( `nul` ) ) INTO DATA(json).
      TRY.
          zcl_axp_json_tree=>parse( json ).
          cl_abap_unit_assert=>fail( |Accepted: { json }| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD rejects_missing_and_wrong_kind.
    DATA(root) = zcl_axp_json_tree=>parse( `{"a":"1","l":[]}` ).
    TRY.
        root->get( `b` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(missing).
        cl_abap_unit_assert=>assert_equals( exp = `b` act = missing->target ).
    ENDTRY.
    TRY.
        root->get( `a` )->as_number( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error ##NO_HANDLER.
    ENDTRY.
    TRY.
        root->get( `l` )->at( 1 ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

  METHOD converts_to_and_from_data.
    TYPES:
      BEGIN OF ty_order,
        order_id TYPE string,
        quantity TYPE i,
      END OF ty_order.
    DATA(tree) = zcl_axp_json_tree=>from_data( VALUE ty_order( order_id = `A` quantity = 2 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A` act = tree->get( `orderId` )->as_string( ) ).

    DATA order TYPE ty_order.
    tree->to_data( CHANGING data = order ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE ty_order( order_id = `A` quantity = 2 ) act = order ).
  ENDMETHOD.

  METHOD rejects_bytes_not_utf8.
    " {"a":"ü"} in UTF-8, with and without a byte order mark
    cl_abap_unit_assert=>assert_equals( exp = `{"a":"ü"}`
                                        act = zcl_axp_json=>decode_utf8( CONV #( '7B2261223A22C3BC227D' ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{"a":"ü"}`
                                        act = zcl_axp_json=>decode_utf8( CONV #( 'EFBBBF7B2261223A22C3BC227D' ) ) ).
    " the same in Latin-1
    TRY.
        zcl_axp_json=>decode_utf8( CONV #( '7B2261223A22FC227D' ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.

  METHOD works_through_zcl_axp_json.
    DATA node TYPE REF TO zif_axp_json_node.
    cl_abap_unit_assert=>assert_equals( exp = `null` act = zcl_axp_json=>stringify( node ) ).
    zcl_axp_json=>parse( EXPORTING json = `{"any":[1]}` CHANGING data = node ).
    cl_abap_unit_assert=>assert_equals( exp = `{"any":[1]}` act = zcl_axp_json=>stringify( node ) ).
  ENDMETHOD.

ENDCLASS.
