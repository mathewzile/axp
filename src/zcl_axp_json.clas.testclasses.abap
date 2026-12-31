"! Guards the reason for choosing this library: 100 rows, written and read with checks
CLASS ltc_speed DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    CONSTANTS write_limit_microseconds TYPE i VALUE 3000.
    CONSTANTS read_limit_microseconds TYPE i VALUE 20000.

    METHODS hundred_rows_stay_fast FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltc_speed IMPLEMENTATION.

  METHOD hundred_rows_stay_fast.
    TYPES:
      BEGIN OF ty_row,
        order_id      TYPE string,
        customer_name TYPE string,
        net_amount    TYPE p LENGTH 8 DECIMALS 2,
        item_count    TYPE i,
        order_date    TYPE d,
        is_open       TYPE abap_bool,
      END OF ty_row,
      ty_rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.

    DATA(rows) = VALUE ty_rows( FOR i = 1 WHILE i <= 100
      ( order_id = |{ i }| customer_name = `Acme Corporation` net_amount = '120.50' item_count = i
        order_date = '20261211' is_open = abap_true ) ).
    DATA parsed TYPE ty_rows.

    DATA(start) = utclong_current( ).
    DO 20 TIMES.
      DATA(json) = zcl_axp_json=>stringify( rows ).
    ENDDO.
    DATA(written) = utclong_current( ).
    DO 20 TIMES.
      CLEAR parsed.
      zcl_axp_json=>parse( EXPORTING json = json CHANGING data = parsed ).
    ENDDO.
    DATA(write_time) = CONV i( utclong_diff( high = written low = start ) * 50000 ).
    DATA(read_time) = CONV i( utclong_diff( high = utclong_current( ) low = written ) * 50000 ).

    cl_abap_unit_assert=>assert_equals( exp = rows act = parsed ).
    cl_abap_unit_assert=>assert_true(
      act = xsdbool( write_time < write_limit_microseconds AND read_time < read_limit_microseconds )
      msg = |write={ write_time } read={ read_time }| ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_json DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_item,
        item_no  TYPE n LENGTH 6,
        quantity TYPE i,
      END OF ty_item,
      BEGIN OF ty_order,
        order_id      TYPE string,
        item_count    TYPE i,
        is_open       TYPE abap_bool,
        is_paid       TYPE abap_boolean,
        net_amount    TYPE p LENGTH 8 DECIMALS 2,
        order_date    TYPE d,
        order_time    TYPE t,
        created_at    TYPE utclong,
        changed_at    TYPE timestampl,
        items         TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY,
      END OF ty_order.

    METHODS writes_json_types FOR TESTING.
    METHODS reads_what_it_writes FOR TESTING RAISING cx_static_check.
    METHODS accepts_valid_variants FOR TESTING RAISING cx_static_check.
    METHODS rejects_bad_syntax FOR TESTING.
    METHODS rejects_wrong_shape FOR TESTING.
    METHODS rejects_bad_values FOR TESTING.
    METHODS rejects_values_that_change FOR TESTING.
    METHODS accepts_values_that_fit FOR TESTING RAISING cx_static_check.

    TYPES:
      BEGIN OF ty_fixed,
        code   TYPE c LENGTH 3,
        num    TYPE n LENGTH 4,
        amount TYPE p LENGTH 8 DECIMALS 2,
        count  TYPE i,
        flag   TYPE abap_bool,
        paid   TYPE abap_boolean,
        sent   TYPE xsdboolean,
      END OF ty_fixed.
    METHODS sample
      RETURNING VALUE(result) TYPE ty_order.

    "! Returns the error target, or `accepted`
    METHODS outcome
      IMPORTING json          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_json IMPLEMENTATION.

  METHOD sample.
    result = VALUE #( order_id = `1` item_count = 3 is_open = abap_true is_paid = abap_false
                      net_amount = '120.50' order_date = '20261211' order_time = '134501'
                      created_at = '2026-12-11 13:45:01.1234567' changed_at = '20261211134501'
                      items = VALUE #( ( item_no = '000010' quantity = 2 ) ) ).
  ENDMETHOD.

  METHOD writes_json_types.
    cl_abap_unit_assert=>assert_equals(
      exp = `{"orderId":"1","itemCount":3,"isOpen":true,"isPaid":false,"netAmount":120.50,` &&
            `"orderDate":"2026-12-11","orderTime":"13:45:01","createdAt":"2026-12-11T13:45:01.1234567Z",` &&
            `"changedAt":"2026-12-11T13:45:01.0000000Z","items":[{"itemNo":"000010","quantity":2}]}`
      act = zcl_axp_json=>stringify( sample( ) ) ).
  ENDMETHOD.

  METHOD reads_what_it_writes.
    DATA actual TYPE ty_order.
    zcl_axp_json=>parse( EXPORTING json = zcl_axp_json=>stringify( sample( ) ) CHANGING data = actual ).
    cl_abap_unit_assert=>assert_equals( exp = sample( ) act = actual ).
  ENDMETHOD.

  METHOD accepts_valid_variants.
    cl_abap_unit_assert=>assert_equals(
      exp = `accepted`
      act = outcome( `{"orderId":null,"orderDate":"","unknown":{"a":[1]},"items":[]}` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `accepted`
      act = outcome( `{"orderDate":"20240229","orderTime":"235959","isOpen":true}` ) ).
    DATA names TYPE string_table.
    zcl_axp_json=>parse( EXPORTING json = `["a","b"]` CHANGING data = names ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( names ) ).
  ENDMETHOD.

  METHOD rejects_bad_syntax.
    LOOP AT VALUE string_table( ( `` ) ( `hello` ) ( `{"orderId":` ) ( `{"itemCount":1}xyz` )
                                ( `{"itemCount":1,}` ) ( `{'a':1}` ) ( `<a/>` ) ) INTO DATA(json).
      cl_abap_unit_assert=>assert_equals( exp = `` act = outcome( json ) msg = json ).
    ENDLOOP.
  ENDMETHOD.

  METHOD rejects_wrong_shape.
    cl_abap_unit_assert=>assert_equals( exp = `itemCount` act = outcome( `{"itemCount":{"a":1}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderId` act = outcome( `{"orderId":["a"]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `items` act = outcome( `{"items":{}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `items[2]` act = outcome( `{"items":[{},5]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `items[1]/quantity`
                                        act = outcome( `{"items":[{"quantity":[]}]}` ) ).
  ENDMETHOD.

  METHOD rejects_bad_values.
    cl_abap_unit_assert=>assert_equals( exp = `orderDate` act = outcome( `{"orderDate":"tomorrow"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderDate` act = outcome( `{"orderDate":"2026-02-31"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ORDER_DATE` act = outcome( `{"ORDER_DATE":"2026-13-01"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderTime` act = outcome( `{"orderTime":"25:00:00"}` ) ).
    " rejected by /UI2/CL_JSON itself, so no target
    cl_abap_unit_assert=>assert_equals( exp = `` act = outcome( `{"itemCount":"abc"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `` act = outcome( `{"itemCount":99999999999}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `` act = outcome( `{"createdAt":"soon"}` ) msg = `utclong` ).
    cl_abap_unit_assert=>assert_equals( exp = `` act = outcome( `{"changedAt":"soon"}` ) msg = `timestampl` ).
  ENDMETHOD.

  METHOD rejects_values_that_change.
    LOOP AT VALUE string_table(
        ( `code:{"code":"ABCD"}` ) ( `code:{"code":1234}` )
        ( `num:{"num":"12345"}` ) ( `num:{"num":123456}` ) ( `num:{"num":"12a"}` )
        ( `num:{"num":-1}` ) ( `num:{"num":true}` )
        ( `amount:{"amount":1.239}` ) ( `amount:{"amount":"1.239"}` ) ( `amount:{"amount":1.5e-3}` )
        ( `amount:{"amount":0.30000000000000004}` )
        ( `count:{"count":1.5}` )
        ( `flag:{"flag":"no"}` ) ( `flag:{"flag":"N"}` ) ( `flag:{"flag":"X"}` )
        ( `flag:{"flag":""}` ) ( `flag:{"flag":1}` )
        ( `paid:{"paid":"N"}` ) ( `sent:{"sent":"true"}` ) ) INTO DATA(case).
      SPLIT case AT `:` INTO DATA(target) DATA(rest).
      DATA(json) = substring_after( val = case sub = `:` ).
      DATA actual TYPE ty_fixed.
      TRY.
          zcl_axp_json=>parse( EXPORTING json = json CHANGING data = actual ).
          cl_abap_unit_assert=>fail( msg = |Accepted { json }| quit = if_abap_unit_constant=>quit-no ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = target act = error->target msg = json
                                              quit = if_abap_unit_constant=>quit-no ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD accepts_values_that_fit.
    DATA actual TYPE ty_fixed.
    zcl_axp_json=>parse( EXPORTING json = `{"code":"AB   ","num":"0012","amount":"-1.2000","count":2.0,"flag":true}`
                         CHANGING  data = actual ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE ty_fixed( code = `AB` num = '0012' amount = '-1.20' count = 2 flag = abap_true )
      act = actual ).
    zcl_axp_json=>parse( EXPORTING json = `{"code":123,"num":7}` CHANGING data = actual ).
    cl_abap_unit_assert=>assert_equals( exp = `0007` act = |{ actual-num }| ).
    " /UI2/CL_JSON cannot read exponent notation; it says so instead of storing something else
    TRY.
        zcl_axp_json=>parse( EXPORTING json = `{"amount":1e3}` CHANGING data = actual ).
        cl_abap_unit_assert=>fail( `Exponent notation is now accepted` ).
      CATCH zcx_axp_http_error.
    ENDTRY.
  ENDMETHOD.

  METHOD outcome.
    DATA actual TYPE ty_order.
    TRY.
        zcl_axp_json=>parse( EXPORTING json = json CHANGING data = actual ).
        result = `accepted`.
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
        result = error->target.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
