@EndUserText.label : 'Gateway TransportPromotion Entity Structure'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_promotion_res {
  trkorr          : trkorr;
  sap_project     : trkorr_p;
  pull_request_id : zde_ado_pr_id;
  repository_id   : zde_ado_repo_id;
  repository_name : zde_ado_repo_name;
  pr_status       : zde_ado_pr_status;
  target_system   : tmssysnam;
  target_client   : mandt;
  import_status   : zde_ado_import_status;
  return_code     : zde_ado_import_rc;
  message         : zde_ado_message;
  imported_at     : timestampl;
}
