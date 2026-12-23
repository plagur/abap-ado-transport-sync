@EndUserText.label : 'SAP Project to Azure DevOps Git Repository Configuration'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #C
@AbapCatalog.dataMaintenance : #ALLOWED
define table zado_proj_cfg {
  key sap_project  : trkorr_p not null;
  active           : zde_ado_flag;
  rfc_destination  : rfcdest;
  ado_project      : zde_ado_project;
  ado_repo_name    : zde_ado_repo_name;
  default_branch   : zde_ado_branch;
  auto_create_repo : zde_ado_flag;
  auto_create_pr   : zde_ado_flag;
  target_sys       : tmssysnam;
  target_client    : mandt;
  target_domain    : tmsdomnam;
  fail_on_error    : zde_ado_flag;
  changed_by       : uname;
  changed_at       : timestampl;
}
/*
 * Client-independent by design (matching E070/E070A) so CTS_EXPORT_FEEDBACK
 * running via RDDFDBCK (client 000) and Gateway (DEV client) read identical config.
 * Add a fallback row with SAP_PROJECT = '*' for newly created SAP projects.
 */
