@EndUserText.label : 'Azure DevOps Pull Request Status'
define domain zd_ado_pr_status : abap.char(20)
  with lowercase
  fixed values {
    'active' : 'Active';
    'completed' : 'Completed (Merged)';
    'abandoned' : 'Abandoned';
  }
