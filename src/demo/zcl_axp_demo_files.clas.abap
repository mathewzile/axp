"! File upload and download on the table entity ZR_AXPDemoFile; mount it as a router.
"! The body of PUT /:name is the file itself.
CLASS zcl_axp_demo_files DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.

    METHODS upload
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    METHODS download
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.
    METHODS remove
      IMPORTING req TYPE REF TO zif_axp_request
                res TYPE REF TO zif_axp_response
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The file name of the path; 422 unless it is safe in a header
    METHODS file_name
      IMPORTING req           TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE zr_axpdemofile-name
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_axp_demo_files IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    app->use( zcl_axp_mw=>body_limit( 262144 ) ).
    app->route( `/:name`
      )->put( handler = zcl_axp=>method( obj = me meth = `upload` )
              meta    = VALUE #( summary = `Upload a file, at most 256 KB` )
      )->get( handler = zcl_axp=>method( obj = me meth = `download` )
              meta    = VALUE #( summary = `Download a file` )
      )->delete( handler = zcl_axp=>method( obj = me meth = `remove` ) ).
  ENDMETHOD.


  METHOD upload.
    DATA(content_type) = req->header( `content-type` ).
    IF content_type IS INITIAL OR strlen( content_type ) > 100.
      content_type = `application/octet-stream`.
    ENDIF.
    DATA(row) = VALUE zr_axpdemofile( name        = file_name( req )
                                      contentType = content_type
                                      content     = req->body_binary( ) ).
    MODIFY zr_axpdemofile FROM @row.
    res->status( 201 )->end( ).
  ENDMETHOD.


  METHOD download.
    DATA(name) = file_name( req ).
    SELECT SINGLE contentType, content
      FROM zr_axpdemofile
      WHERE name = @name
      INTO @DATA(file).
    IF sy-subrc <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No file { name }| ).
    ENDIF.
    " the type is what the uploader claimed: never let a browser render it on this origin
    res->set( name = `content-disposition` value = |attachment; filename="{ name }"| ).
    res->set( name = `x-content-type-options` value = `nosniff` ).
    res->type( CONV #( file-contentType ) ).
    res->send_binary( file-content ).
  ENDMETHOD.


  METHOD remove.
    DATA(name) = file_name( req ).
    DELETE FROM zr_axpdemofile WHERE name = @name.
    IF sy-subrc <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No file { name }| ).
    ENDIF.
    res->status( 204 )->end( ).
  ENDMETHOD.


  METHOD file_name.
    DATA(name) = req->param( `name` ).
    IF NOT matches( val = name pcre = `[A-Za-z0-9._-]{1,100}` ).
      RAISE EXCEPTION zcx_axp_http_error=>unprocessable( message = `Names have letters, digits, . - or _`
                                                         target  = `name` ).
    ENDIF.
    result = name.
  ENDMETHOD.

ENDCLASS.
