CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


" The ABAP SQL test double framework does not find table entities on this system, so the rows go into the real
" table entity and are rolled back after each test. Nothing commits.
CLASS ltc_files DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS teardown.

    METHODS stores_and_returns_as_download FOR TESTING.
    METHODS rejects_names_and_size FOR TESTING.

    METHODS call
      IMPORTING method        TYPE string
                path          TYPE string
                body          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_adapter_fake.
ENDCLASS.


CLASS ltc_files IMPLEMENTATION.

  METHOD teardown.
    ROLLBACK WORK.
  ENDMETHOD.

  METHOD call.
    result = NEW #( method  = method
                    path    = path
                    body    = body
                    headers = VALUE #( ( name = `content-type` value = `text/html` )
                                       ( name = `x-csrf-token` value = `valid` ) ) ).
    zcl_axp_app=>create( setup       = NEW zcl_axp_demo_files( )
                         transaction = NEW ltd_transaction( ) )->handle( result ).
  ENDMETHOD.

  METHOD stores_and_returns_as_download.
    cl_abap_unit_assert=>assert_equals( exp = 201 act = call( method = `PUT` path = `/ut_a.html` body = `<b>hi</b>` )->status ).
    DATA(actual) = call( method = `GET` path = `/ut_a.html` ).
    cl_abap_unit_assert=>assert_equals(
      exp = `<b>hi</b>`
      act = cl_abap_conv_codepage=>create_in( )->convert( actual->response_binary ) ).
    " uploaded HTML must come back as a download, not as a page
    cl_abap_unit_assert=>assert_equals(
      exp = `attachment; filename="ut_a.html"`
      act = actual->response_headers[ name = `content-disposition` ]-value ).
    cl_abap_unit_assert=>assert_equals( exp = `nosniff`
                                        act = actual->response_headers[ name = `x-content-type-options` ]-value ).

    cl_abap_unit_assert=>assert_equals( exp = 204 act = call( method = `DELETE` path = `/ut_a.html` )->status ).
    cl_abap_unit_assert=>assert_equals( exp = 404 act = call( method = `GET` path = `/ut_a.html` )->status ).
  ENDMETHOD.

  METHOD rejects_names_and_size.
    cl_abap_unit_assert=>assert_equals( exp = 422 act = call( method = `PUT` path = `/a"b` body = `x` )->status ).
    cl_abap_unit_assert=>assert_equals(
      exp = 413
      act = call( method = `PUT` path = `/big` body = repeat( val = `a` occ = 262145 ) )->status ).
  ENDMETHOD.

ENDCLASS.
