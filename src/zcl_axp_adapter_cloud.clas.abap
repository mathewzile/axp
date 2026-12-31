CLASS zcl_axp_adapter_cloud DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_adapter.

    METHODS constructor
      IMPORTING request  TYPE REF TO if_web_http_request
                response TYPE REF TO if_web_http_response.

    "! The platform's ~path_info is decoded and turns '+' into a space, so the encoded
    "! path is cut out of ~request_uri after the service name
    CLASS-METHODS raw_path
      IMPORTING request_uri        TYPE string
                path_info          TYPE string
                path_info_expanded TYPE string
      RETURNING VALUE(result)      TYPE string.

  PRIVATE SECTION.
    DATA request TYPE REF TO if_web_http_request.
    DATA response TYPE REF TO if_web_http_response.

    "! Reads a request header field, including the ~ pseudo fields
    METHODS field
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_axp_adapter_cloud IMPLEMENTATION.

  METHOD constructor.
    me->request = request.
    me->response = response.
  ENDMETHOD.


  METHOD field.
    TRY.
        result = request->get_header_field( name ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = |Cannot read { name }| previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_method.
    TRY.
        result = request->get_method( ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot read the method` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_path.
    result = raw_path( request_uri        = field( `~request_uri` )
                       path_info          = field( `~path_info` )
                       path_info_expanded = field( `~path_info_expanded` ) ).
  ENDMETHOD.


  METHOD raw_path.
    " expanded = /sap/<service>/<path_info>, so removing path_info leaves the service root
    DATA(root) = path_info_expanded.
    IF path_info IS NOT INITIAL AND strlen( root ) >= strlen( path_info ).
      root = substring( val = root len = strlen( root ) - strlen( path_info ) ).
    ENDIF.
    root = shift_right( val = root sub = `/` ).

    DATA parts TYPE string_table.
    SPLIT root AT `/` INTO TABLE parts.
    DATA(service) = VALUE string( parts[ lines( parts ) ] OPTIONAL ).

    SPLIT request_uri AT `?` INTO DATA(uri) DATA(query) ##NEEDED.
    DATA(offset) = COND i( WHEN service IS NOT INITIAL
                           THEN find( val = |{ uri }/| sub = |/{ service }/| case = abap_false )
                           ELSE -1 ).
    IF offset < 0.
      result = path_info.
      RETURN.
    ENDIF.

    " skip '/<service>' and keep the slash that follows it
    DATA(start) = offset + strlen( service ) + 1.
    IF start < strlen( uri ).
      result = substring( val = uri off = start ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_query_string.
    result = field( `~query_string` ).
  ENDMETHOD.


  METHOD zif_axp_adapter~get_header_fields.
    TRY.
        result = VALUE #( FOR header IN request->get_header_fields( )
                          ( name = header-name value = header-value ) ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot read the headers` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_body_text.
    TRY.
        result = request->get_text( ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot read the body` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~get_body_binary.
    TRY.
        result = request->get_binary( ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot read the body` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~check_csrf.
    TRY.
        result = cl_http_service_utility=>handle_csrf( request = request response = response ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot check the CSRF token` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_status.
    TRY.
        response->set_status( i_code = code ).
        IF code = 404.
          " the ICM keeps the URLs that were not found (its UFO cache) and answers them itself, whatever
          " cache-control says: a row created a moment later would stay missing
          response->server_cache_expire_rel( expires_rel = 0 no_ufo_cache = abap_true ).
        ENDIF.
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot set the status` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_header.
    TRY.
        response->set_header_field( i_name = name i_value = value ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = |Cannot set header { name }| previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_body_text.
    TRY.
        response->set_text( i_text = text ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot set the body` previous = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_axp_adapter~set_body_binary.
    TRY.
        response->set_binary( i_data = data ).
      CATCH cx_web_message_error INTO DATA(error).
        RAISE EXCEPTION NEW zcx_axp_framework_error( message = `Cannot set the body` previous = error ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
