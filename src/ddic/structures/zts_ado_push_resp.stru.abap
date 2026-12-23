@EndUserText.label : 'Azure DevOps Git Push Response'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_push_resp {
  push_id : abap.int4;
  commits : ztt_ado_commit_ref;
}
