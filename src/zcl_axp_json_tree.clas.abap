"! JSON without a fixed structure: parse a body or build a response node by node
CLASS zcl_axp_json_tree DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! 400 for invalid JSON
    CLASS-METHODS parse
      IMPORTING json          TYPE string
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
    "! A tree of typed data, named as zcl_axp_json=>stringify names it
    CLASS-METHODS from_data
      IMPORTING data          TYPE data
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.

    CLASS-METHODS object
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
    CLASS-METHODS array
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
    CLASS-METHODS text
      IMPORTING value         TYPE csequence
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
    CLASS-METHODS number
      IMPORTING value         TYPE numeric
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
    CLASS-METHODS boolean
      IMPORTING value         TYPE abap_bool
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.
    CLASS-METHODS null
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node.

  PRIVATE SECTION.
    "! The reader stands on the opening of a value of the given kind
    CLASS-METHODS read
      IMPORTING reader        TYPE REF TO if_sxml_reader
                VALUE(kind)   TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_axp_json_node
      RAISING   cx_sxml_parse_error.

    CLASS-METHODS invalid
      RAISING zcx_axp_http_error.
ENDCLASS.



CLASS zcl_axp_json_tree IMPLEMENTATION.

  METHOD parse.
    " the sXML reader would also accept XML
    IF matches( val = json pcre = `\s*<[\s\S]*` ).
      invalid( ).
    ENDIF.

    TRY.
        DATA(reader) = CAST if_sxml_reader(
          cl_sxml_string_reader=>create( cl_abap_conv_codepage=>create_out( )->convert( json ) ) ).
        " reading on after the value finds anything that follows it
        DO.
          reader->next_node( ).
          IF reader->node_type = if_sxml_node=>co_nt_final.
            EXIT.
          ENDIF.
          IF reader->node_type = if_sxml_node=>co_nt_element_open.
            result = read( reader = reader kind = reader->name ).
          ENDIF.
        ENDDO.
      CATCH cx_sxml_parse_error cx_sy_conversion_codepage.
        invalid( ).
    ENDTRY.

    IF result IS NOT BOUND.
      invalid( ).
    ENDIF.
  ENDMETHOD.


  METHOD read.
    DATA(node) = NEW zcl_axp_json_node( kind ).
    DO.
      reader->next_node( ).
      CASE reader->node_type.
        WHEN if_sxml_node=>co_nt_element_open.
          DATA(child_kind) = reader->name.
          IF kind = zif_axp_json_node=>kind-object.
            DATA(name) = ``.
            reader->next_attribute( ).
            WHILE reader->node_type = if_sxml_node=>co_nt_attribute.
              IF reader->name = `name`.
                name = reader->value.
              ENDIF.
              reader->next_attribute( ).
            ENDWHILE.
            node->zif_axp_json_node~set( name = name value = read( reader = reader kind = child_kind ) ).
          ELSE.
            node->zif_axp_json_node~add( read( reader = reader kind = child_kind ) ).
          ENDIF.

        WHEN if_sxml_node=>co_nt_value.
          node->value = node->value && reader->value.

        WHEN if_sxml_node=>co_nt_element_close OR if_sxml_node=>co_nt_final.
          EXIT.
      ENDCASE.
    ENDDO.
    result = node.
  ENDMETHOD.


  METHOD from_data.
    result = parse( zcl_axp_json=>stringify( data ) ).
  ENDMETHOD.


  METHOD object.
    result = NEW zcl_axp_json_node( zif_axp_json_node=>kind-object ).
  ENDMETHOD.


  METHOD array.
    result = NEW zcl_axp_json_node( zif_axp_json_node=>kind-array ).
  ENDMETHOD.


  METHOD text.
    result = NEW zcl_axp_json_node( kind = zif_axp_json_node=>kind-string value = CONV #( value ) ).
  ENDMETHOD.


  METHOD number.
    result = NEW zcl_axp_json_node( kind = zif_axp_json_node=>kind-number value = |{ CONV decfloat34( value ) }| ).
  ENDMETHOD.


  METHOD boolean.
    result = NEW zcl_axp_json_node( kind  = zif_axp_json_node=>kind-boolean
                                    value = COND #( WHEN value = abap_true THEN `true` ELSE `false` ) ).
  ENDMETHOD.


  METHOD null.
    result = NEW zcl_axp_json_node( zif_axp_json_node=>kind-null ).
  ENDMETHOD.


  METHOD invalid.
    RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Invalid JSON body` ).
  ENDMETHOD.

ENDCLASS.
