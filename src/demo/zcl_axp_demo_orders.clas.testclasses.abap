CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


" The ABAP SQL test double framework does not find table entities on this system, so each test empties the real
" table entity, writes its own rows, and rolls everything back at its end. Nothing commits.
CLASS ltc_orders DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.

    METHODS creates_and_reads FOR TESTING.
    METHODS rejects_bad_and_double FOR TESTING.
    METHODS replaces_and_changes FOR TESTING.
    METHODS deletes FOR TESTING.
    METHODS needs_a_csrf_token FOR TESTING.

    METHODS call
      IMPORTING method        TYPE string
                url           TYPE string
                body          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
ENDCLASS.


CLASS ltc_orders IMPLEMENTATION.

  METHOD setup.
    DELETE FROM zr_axpdemoorder.
  ENDMETHOD.

  METHOD teardown.
    ROLLBACK WORK.
  ENDMETHOD.

  METHOD call.
    DATA(client) = NEW zcl_axp_test_client( app_setup   = NEW zcl_axp_demo_orders( )
                                            transaction = NEW ltd_transaction( ) ).
    result = client->request( method  = method
                              url     = url
                              body    = body
                              headers = VALUE #( ( name = `content-type` value = `application/json` )
                                                 ( name = `x-csrf-token` value = `valid` ) ) ).
  ENDMETHOD.

  METHOD creates_and_reads.
    DATA(order) = `{"orderId":"A1","customer":"Acme","quantity":2,"note":""}`.
    call( method = `POST` url = `/` body = order )->expect_status( 201
      )->expect_header( name = `location` expected = `orders/A1` ).
    call( method = `GET` url = `/A1` )->expect_status( 200 )->expect_json( order ).
    call( method = `GET` url = `/` )->expect_json( |[{ order }]| ).
    call( method = `GET` url = `/A2` )->expect_status( 404 ).
    call( method = `GET` url = `/A1234567890` )->expect_status( 404 ).
  ENDMETHOD.

  METHOD rejects_bad_and_double.
    call( method = `POST` url = `/` body = `{"orderId":"A/1","customer":"Acme","quantity":1}` )->expect_status( 422 ).
    call( method = `POST` url = `/` body = `{"orderId":"A1","quantity":1}` )->expect_status( 422 ).
    call( method = `POST` url = `/` body = `{"orderId":"A1","customer":"Acme","quantity":0}` )->expect_status( 422 ).
    call( method = `POST` url = `/` body = `{"orderId":"A1234567890","customer":"x","quantity":1}` )->expect_status( 400 ).
    call( method = `POST` url = `/` body = `{"orderId":"A1","customer":"Acme","quantity":1}` )->expect_status( 201 ).
    call( method = `POST` url = `/` body = `{"orderId":"A1","customer":"Acme","quantity":1}` )->expect_status( 409 ).
  ENDMETHOD.

  METHOD replaces_and_changes.
    call( method = `POST` url = `/` body = `{"orderId":"A1","customer":"Acme","quantity":2,"note":"first"}` ).

    call( method = `PATCH` url = `/A1` body = `{"quantity":5}` )->expect_status( 200
      )->expect_json( `{"orderId":"A1","customer":"Acme","quantity":5,"note":"first"}` ).
    " PUT replaces, so the note is gone
    call( method = `PUT` url = `/A1` body = `{"customer":"Globex","quantity":1}` )->expect_status( 200
      )->expect_json( `{"orderId":"A1","customer":"Globex","quantity":1,"note":""}` ).
    " and that is what is stored
    call( method = `GET` url = `/A1` )->expect_json( `{"orderId":"A1","customer":"Globex","quantity":1,"note":""}` ).
    call( method = `PATCH` url = `/A1` body = `{"orderId":"B1"}` )->expect_status( 422 ).
    call( method = `PUT` url = `/B1` body = `{"customer":"x","quantity":1}` )->expect_status( 404 ).
  ENDMETHOD.

  METHOD deletes.
    call( method = `POST` url = `/` body = `{"orderId":"A1","customer":"Acme","quantity":2}` ).
    call( method = `DELETE` url = `/A1` )->expect_status( 204 ).
    call( method = `DELETE` url = `/A1` )->expect_status( 404 ).
  ENDMETHOD.

  METHOD needs_a_csrf_token.
    NEW zcl_axp_test_client( app_setup   = NEW zcl_axp_demo_orders( )
                             transaction = NEW ltd_transaction( )
                             csrf_token  = abap_false
      )->post( url = `/` body = `{}` )->expect_status( 403 ).
  ENDMETHOD.

ENDCLASS.
