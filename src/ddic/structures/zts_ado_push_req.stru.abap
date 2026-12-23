@EndUserText.label : 'Azure DevOps Git Push Request'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_push_req {
  ref_updates : ztt_ado_ref_update;
  commits     : ztt_ado_commit;
}
