INTERFACE zif_axp_next
  PUBLIC .

  "! next( )
  METHODS call.
  "! next( err ): only error middleware runs from here on
  METHODS fail
    IMPORTING error TYPE REF TO cx_root.
  "! next( 'route' ): skip the remaining handlers of the current route
  METHODS skip_route.
ENDINTERFACE.
