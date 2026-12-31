@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'AXP demo: uploaded files'
define root table entity ZR_AXPDemoFile
{
  key name    : abap.char(100);
  contentType : abap.char(100);
  content     : abap.rawstring(0) null;
}
