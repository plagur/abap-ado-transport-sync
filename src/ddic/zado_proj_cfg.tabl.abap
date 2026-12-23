@EndUserText.label : 'SAP Project to Azure DevOps Git Repository Configuration'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #C
@AbapCatalog.dataMaintenance : #ALLOWED
define table zado_proj_cfg {
  key sap_project    : trkorr_p not null;
  active             : abap_boolean;
  rfc_destination    : rfcdest;
  ado_project        : abap.char(100);
  ado_repo_name      : abap.char(128);
  default_branch     : abap.char(64);
  auto_create_repo   : abap_boolean;
  auto_create_pr     : abap_boolean;
  target_sys         : tmssysnam;
  target_client      : mandt;
  target_domain      : tmsdomnam;
  fail_on_error      : abap_boolean;
  changed_by         : uname;
  changed_at         : timestampl;
}
/*
 * Notes:
 * - Client-independent by design (matching E070/E070A) so CTS_EXPORT_FEEDBACK
 *   running via RDDFDBCK (client 000) and Gateway (DEV client) read identical config.
 * - Add a fallback row with SAP_PROJECT = '*' to supply default RFC destination,
 *   ADO project, and target TEST system/client for newly created SAP projects.
 * - When ADO_REPO_NAME is initial, the repo name is automatically derived from
 *   the sanitized SAP_PROJECT identifier (e.g. 'sap-<project_id>').
 */
