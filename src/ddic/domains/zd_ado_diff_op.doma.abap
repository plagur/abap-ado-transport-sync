@EndUserText.label : 'Diff Line Operation'
define domain zd_ado_diff_op : abap.char(1)
  with lowercase
  fixed values {
    '+' : 'Added Line';
    '-' : 'Removed Line';
    ' ' : 'Context Line';
  }
