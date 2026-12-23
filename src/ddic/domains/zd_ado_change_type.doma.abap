@EndUserText.label : 'Azure DevOps Git Change Type'
define domain zd_ado_change_type : abap.char(16)
  with lowercase
  fixed values {
    'add' : 'Add File';
    'edit' : 'Edit File';
    'delete' : 'Delete File';
  }
