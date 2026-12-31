"! Typed JSON over /UI2/CL_JSON. ABAP names ORDER_ID map to JSON names orderId and back.
"! Input is checked first, because /UI2/CL_JSON accepts some bad input silently.
"! A variable of type REF TO zif_axp_json_node is written and filled as a JSON tree.
CLASS zcl_axp_json DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CLASS-METHODS stringify
      IMPORTING data          TYPE data
      RETURNING VALUE(result) TYPE string.
    "! The text of a JSON body; 400 if the bytes are not UTF-8. The platform's get_text( )
    "! would replace bad bytes silently.
    CLASS-METHODS decode_utf8
      IMPORTING data          TYPE xstring
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! Syntax only; raises 400
    CLASS-METHODS validate
      IMPORTING json TYPE string
      RAISING   zcx_axp_http_error.
    "! Raises 400 for invalid JSON and for values that do not fit the target
    CLASS-METHODS parse
      IMPORTING json TYPE string
      CHANGING  data TYPE data
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! Whether the data is a variable of type REF TO zif_axp_json_node
    CLASS-METHODS is_node_reference
      IMPORTING data          TYPE data
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_json IMPLEMENTATION.

  METHOD stringify.
    IF is_node_reference( data ).
      DATA node TYPE REF TO zif_axp_json_node.
      node ?= data.
      result = COND #( WHEN node IS BOUND THEN node->stringify( ) ELSE `null` ).
      RETURN.
    ENDIF.
    DATA(writer) = NEW /ui2/cl_json(
      pretty_name    = /ui2/cl_json=>pretty_mode-camel_case
      ts_as_iso8601  = abap_true
      numc_as_string = abap_true
      bool_types     = lcl_input_check=>bool_types( ) ).
    result = writer->serialize_int( data ).
  ENDMETHOD.


  METHOD decode_utf8.
    DATA bytes TYPE xstring.
    bytes = data.
    " a byte order mark may be ignored
    IF xstrlen( bytes ) >= 3 AND bytes(3) = 'EFBBBF'.
      bytes = bytes+3.
    ENDIF.
    TRY.
        result = cl_abap_conv_codepage=>create_in( )->convert( bytes ).
      CATCH cx_sy_conversion_codepage.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The body is not valid UTF-8` ).
    ENDTRY.
  ENDMETHOD.


  METHOD validate.
    NEW lcl_input_check( )->run( json = json type = VALUE #( ) ).
  ENDMETHOD.


  METHOD is_node_reference.
    DATA(type) = cl_abap_typedescr=>describe_by_data( data ).
    result = xsdbool( type->kind = cl_abap_typedescr=>kind_ref
                      AND CAST cl_abap_refdescr( type )->get_referenced_type( )->absolute_name
                          = `\INTERFACE=ZIF_AXP_JSON_NODE` ).
  ENDMETHOD.


  METHOD parse.
    IF is_node_reference( data ).
      data ?= zcl_axp_json_tree=>parse( json ).
      RETURN.
    ENDIF.
    NEW lcl_input_check( )->run( json = json
                                 type = cl_abap_typedescr=>describe_by_data( data ) ).
    TRY.
        NEW /ui2/cl_json( pretty_name = /ui2/cl_json=>pretty_mode-camel_case
                          strict_mode = abap_true )->deserialize_int( EXPORTING json = json
                                                                      CHANGING  data = data ).
      CATCH cx_root INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_http_error( status   = 400
                                                code     = `BAD_REQUEST`
                                                message  = `Invalid JSON body`
                                                previous = error ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
