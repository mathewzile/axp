INTERFACE zif_axp_log_sink
  PUBLIC .

  TYPES:
    BEGIN OF ty_entry,
      request_id TYPE string,
      method     TYPE string,
      path       TYPE string,
      status     TYPE i,
      duration_ms TYPE i,
      error      TYPE string,
    END OF ty_entry.

  "! The lowest response status that is logged
  CONSTANTS:
    BEGIN OF level,
      all     TYPE i VALUE 0,
      warning TYPE i VALUE 400,
      error   TYPE i VALUE 500,
    END OF level.

  METHODS write
    IMPORTING entry TYPE ty_entry.
ENDINTERFACE.
