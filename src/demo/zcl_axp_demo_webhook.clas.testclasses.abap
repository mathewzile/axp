CLASS ltd_transaction DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_transaction.
ENDCLASS.


CLASS ltd_transaction IMPLEMENTATION.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_webhook DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS accepts_a_signed_body FOR TESTING.
    METHODS rejects_wrong_or_missing FOR TESTING.

    METHODS status_for
      IMPORTING body          TYPE string
                signature     TYPE string
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_webhook IMPLEMENTATION.

  METHOD status_for.
    DATA(app) = zcl_axp_app=>create( transaction = NEW ltd_transaction( ) ).
    app->routes( )->csrf_exempt( `/hook` ).
    app->routes( )->post( path     = `/hook`
                          handlers = VALUE #( ( zcl_axp_mw=>signature( `key` ) ) ( NEW zcl_axp_demo_webhook( ) ) ) ).
    DATA(adapter) = NEW zcl_axp_adapter_fake( method  = `POST`
                                              path    = `/hook`
                                              body    = body
                                              headers = VALUE #( ( name = `x-signature` value = signature ) ) ).
    app->handle( adapter ).
    result = adapter->status.
  ENDMETHOD.

  METHOD accepts_a_signed_body.
    " the published HMAC-SHA256 example for the key `key`
    cl_abap_unit_assert=>assert_equals(
      exp = 202
      act = status_for( body      = `The quick brown fox jumps over the lazy dog`
                        signature = `F7BC83F430538424B13298E6AA6FB143EF4D59A14946175997479DBC2D1A3CD8` ) ).
  ENDMETHOD.

  METHOD rejects_wrong_or_missing.
    cl_abap_unit_assert=>assert_equals( exp = 401 act = status_for( body = `x` signature = `` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 401
      act = status_for( body      = `The quick brown fox jumps over the lazy dog.`
                        signature = `f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8` ) ).
  ENDMETHOD.

ENDCLASS.
