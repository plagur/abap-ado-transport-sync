@EndUserText.label : 'SAP STMS Import Promotion Status'
define domain zd_ado_import_status : abap.char(20)
  fixed values {
    'PENDING' : 'Pending PR Merge';
    'VERIFIED' : 'Verified (Dry Run)';
    'IMPORTED' : 'Imported to TEST';
    'FAILED' : 'Import Failed';
    'SKIPPED' : 'Skipped';
  }
