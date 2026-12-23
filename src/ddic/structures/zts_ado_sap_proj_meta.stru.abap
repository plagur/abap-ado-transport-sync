@EndUserText.label : 'SAP Project Bootstrap Metadata (.sapproject.json)'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_sap_proj_meta {
  sap_project    : trkorr_p;
  source_system  : tmssysnam;
  initialized_by : uname;
  initialized_at : abap.string(0);
}
