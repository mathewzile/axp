CLASS ltc_match DEFINITION FINAL FOR TESTING
  RISK LEVEL HARMLESS
  DURATION SHORT.

  PRIVATE SECTION.
    METHODS static_paths FOR TESTING.
    METHODS static_options FOR TESTING.
    METHODS named_params FOR TESTING.
    METHODS optional_param FOR TESTING.
    METHODS constrained_param FOR TESTING.
    METHODS wildcard FOR TESTING.
    METHODS prefix_match FOR TESTING.
    METHODS root FOR TESTING.
    METHODS literal_metacharacters FOR TESTING.
    METHODS rejects_bad_patterns FOR TESTING.

    METHODS check
      IMPORTING pattern  TYPE string
                path     TYPE string
                expected TYPE abap_bool
                end      TYPE abap_bool DEFAULT abap_true.
ENDCLASS.


CLASS ltc_match IMPLEMENTATION.

  METHOD check.
    DATA(matcher) = NEW zcl_axp_path_matcher( pattern = pattern end = end ).
    DATA(actual) = matcher->match( path ).
    cl_abap_unit_assert=>assert_equals( exp = expected
                                        act = actual
                                        msg = |{ pattern } against { path }|
                                        quit = if_abap_unit_constant=>quit-no ).
  ENDMETHOD.

  METHOD static_paths.
    check( pattern = `/orders` path = `/orders` expected = abap_true ).
    check( pattern = `/orders` path = `/orders/` expected = abap_true ).
    check( pattern = `/orders` path = `/ORDERS` expected = abap_true ).
    check( pattern = `/orders` path = `/orders/1` expected = abap_false ).
    check( pattern = `/orders` path = `/order` expected = abap_false ).
  ENDMETHOD.

  METHOD static_options.
    DATA(matcher) = NEW zcl_axp_path_matcher( pattern = `/orders` strict = abap_true case_sensitive = abap_true ).
    DATA(exact) = matcher->match( `/orders` ).
    DATA(slash) = matcher->match( `/orders/` ).
    DATA(upper) = matcher->match( `/Orders` ).
    cl_abap_unit_assert=>assert_true( exact ).
    cl_abap_unit_assert=>assert_false( slash ).
    cl_abap_unit_assert=>assert_false( upper ).
  ENDMETHOD.

  METHOD named_params.
    DATA params TYPE zif_axp_adapter=>ty_fields.
    DATA(matcher) = NEW zcl_axp_path_matcher( pattern = `/orders/:id/items/:item` ).
    " parameters are decoded exactly once; '+' and an encoded slash stay inside the value
    DATA(matched) = matcher->match( EXPORTING path = `/orders/42/items/a%20%2541+b%2Fc` IMPORTING params = params ).
    cl_abap_unit_assert=>assert_true( matched ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zif_axp_adapter=>ty_fields( ( name = `id` value = `42` ) ( name = `item` value = `a %41+b/c` ) )
      act = params ).
  ENDMETHOD.

  METHOD optional_param.
    check( pattern = `/docs/:lang?` path = `/docs` expected = abap_true ).
    check( pattern = `/docs/:lang?` path = `/docs/en` expected = abap_true ).
    check( pattern = `/docs/:lang?` path = `/docs/en/x` expected = abap_false ).
    check( pattern = `/:lang?` path = `/` expected = abap_true ).
  ENDMETHOD.

  METHOD constrained_param.
    check( pattern = `/orders/:id(\d+)` path = `/orders/12` expected = abap_true ).
    check( pattern = `/orders/:id(\d+)` path = `/orders/ab` expected = abap_false ).
  ENDMETHOD.

  METHOD wildcard.
    DATA params TYPE zif_axp_adapter=>ty_fields.
    DATA(matcher) = NEW zcl_axp_path_matcher( pattern = `/files/*` ).
    DATA(matched) = matcher->match( EXPORTING path = `/files/a/b.txt` IMPORTING params = params ).
    cl_abap_unit_assert=>assert_true( matched ).
    cl_abap_unit_assert=>assert_equals( exp = `a/b.txt` act = params[ 1 ]-value ).
  ENDMETHOD.

  METHOD prefix_match.
    check( pattern = `/admin` path = `/admin/users` expected = abap_true end = abap_false ).
    check( pattern = `/admin` path = `/administrator` expected = abap_false end = abap_false ).
    check( pattern = `/:tenant` path = `/t1/users` expected = abap_true end = abap_false ).
  ENDMETHOD.

  METHOD root.
    check( pattern = `/` path = `/` expected = abap_true ).
    check( pattern = `/` path = `/x` expected = abap_false ).
    check( pattern = `/` path = `/x` expected = abap_true end = abap_false ).
  ENDMETHOD.

  METHOD literal_metacharacters.
    check( pattern = `/v1.0/:id` path = `/v1.0/7` expected = abap_true ).
    check( pattern = `/v1.0/:id` path = `/v1x0/7` expected = abap_false ).
    check( pattern = `/:id/a.b` path = `/7/a.b` expected = abap_true ).
    check( pattern = `/:id/a.b` path = `/7/axb` expected = abap_false ).
  ENDMETHOD.

  METHOD rejects_bad_patterns.
    DATA(patterns) = VALUE string_table( ( `/:file.json` ) ( `/files*` ) ( `/:id((a|b))` ) ).
    LOOP AT patterns INTO DATA(pattern).
      TRY.
          DATA(matcher) = NEW zcl_axp_path_matcher( pattern = pattern ).
          matcher->match( `/x` ).
          cl_abap_unit_assert=>fail( msg  = |Accepted { pattern }|
                                     quit = if_abap_unit_constant=>quit-no ).
        CATCH zcx_axp_framework_error ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
