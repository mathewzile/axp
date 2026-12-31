CLASS ltc_raw_path DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS keeps_encoding FOR TESTING.
    METHODS service_root FOR TESTING.
    METHODS falls_back_to_path_info FOR TESTING.
ENDCLASS.


CLASS ltc_raw_path IMPLEMENTATION.

  METHOD keeps_encoding.
    " values as observed on a live service
    cl_abap_unit_assert=>assert_equals(
      exp = `/echo/x+y%2Bz`
      act = zcl_axp_adapter_cloud=>raw_path(
              request_uri        = `/sap/bc/http/sap/zmy_http/echo/x+y%2Bz?sap-client=100`
              path_info          = `echo/x y+z`
              path_info_expanded = `/sap/ZMY_HTTP/echo/x y+z` ) ).
  ENDMETHOD.

  METHOD service_root.
    cl_abap_unit_assert=>assert_initial(
      zcl_axp_adapter_cloud=>raw_path( request_uri        = `/sap/bc/http/sap/ZMY_HTTP?sap-client=100`
                                       path_info          = ``
                                       path_info_expanded = `/sap/ZMY_HTTP` ) ).
  ENDMETHOD.

  METHOD falls_back_to_path_info.
    cl_abap_unit_assert=>assert_equals(
      exp = `orders`
      act = zcl_axp_adapter_cloud=>raw_path( request_uri        = `/alias/orders`
                                             path_info          = `orders`
                                             path_info_expanded = `/sap/ZMY_HTTP/orders` ) ).
  ENDMETHOD.

ENDCLASS.
