@EndUserText.label : 'Azure DevOps Pull Request Response'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_pr_resp {
  pull_request_id : zde_ado_pr_id;
  status          : zde_ado_pr_status;
  title           : abap.string(0);
  description     : abap.string(0);
  source_ref_name : abap.string(0);
  target_ref_name : abap.string(0);
  merge_status    : abap.string(0);
  url             : abap.string(0);
  repository      : zts_ado_repo;
}
