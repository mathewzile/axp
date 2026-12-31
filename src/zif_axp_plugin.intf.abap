INTERFACE zif_axp_plugin
  PUBLIC .

  "! Called by app->install( ); registers whatever the plugin brings
  METHODS install
    IMPORTING app TYPE REF TO zif_axp_app.

ENDINTERFACE.
