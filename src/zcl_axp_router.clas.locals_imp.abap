"! Router behind app->subtree( ): everything below the mount path goes to one handler
CLASS lcl_one_handler DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.

    METHODS constructor
      IMPORTING handler TYPE REF TO zif_axp_handler.

  PRIVATE SECTION.
    DATA handler TYPE REF TO zif_axp_handler.
ENDCLASS.


CLASS lcl_one_handler IMPLEMENTATION.
  METHOD constructor.
    me->handler = handler.
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->use( handler ).
  ENDMETHOD.
ENDCLASS.
