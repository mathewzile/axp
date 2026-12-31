"! Express-style path patterns: /orders, /:id, /:lang?, /:id(\d+), /files/*
"! A parameter or wildcard must fill a whole segment. Compiled on first use.
CLASS zcl_axp_path_matcher DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING pattern        TYPE string
                case_sensitive TYPE abap_bool DEFAULT abap_false
                strict         TYPE abap_bool DEFAULT abap_false
                end            TYPE abap_bool DEFAULT abap_true.

    METHODS match
      IMPORTING path          TYPE string
      EXPORTING params        TYPE zif_axp_adapter=>ty_fields
      RETURNING VALUE(result) TYPE abap_bool.

  PRIVATE SECTION.
    DATA pattern TYPE string.
    DATA case_sensitive TYPE abap_bool.
    DATA strict TYPE abap_bool.
    DATA end TYPE abap_bool.

    DATA compiled TYPE abap_bool.
    DATA is_static TYPE abap_bool.
    "! Literal start of the pattern, checked before anything is compiled
    DATA prefix TYPE string.
    DATA regex TYPE string.
    DATA names TYPE string_table.

    METHODS compile.

    METHODS compile_param
      IMPORTING segment       TYPE string
      RETURNING VALUE(result) TYPE string.

    METHODS has_prefix
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS match_static
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_path_matcher IMPLEMENTATION.

  METHOD constructor.
    me->pattern = pattern.
    me->case_sensitive = case_sensitive.
    me->strict = strict.
    me->end = end.

    " cheap analysis only: most routes are rejected by the prefix and never compiled
    DATA(dynamic_at) = find_any_of( val = pattern sub = `:*` ).
    DATA(literal) = COND string( WHEN dynamic_at < 0 THEN pattern
                                 ELSE substring( val = pattern len = dynamic_at ) ).
    " a parameter inside a segment is an error; leave it to compile( ) to report
    IF dynamic_at < 0 OR literal CP `*/`.
      prefix = shift_right( val = literal sub = `/` ).
    ENDIF.
    is_static = xsdbool( dynamic_at < 0 AND prefix IS NOT INITIAL ).
  ENDMETHOD.


  METHOD match.
    CLEAR params.
    IF has_prefix( path ) = abap_false.
      RETURN.
    ENDIF.

    IF is_static = abap_true.
      result = match_static( path ).
      RETURN.
    ENDIF.

    IF compiled = abap_false.
      compile( ).
    ENDIF.

    TRY.
        DATA(matcher) = cl_abap_regex=>create_pcre( pattern     = regex
                                                    ignore_case = xsdbool( case_sensitive = abap_false )
                                                    extended    = abap_false
          )->create_matcher( text = path ).

        IF matcher->match( ) = abap_false.
          RETURN.
        ENDIF.

        LOOP AT names INTO DATA(name).
          " the path is still encoded; '+' is a literal in a path, so protect it
          DATA(value) = replace( val = matcher->get_submatch( sy-tabix ) sub = `+` with = `%2B` occ = 0 ).
          INSERT VALUE #( name  = name
                          value = cl_web_http_utility=>unescape_url( value ) ) INTO TABLE params.
        ENDLOOP.
        result = abap_true.
      CATCH cx_sy_regex cx_sy_matcher INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message  = |Invalid route pattern { pattern }|
                                                     previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD compile.
    DATA segments TYPE string_table.
    DATA body TYPE string.

    SPLIT pattern AT `/` INTO TABLE segments.
    DELETE segments WHERE table_line IS INITIAL.

    LOOP AT segments INTO DATA(segment).
      IF segment = `*`.
        APPEND `0` TO names.
        body = body && `/(.*)`.
      ELSEIF segment(1) = `:`.
        body = body && compile_param( segment ).
      ELSEIF segment CA `:*`.
        RAISE EXCEPTION NEW zcx_axp_framework_error(
          message = |Parameter or wildcard must fill a whole segment: { pattern }| ).
      ELSE.
        body = body && `/` && replace( val  = segment
                                       pcre = `([.^$|?+()\[\]{}\\])`
                                       with = `\\$1`
                                       occ  = 0 ).
      ENDIF.
    ENDLOOP.

    IF segments IS INITIAL.
      " match( ) covers the whole path, so a prefix pattern has to consume the rest
      regex = COND #( WHEN end = abap_false THEN `^.*`
                      WHEN strict = abap_true THEN `^/$`
                      ELSE `^/?$` ).
    ELSE.
      DATA(trailing) = COND string( WHEN strict = abap_false THEN `/?`
                                    WHEN pattern CP `*/` THEN `/`
                                    ELSE `` ).
      regex = `^` && body && trailing && COND string( WHEN end = abap_true THEN `$` ELSE `(?=/|$).*` ).
    ENDIF.

    compiled = abap_true.
  ENDMETHOD.


  METHOD compile_param.
    DATA name TYPE string.
    DATA constraint TYPE string.
    DATA optional TYPE string.

    FIND PCRE `^:(\w+)(?:\((.+)\))?(\?)?$` IN segment SUBMATCHES name constraint optional.
    IF sy-subrc <> 0.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = |Invalid parameter { segment } in { pattern }| ).
    ENDIF.

    IF constraint IS INITIAL.
      constraint = `[^/]+`.
    ELSEIF contains( val = constraint pcre = `\((?!\?)` ).
      " a capture group would shift the parameter positions
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = |Use (?:...) for groups in { pattern }| ).
    ENDIF.

    APPEND name TO names.
    result = COND #( WHEN optional IS INITIAL THEN |/({ constraint })|
                     ELSE |(?:/({ constraint }))?| ).
  ENDMETHOD.


  METHOD has_prefix.
    DATA(length) = strlen( prefix ).
    IF length = 0.
      result = abap_true.
    ELSEIF strlen( path ) >= length.
      " the prefix must end at a segment boundary: /resource1 is not a prefix of /resource10
      IF strlen( path ) > length AND substring( val = path off = length len = 1 ) <> `/`.
        RETURN.
      ENDIF.
      DATA(start) = substring( val = path len = length ).
      result = xsdbool( COND string( WHEN case_sensitive = abap_true THEN start ELSE to_lower( start ) )
                      = COND string( WHEN case_sensitive = abap_true THEN prefix ELSE to_lower( prefix ) ) ).
    ENDIF.
  ENDMETHOD.


  METHOD match_static.
    " the caller has already compared the prefix, which is the whole static pattern
    DATA(rest) = substring( val = path off = strlen( prefix ) ).
    DATA(pattern_has_slash) = xsdbool( pattern CP `*/` ).

    IF strict = abap_true.
      DATA(expected) = COND string( WHEN pattern_has_slash = abap_true THEN `/` ELSE `` ).
      IF end = abap_true.
        result = xsdbool( rest = expected ).
      ELSE.
        result = xsdbool( rest = expected OR ( strlen( rest ) > strlen( expected ) AND rest CP |{ expected }/*| ) ).
      ENDIF.
    ELSEIF end = abap_true.
      result = xsdbool( rest IS INITIAL OR rest = `/` ).
    ELSE.
      result = xsdbool( rest IS INITIAL OR rest CP `/*` ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
