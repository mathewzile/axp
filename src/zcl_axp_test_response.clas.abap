CLASS zcl_axp_test_response DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  FOR TESTING.

  PUBLIC SECTION.
    DATA status TYPE i READ-ONLY.
    DATA body TYPE string READ-ONLY.
    DATA headers TYPE zif_axp_adapter=>ty_fields READ-ONLY.

    METHODS constructor
      IMPORTING status  TYPE i
                body    TYPE string
                headers TYPE zif_axp_adapter=>ty_fields.

    METHODS expect_status
      IMPORTING expected      TYPE i
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS expect_body
      IMPORTING expected      TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    "! Compares the JSON text exactly, including member order
    METHODS expect_json
      IMPORTING expected      TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS expect_header
      IMPORTING name          TYPE string
                expected      TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
ENDCLASS.



CLASS zcl_axp_test_response IMPLEMENTATION.

  METHOD constructor.
    me->status = status.
    me->body = body.
    me->headers = headers.
  ENDMETHOD.


  METHOD expect_status.
    cl_abap_unit_assert=>assert_equals( exp = expected act = status msg = |Status; body: { body }| ).
    result = me.
  ENDMETHOD.


  METHOD expect_body.
    cl_abap_unit_assert=>assert_equals( exp = expected act = body msg = `Body` ).
    result = me.
  ENDMETHOD.


  METHOD expect_json.
    expect_header( name = `content-type` expected = `application/json; charset=utf-8` ).
    result = expect_body( expected ).
  ENDMETHOD.


  METHOD expect_header.
    DATA(actual) = VALUE string( headers[ name = to_lower( name ) ]-value OPTIONAL ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = actual msg = |Header { name }| ).
    result = me.
  ENDMETHOD.

ENDCLASS.
