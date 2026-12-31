"! Marks middleware that only observes the request or decorates the response, so it may
"! run before the CSRF check (and also sees requests the check rejects). Never put it on a
"! handler that changes data.
INTERFACE zif_axp_passive
  PUBLIC .

ENDINTERFACE.
