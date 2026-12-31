CLASS zcl_axp_request DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_request.

    METHODS constructor
      IMPORTING adapter TYPE REF TO zif_axp_adapter.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_data,
        key   TYPE string,
        value TYPE REF TO data,
      END OF ty_data,
      BEGIN OF ty_object,
        key   TYPE string,
        value TYPE REF TO object,
      END OF ty_object.

    DATA adapter TYPE REF TO zif_axp_adapter.
    " method and path are read for every layer, so keep them
    DATA method TYPE string.
    DATA path TYPE string.
    DATA base_url TYPE string.
    DATA params TYPE zif_axp_adapter=>ty_fields.
    DATA query_fields TYPE zif_axp_adapter=>ty_fields.
    DATA query_parsed TYPE abap_bool.
    DATA header_fields TYPE zif_axp_adapter=>ty_fields.
    DATA headers_read TYPE abap_bool.
    DATA form_fields TYPE zif_axp_adapter=>ty_fields.
    DATA data_bag TYPE HASHED TABLE OF ty_data WITH UNIQUE KEY key.
    DATA object_bag TYPE HASHED TABLE OF ty_object WITH UNIQUE KEY key.

    METHODS parse_query.

    METHODS decode
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.

    "! Quality the Accept header gives a type, from its most specific matching range
    METHODS quality
      IMPORTING accept        TYPE string
                type          TYPE string
      RETURNING VALUE(result) TYPE decfloat34.
ENDCLASS.



CLASS zcl_axp_request IMPLEMENTATION.

  METHOD constructor.
    me->adapter = adapter.
  ENDMETHOD.


  METHOD zif_axp_request~get_method.
    IF method IS INITIAL.
      method = to_upper( adapter->get_method( ) ).
    ENDIF.
    result = method.
  ENDMETHOD.


  METHOD zif_axp_request~get_path.
    IF path IS INITIAL.
      path = adapter->get_path( ).
      IF path IS INITIAL.
        path = `/`.
      ELSEIF path(1) <> `/`.
        path = |/{ path }|.
      ENDIF.
    ENDIF.
    result = path.
  ENDMETHOD.


  METHOD zif_axp_request~get_base_url.
    result = base_url.
  ENDMETHOD.


  METHOD zif_axp_request~set_mount.
    me->base_url = base_url.
    me->path = path.
  ENDMETHOD.


  METHOD zif_axp_request~get_original_url.
    result = base_url && zif_axp_request~get_path( ).
    DATA(query_string) = adapter->get_query_string( ).
    IF query_string IS NOT INITIAL.
      result = |{ result }?{ query_string }|.
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_request~param.
    result = VALUE #( params[ name = name ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD zif_axp_request~get_params.
    result = params.
  ENDMETHOD.


  METHOD zif_axp_request~set_params.
    me->params = params.
  ENDMETHOD.


  METHOD zif_axp_request~query.
    IF query_parsed = abap_false.
      parse_query( ).
    ENDIF.
    result = VALUE #( query_fields[ name = name ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD parse_query.
    DATA pairs TYPE string_table.
    SPLIT adapter->get_query_string( ) AT `&` INTO TABLE pairs.
    LOOP AT pairs INTO DATA(pair) WHERE table_line IS NOT INITIAL.
      SPLIT pair AT `=` INTO DATA(name) DATA(value).
      " SPLIT would cut at every further '=', so take everything after the first one
      value = COND #( WHEN contains( val = pair sub = `=` )
                      THEN substring_after( val = pair sub = `=` ) ).
      INSERT VALUE #( name = decode( name ) value = decode( value ) ) INTO TABLE query_fields.
    ENDLOOP.
    query_parsed = abap_true.
  ENDMETHOD.


  METHOD decode.
    result = cl_web_http_utility=>unescape_url( replace( val = value sub = `+` with = ` ` occ = 0 ) ).
  ENDMETHOD.


  METHOD zif_axp_request~header.
    IF headers_read = abap_false.
      LOOP AT adapter->get_header_fields( ) INTO DATA(field).
        INSERT VALUE #( name = to_lower( field-name ) value = field-value ) INTO TABLE header_fields.
      ENDLOOP.
      headers_read = abap_true.
    ENDIF.
    result = VALUE #( header_fields[ name = to_lower( name ) ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD zif_axp_request~is.
    DATA(actual) = to_lower( zif_axp_request~header( `content-type` ) ).
    result = xsdbool( contains( val = actual sub = to_lower( content_type ) ) ).
  ENDMETHOD.


  METHOD zif_axp_request~accepts.
    DATA(accept) = to_lower( zif_axp_request~header( `accept` ) ).
    IF accept IS INITIAL.
      result = VALUE #( types[ 1 ] OPTIONAL ).
      RETURN.
    ENDIF.

    " the first of equally liked types wins, so the order of the offer matters
    DATA best TYPE decfloat34.
    LOOP AT types INTO DATA(type).
      DATA(liked) = quality( accept = accept type = to_lower( type ) ).
      IF liked > best.
        best = liked.
        result = type.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD quality.
    DATA ranges TYPE string_table.
    SPLIT accept AT `,` INTO TABLE ranges.

    DATA(closest) = 0.
    LOOP AT ranges INTO DATA(range).
      DATA parts TYPE string_table.
      SPLIT range AT `;` INTO TABLE parts.
      DATA(media) = condense( VALUE string( parts[ 1 ] OPTIONAL ) ).
      DATA(specificity) = COND i( WHEN media = type THEN 3
                                  WHEN media = |{ segment( val = type index = 1 sep = `/` ) }/*| THEN 2
                                  WHEN media = `*/*` THEN 1
                                  ELSE 0 ).
      IF specificity <= closest.
        CONTINUE.
      ENDIF.
      closest = specificity.
      result = 1.
      LOOP AT parts INTO DATA(part) FROM 2.
        DATA(parameter) = condense( val = part from = ` ` to = `` ).
        IF matches( val = parameter pcre = `q=(0(\.\d{0,3})?|1(\.0{0,3})?)` ).
          result = substring( val = parameter off = 2 ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD zif_axp_request~body_text.
    result = adapter->get_body_text( ).
  ENDMETHOD.


  METHOD zif_axp_request~body_binary.
    result = adapter->get_body_binary( ).
  ENDMETHOD.


  METHOD zif_axp_request~body_json.
    zcl_axp_json=>parse( EXPORTING json = zcl_axp_json=>decode_utf8( adapter->get_body_binary( ) )
                         CHANGING  data = data ).
  ENDMETHOD.


  METHOD zif_axp_request~form.
    result = VALUE #( form_fields[ name = name ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD zif_axp_request~set_form.
    form_fields = fields.
  ENDMETHOD.


  METHOD zif_axp_request~check_csrf.
    result = adapter->check_csrf( ).
  ENDMETHOD.


  METHOD zif_axp_request~set_data.
    DELETE TABLE data_bag WITH TABLE KEY key = key.
    INSERT VALUE #( key = key value = value ) INTO TABLE data_bag.
  ENDMETHOD.


  METHOD zif_axp_request~get_data.
    result = VALUE #( data_bag[ key = key ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD zif_axp_request~set_object.
    DELETE TABLE object_bag WITH TABLE KEY key = key.
    INSERT VALUE #( key = key value = value ) INTO TABLE object_bag.
  ENDMETHOD.


  METHOD zif_axp_request~get_object.
    result = VALUE #( object_bag[ key = key ]-value OPTIONAL ).
  ENDMETHOD.

ENDCLASS.
