@EndUserText.label : 'SAP Change Request to Azure DevOps Pull Request Mapping'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #RESTRICTED
define table zado_cr_pr_map {
  key trkorr        : trkorr not null;
  sap_project       : trkorr_p;
  ado_org           : abap.char(100);
  ado_project       : abap.char(100);
  ado_repo_id       : abap.char(64);
  ado_repo_name     : abap.char(128);
  ado_branch        : abap.char(128);
  ado_commit_id     : abap.char(64);
  ado_pr_id         : abap.int4;
  ado_pr_url        : abap.char(512);
  pr_status         : abap.char(20);
  import_status     : abap.char(20);
  import_rc         : abap.int4;
  target_sys        : tmssysnam;
  target_client     : mandt;
  source_sys        : tmssysnam;
  cr_owner          : uname;
  cr_description    : as4text;
  last_message      : abap.char(255);
  created_by        : uname;
  created_at        : timestampl;
  updated_at        : timestampl;
  imported_by       : uname;
  imported_at       : timestampl;
}
/*
 * Client-independent by design (matching E070/E071/E070A) so CTS_EXPORT_FEEDBACK
 * running via RDDFDBCK (often in client 000) and the Gateway service (DEV client)
 * share a single authoritative CR <-> PR mapping table.
 *
 * Recommended Secondary Index (SE11 / ADT):
 *   Index ID: PR1 (Non-Unique or Unique)
 *   Fields  : ADO_REPO_ID, ADO_PR_ID
 *   Purpose : Fast lookup in Gateway promotion service when called by ADO Pipeline.
 */
