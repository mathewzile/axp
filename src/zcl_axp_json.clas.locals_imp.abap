"! Walks the JSON next to the target type: syntax, shape, dates and times
CLASS lcl_input_check DEFINITION FINAL.
  PUBLIC SECTION.
    "! Types written and read as true and false, in the format /UI2/CL_JSON expects
    CLASS-METHODS bool_types
      RETURNING VALUE(result) TYPE string.

    METHODS run
      IMPORTING json TYPE string
                type TYPE REF TO cl_abap_typedescr
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_field,
        key  TYPE string,
        type TYPE REF TO cl_abap_typedescr,
      END OF ty_field,
      ty_fields TYPE HASHED TABLE OF ty_field WITH UNIQUE KEY key,
      BEGIN OF ty_structure,
        name   TYPE string,
        fields TYPE ty_fields,
      END OF ty_structure.

    DATA reader TYPE REF TO if_sxml_reader.
    " component lists, built once per structure type
    DATA structures TYPE HASHED TABLE OF ty_structure WITH UNIQUE KEY name.

    "! The reader stands on the opening of a value of the given JSON kind
    METHODS check_node
      IMPORTING VALUE(json_kind) TYPE string
                type             TYPE REF TO cl_abap_typedescr
                target           TYPE string
      RAISING   zcx_axp_http_error cx_sxml_parse_error.

    "! Member name of the object member the reader stands on
    METHODS member_name
      RETURNING VALUE(result) TYPE string
      RAISING   cx_sxml_parse_error.

    METHODS check_scalar
      IMPORTING value     TYPE string
                json_kind TYPE string
                type      TYPE REF TO cl_abap_typedescr
                target    TYPE string
      RAISING   zcx_axp_http_error.

    "! Rejects a number with more decimal places than the field keeps
    METHODS check_decimals
      IMPORTING value    TYPE string
                decimals TYPE i
                target   TYPE string
      RAISING   zcx_axp_http_error.

    METHODS field_type
      IMPORTING structure     TYPE REF TO cl_abap_typedescr
                name          TYPE string
      RETURNING VALUE(result) TYPE REF TO cl_abap_typedescr.

    METHODS normalized
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.

    METHODS reject
      IMPORTING message TYPE string
                target  TYPE string OPTIONAL
      RAISING   zcx_axp_http_error.
ENDCLASS.


