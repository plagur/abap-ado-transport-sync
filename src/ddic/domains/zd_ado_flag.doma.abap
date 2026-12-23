@EndUserText.label : 'CTS-ADO Boolean Indicator'
define domain zd_ado_flag : abap.char(1)
  fixed values {
    ' ' : 'False';
    'X' : 'True';
  }
