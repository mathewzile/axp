"! A JSON value. Create nodes with zcl_axp_json_tree.
CLASS zcl_axp_json_node DEFINITION
  PUBLIC
  CREATE PUBLIC
  GLOBAL FRIENDS zcl_axp_json_tree.

  PUBLIC SECTION.
    INTERFACES zif_axp_json_node.

    METHODS constructor
      IMPORTING kind  TYPE string
                value TYPE string OPTIONAL.

  PROTECTED SECTION.
    "! Text of a string, number or boolean
    DATA value TYPE string.

    METHODS write
      IMPORTING writer    TYPE REF TO if_sxml_writer
                in_object TYPE abap_bool DEFAULT abap_false
                name      TYPE string OPTIONAL.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_member,
        name TYPE string,
        node TYPE REF TO zif_axp_json_node,
      END OF ty_member.

    DATA kind TYPE string.
    "! Members of an object in their order, or items of an array without names
    DATA members TYPE STANDARD TABLE OF ty_member WITH EMPTY KEY
                      WITH NON-UNIQUE SORTED KEY by_name COMPONENTS name.

    METHODS expect
      IMPORTING expected TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_axp_json_node IMPLEMENTATION.

  METHOD constructor.
    me->kind = kind.
    me->value = value.
  ENDMETHOD.


  METHOD zif_axp_json_node~get_kind.
    result = kind.
  ENDMETHOD.


  METHOD zif_axp_json_node~size.
    result = lines( members ).
  ENDMETHOD.


  METHOD zif_axp_json_node~names.
    IF kind = zif_axp_json_node=>kind-object.
      result = VALUE #( FOR member IN members ( member-name ) ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_json_node~has.
    result = xsdbool( kind = zif_axp_json_node=>kind-object
                      AND line_exists( members[ KEY by_name name = name ] ) ).
  ENDMETHOD.


  METHOD zif_axp_json_node~get.
    expect( zif_axp_json_node=>kind-object ).
    DATA(index) = line_index( members[ KEY by_name name = name ] ).
    IF index = 0.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                              code    = `BAD_REQUEST`
                                              message = |Property { name } is missing|
                                              target  = name ).
    ENDIF.
    result = members[ KEY by_name name = name ]-node.
  ENDMETHOD.


  METHOD zif_axp_json_node~at.
    expect( zif_axp_json_node=>kind-array ).
    IF index < 1 OR index > lines( members ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The array has no item { index }| ).
    ENDIF.
    result = members[ index ]-node.
  ENDMETHOD.


  METHOD zif_axp_json_node~as_string.
    expect( zif_axp_json_node=>kind-string ).
    result = value.
  ENDMETHOD.


  METHOD zif_axp_json_node~as_number.
    expect( zif_axp_json_node=>kind-number ).
    TRY.
        result = value.
      CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Number out of range in JSON body` ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_json_node~as_boolean.
    expect( zif_axp_json_node=>kind-boolean ).
    result = xsdbool( value = `true` ).
  ENDMETHOD.


  METHOD zif_axp_json_node~set.
    IF kind <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `set( ) needs a JSON object` ).
    ENDIF.
    DATA(index) = line_index( members[ KEY by_name name = name ] ).
    IF index = 0.
      INSERT VALUE #( name = name node = value ) INTO TABLE members.
    ELSE.
      members[ KEY by_name INDEX index ]-node = value.
    ENDIF.
    result = me.
  ENDMETHOD.


  METHOD zif_axp_json_node~add.
    IF kind <> zif_axp_json_node=>kind-array.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = `add( ) needs a JSON array` ).
    ENDIF.
    INSERT VALUE #( node = value ) INTO TABLE members.
    result = me.
  ENDMETHOD.


  METHOD zif_axp_json_node~remove.
    IF kind = zif_axp_json_node=>kind-object.
      DELETE members USING KEY by_name WHERE name = name.
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_json_node~stringify.
    DATA(output) = cl_sxml_string_writer=>create( type = if_sxml=>co_xt_json ).
    write( CAST if_sxml_writer( output ) ).
    result = cl_abap_conv_codepage=>create_in( )->convert( output->get_output( ) ).
  ENDMETHOD.


  METHOD zif_axp_json_node~to_data.
    zcl_axp_json=>parse( EXPORTING json = zif_axp_json_node~stringify( )
                         CHANGING  data = data ).
  ENDMETHOD.


  METHOD expect.
    IF kind <> expected.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |Expected JSON { expected } but found { kind }| ).
    ENDIF.
  ENDMETHOD.


  METHOD write.
    writer->open_element( name = kind ).
    IF in_object = abap_true.
      writer->write_attribute( name = `name` value = name ).
    ENDIF.
    CASE kind.
      WHEN zif_axp_json_node=>kind-object OR zif_axp_json_node=>kind-array.
        DATA(named) = xsdbool( kind = zif_axp_json_node=>kind-object ).
        LOOP AT members INTO DATA(member).
          IF member-node IS BOUND.
            CAST zcl_axp_json_node( member-node )->write( writer = writer in_object = named name = member-name ).
          ENDIF.
        ENDLOOP.
      WHEN zif_axp_json_node=>kind-null.
        " an empty element
      WHEN OTHERS.
        writer->write_value( value ).
    ENDCASE.
    writer->close_element( ).
  ENDMETHOD.

ENDCLASS.
