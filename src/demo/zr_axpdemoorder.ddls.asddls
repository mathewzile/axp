@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'AXP demo: orders'
define root table entity ZR_AXPDemoOrder
{
  key orderId : abap.char(10);
  customer    : abap.char(40);
  quantity    : abap.int4;
  note        : abap.char(100);
}
