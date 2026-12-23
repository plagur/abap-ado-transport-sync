@EndUserText.label : 'Complete Transport Diff Bundle (diff.json)'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_transport_diff {
  trkorr        : trkorr;
  trfunction    : trfunction;
  description   : as4text;
  owner         : uname;
  source_system : tmssysnam;
  sap_project   : trkorr_p;
  exported_at   : abap.string(0);
  object_count  : abap.int4;
  total_added   : abap.int4;
  total_removed : abap.int4;
  objects       : ztt_ado_object_diff;
}
