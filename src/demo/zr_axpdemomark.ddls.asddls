@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'AXP demo: rows for the rollback check'
define root table entity ZR_AXPDemoMark
{
  key markId : abap.char(10);
}
