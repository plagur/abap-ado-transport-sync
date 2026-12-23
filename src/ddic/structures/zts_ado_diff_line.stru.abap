@EndUserText.label : 'Structured Line Diff Entry'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_diff_line {
  op          : zde_ado_diff_op;
  old_line_no : abap.int4;
  new_line_no : abap.int4;
  content     : abap.string(0);
}
