@EndUserText.label : 'Azure DevOps Git Commit Change'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_change {
  change_type : zde_ado_change_type;
  item        : zts_ado_item;
  new_content : zts_ado_new_content;
}
