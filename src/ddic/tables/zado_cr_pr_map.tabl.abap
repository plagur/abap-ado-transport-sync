@EndUserText.label : 'SAP Change Request to Azure DevOps Pull Request Mapping'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #RESTRICTED
define table zado_cr_pr_map {
  key trkorr     : trkorr not null;
  sap_project    : trkorr_p;
  ado_org        : zde_ado_org;
  ado_project    : zde_ado_project;
  ado_repo_id    : zde_ado_repo_id;
  ado_repo_name  : zde_ado_repo_name;
  ado_branch     : zde_ado_branch;
  ado_commit_id  : zde_ado_commit_id;
  ado_pr_id      : zde_ado_pr_id;
  ado_pr_url     : zde_ado_pr_url;
  pr_status      : zde_ado_pr_status;
  import_status  : zde_ado_import_status;
  import_rc      : zde_ado_import_rc;
  target_sys     : tmssysnam;
  target_client  : mandt;
  source_sys     : tmssysnam;
  cr_owner       : uname;
  cr_description : as4text;
  last_message   : zde_ado_message;
  created_by     : uname;
  created_at     : timestampl;
  updated_at     : timestampl;
  imported_by    : uname;
  imported_at    : timestampl;
}
/*
 * Client-independent by design (matching E070/E071/E070A) so CTS_EXPORT_FEEDBACK
 * running via RDDFDBCK (client 000) and the Gateway service (DEV client) share a
 * single authoritative CR <-> PR mapping table.
 *
 * Recommended Secondary Index (SE11 / ADT):
 *   Index ID: PR1
 *   Fields  : ADO_REPO_ID, ADO_PR_ID
 */