CLASS lcl_input_check IMPLEMENTATION.

  METHOD bool_types.
    result = /ui2/cl_json=>mc_bool_types && `\TYPE=ABAP_BOOLEAN`.
  ENDMETHOD.


  METHOD run.
    " the sXML reader would also accept XML
    IF matches( val = json pcre = `\s*<[\s\S]*` ).
      reject( `Invalid JSON body` ).
    ENDIF.

    TRY.
        reader = cl_sxml_string_reader=>create( cl_abap_conv_codepage=>create_out( )->convert( json ) ).
        DATA(found) = abap_false.
        " reading on after the value finds anything that follows it
        DO.
          reader->next_node( ).
          IF reader->node_type = if_sxml_node=>co_nt_final.
            EXIT.
          ENDIF.
          IF reader->node_type = if_sxml_node=>co_nt_element_open.
            found = abap_true.
            check_node( json_kind = reader->name type = type target = `` ).
          ENDIF.
        ENDDO.
      CATCH cx_sxml_parse_error cx_sy_conversion_codepage.
        reject( `Invalid JSON body` ).
    ENDTRY.

    IF found = abap_false.
      reject( `Invalid JSON body` ).
    ENDIF.
  ENDMETHOD.


  METHOD check_node.
    " kinds are the sXML element names: object, array, str, num, bool and null
    DATA(expected) = type.
    IF json_kind = `null` OR ( expected IS BOUND AND expected->kind = cl_abap_typedescr=>kind_ref ).
      CLEAR expected.
    ENDIF.

    IF expected IS BOUND.
      DATA(fits) = SWITCH abap_bool( expected->kind
        WHEN cl_abap_typedescr=>kind_struct THEN xsdbool( json_kind = `object` )
        WHEN cl_abap_typedescr=>kind_table THEN xsdbool( json_kind = `array` )
        ELSE xsdbool( json_kind <> `object` AND json_kind <> `array` ) ).
      IF fits = abap_false.
        reject( message = |Unexpected { json_kind } in JSON body| target = target ).
      ENDIF.
    ENDIF.

    DATA line_type TYPE REF TO cl_abap_typedescr.
    IF json_kind = `array` AND expected IS BOUND.
      line_type = CAST cl_abap_tabledescr( expected )->get_table_line_type( ).
    ENDIF.

    DATA value TYPE string.
    DATA(index) = 0.
    DO.
      reader->next_node( ).
      CASE reader->node_type.
        WHEN if_sxml_node=>co_nt_element_open.
          DATA(child_kind) = reader->name.
          IF json_kind = `object`.
            DATA(name) = member_name( ).
            check_node( json_kind = child_kind
                        type      = COND #( WHEN expected IS BOUND
                                            THEN field_type( structure = expected name = name ) )
                        target    = COND #( WHEN target IS INITIAL THEN name ELSE |{ target }/{ name }| ) ).
          ELSE.
            index = index + 1.
            check_node( json_kind = child_kind
                        type      = line_type
                        target    = |{ target }[{ index }]| ).
          ENDIF.

        WHEN if_sxml_node=>co_nt_value.
          value = value && reader->value.

        WHEN if_sxml_node=>co_nt_element_close OR if_sxml_node=>co_nt_final.
          EXIT.
      ENDCASE.
    ENDDO.

    IF expected IS BOUND AND expected->kind = cl_abap_typedescr=>kind_elem.
      check_scalar( value = value json_kind = json_kind type = expected target = target ).
    ENDIF.
  ENDMETHOD.


  METHOD member_name.
    reader->next_attribute( ).
    WHILE reader->node_type = if_sxml_node=>co_nt_attribute.
      IF reader->name = `name`.
        result = reader->value.
      ENDIF.
      reader->next_attribute( ).
    ENDWHILE.
  ENDMETHOD.


  METHOD check_scalar.
    " to ABAP a flag is one character, so "N" would otherwise be stored in it
    IF contains( val = bool_types( ) && `\` sub = type->absolute_name && `\` ).
      IF json_kind <> `bool`.
        reject( message = `Expected true or false in JSON body` target = target ).
      ENDIF.
      RETURN.
    ENDIF.

    IF value IS INITIAL.
      RETURN.
    ENDIF.

    CASE type->type_kind.
      WHEN cl_abap_typedescr=>typekind_date.
        IF NOT matches( val = value pcre = `\d{4}-\d{2}-\d{2}|\d{8}` ).
          reject( message = `Invalid date in JSON body` target = target ).
        ENDIF.
        DATA(date) = CONV d( replace( val = value sub = `-` with = `` occ = 0 ) ).
        " a date that does not exist converts to 0, like the first day of the calendar
        IF date <> '00000000' AND date <> '00010101' AND CONV i( date ) = 0.
          reject( message = `Invalid date in JSON body` target = target ).
        ENDIF.

      WHEN cl_abap_typedescr=>typekind_time.
        IF NOT matches( val = value pcre = `([01]\d|2[0-3]):?[0-5]\d:?[0-5]\d` ).
          reject( message = `Invalid time in JSON body` target = target ).
        ENDIF.

      WHEN cl_abap_typedescr=>typekind_char.
        " true and false are for flags; trailing blanks mean nothing in a character field
        IF json_kind <> `bool`
           AND strlen( shift_right( val = value sub = ` ` ) )
             > CAST cl_abap_elemdescr( type )->length / cl_abap_char_utilities=>charsize.
          reject( message = `Value too long in JSON body` target = target ).
        ENDIF.

      WHEN cl_abap_typedescr=>typekind_num.
        IF NOT matches( val = value pcre = `\d+` )
           OR strlen( value ) > CAST cl_abap_elemdescr( type )->length / cl_abap_char_utilities=>charsize.
          reject( message = `Expected digits that fit the field in JSON body` target = target ).
        ENDIF.

      WHEN cl_abap_typedescr=>typekind_packed.
        check_decimals( value = value decimals = CAST cl_abap_elemdescr( type )->decimals target = target ).

      WHEN cl_abap_typedescr=>typekind_int OR cl_abap_typedescr=>typekind_int1
        OR cl_abap_typedescr=>typekind_int2 OR cl_abap_typedescr=>typekind_int8.
        check_decimals( value = value decimals = 0 target = target ).
    ENDCASE.
  ENDMETHOD.


  METHOD check_decimals.
    " anything else, such as an ISO timestamp for a packed field, is left to /UI2/CL_JSON
    IF NOT matches( val = value pcre = `-?\d+(\.\d+)?([eE][+-]?\d+)?` ).
      RETURN.
    ENDIF.

    TRY.
        DATA(number) = CONV decfloat34( value ).
        IF round( val = number dec = decimals ) <> number.
          reject( message = `Too many decimal places in JSON body` target = target ).
        ENDIF.
      CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
        reject( message = `Number out of range in JSON body` target = target ).
    ENDTRY.
  ENDMETHOD.


  METHOD field_type.
    DATA(type_name) = structure->absolute_name.
    IF NOT line_exists( structures[ name = type_name ] ).
      DATA(entry) = VALUE ty_structure( name = type_name ).
      LOOP AT CAST cl_abap_structdescr( structure )->get_included_view( ) INTO DATA(component).
        INSERT VALUE #( key = normalized( component-name ) type = component-type ) INTO TABLE entry-fields.
      ENDLOOP.
      INSERT entry INTO TABLE structures.
    ENDIF.
    DATA(key) = normalized( name ).
    result = VALUE #( structures[ name = type_name ]-fields[ key = key ]-type OPTIONAL ).
  ENDMETHOD.


  METHOD normalized.
    result = to_upper( replace( val = name sub = `_` with = `` occ = 0 ) ).
  ENDMETHOD.


  METHOD reject.
    RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                            code    = `BAD_REQUEST`
                                            message = message
                                            target  = target ).
  ENDMETHOD.

ENDCLASS.
