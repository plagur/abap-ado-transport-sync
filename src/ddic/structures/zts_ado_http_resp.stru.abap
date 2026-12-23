@EndUserText.label : 'HTTP Client Response Envelope'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_http_resp {
  status_code : abap.int4;
  reason      : abap.string(0);
  body        : abap.string(0);
}
