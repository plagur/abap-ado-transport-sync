@EndUserText.label : 'Azure DevOps Git Repository Response'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_repo {
  id             : abap.string(0);
  name           : abap.string(0);
  url            : abap.string(0);
  remote_url     : abap.string(0);
  web_url        : abap.string(0);
  default_branch : abap.string(0);
  size           : abap.int4;
  project        : zts_ado_project_ref;
}
