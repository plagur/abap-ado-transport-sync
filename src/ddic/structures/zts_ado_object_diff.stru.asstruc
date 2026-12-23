@EndUserText.label : 'Single Transport Object Diff & Source Snapshot'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_object_diff {
  pgmid          : pgmid;
  object         : trobjtype;
  obj_name       : sobj_name;
  devclass       : devclass;
  file_path      : abap.string(0);
  change_type    : zde_ado_change_type;
  old_version    : versno;
  new_version    : versno;
  added_count    : abap.int4;
  removed_count  : abap.int4;
  unified_diff   : abap.string(0);
  diff_lines     : ztt_ado_diff_line;
  current_source : abap.string(0);
}
