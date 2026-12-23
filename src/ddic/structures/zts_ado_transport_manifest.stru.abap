@EndUserText.label : 'Transport Manifest Header (manifest.json)'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
define structure zts_ado_transport_manifest {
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
}
