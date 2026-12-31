"! Calls a public method with IMPORTING req, res and optionally next. The signature
"! is checked when the route is registered, so a typo fails on the first request.
CLASS zcl_axp_method_handler DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    METHODS constructor
      IMPORTING obj  TYPE REF TO object
                meth TYPE csequence.

  PRIVATE SECTION.
    DATA obj TYPE REF TO object.
    DATA meth TYPE string.
    DATA wants_next TYPE abap_bool.
ENDCLASS.



CLASS zcl_axp_method_handler IMPLEMENTATION.

  METHOD constructor.
    me->obj = obj.
    me->meth = to_upper( meth ).

    DATA(class) = CAST cl_abap_classdescr( cl_abap_typedescr=>describe_by_object_ref( obj ) ).
    READ TABLE class->methods INTO DATA(method) WITH KEY name = me->meth.
    IF sy-subrc <> 0 OR method-visibility <> cl_abap_objectdescr=>public.
      RAISE EXCEPTION NEW zcx_axp_framework_error( message = |No public method { me->meth }| ).
    ENDIF.

    DATA found TYPE i.
    LOOP AT method-parameters INTO DATA(parameter).
      IF parameter-parm_kind = cl_abap_objectdescr=>importing
         AND ( parameter-name = `REQ` OR parameter-name = `RES` ).
        found = found + 1.
      ELSEIF parameter-parm_kind = cl_abap_objectdescr=>importing AND parameter-name = `NEXT`.
        wants_next = abap_true.
      ELSE.
        found = -10.
      ENDIF.
    ENDLOOP.
    IF found <> 2.
      RAISE EXCEPTION NEW zcx_axp_framework_error(
        message = |Method { me->meth } must have IMPORTING req, res and optionally next| ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    DATA(parameters) = VALUE abap_parmbind_tab(
      ( name = `REQ` kind = cl_abap_objectdescr=>exporting value = REF #( req ) )
      ( name = `RES` kind = cl_abap_objectdescr=>exporting value = REF #( res ) ) ).
    IF wants_next = abap_true.
      INSERT VALUE #( name = `NEXT` kind = cl_abap_objectdescr=>exporting value = REF #( next ) )
        INTO TABLE parameters.
    ENDIF.

    CALL METHOD obj->(meth) PARAMETER-TABLE parameters.
  ENDMETHOD.

ENDCLASS.
