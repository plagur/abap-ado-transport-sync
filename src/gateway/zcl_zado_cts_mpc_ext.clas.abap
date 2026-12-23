"! SAP Gateway OData V2 Model Provider Extension for ZADO_CTS_PROMOTE_SRV
"!
"! Exposes:
"!   - EntityType : TransportPromotion (Key: Trkorr)
"!   - EntitySet  : TransportPromotionSet (GET / POST)
"!   - Function Import (POST): PromoteByPullRequest
"!       Parameters: PullRequestId, RepositoryId, Trkorr, TargetSystem,
"!                   TargetClient, DryRun, ForceImport
CLASS zcl_zado_cts_mpc_ext DEFINITION
  PUBLIC
  INHERITING FROM /iwbep/cl_mgw_abs_model
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      gc_entity_promotion      TYPE /iwbep/med_external_name VALUE 'TransportPromotion',
      gc_entityset_promotion   TYPE /iwbep/med_external_name VALUE 'TransportPromotionSet',
      gc_action_promote_by_pr  TYPE /iwbep/med_external_name VALUE 'PromoteByPullRequest'.

    METHODS define REDEFINITION.

  PRIVATE SECTION.
    METHODS define_promotion_entity
      RAISING
        /iwbep/cx_mgw_med_exception.

    METHODS define_promote_action
      RAISING
        /iwbep/cx_mgw_med_exception.

ENDCLASS.

CLASS zcl_zado_cts_mpc_ext IMPLEMENTATION.

  METHOD define.
    super->define( ).
    model->set_schema_namespace( 'ZADO_CTS_PROMOTE_SRV' ).

    define_promotion_entity( ).
    define_promote_action( ).
  ENDMETHOD.

  METHOD define_promotion_entity.
    DATA(lo_entity) = model->create_entity_type( gc_entity_promotion ).
    lo_entity->bind_structure( 'ZIF_ADO_CTS_TYPES=>TY_PROMOTION_RESULT' ).

    DATA(lo_prop) = lo_entity->create_property(
      iv_property_name  = 'Trkorr'
      iv_abap_fieldname = 'TRKORR' ).
    lo_prop->set_is_key( abap_true ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 20 ).
    lo_prop->set_nullable( abap_false ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'SapProject'
      iv_abap_fieldname = 'SAP_PROJECT' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 20 ).
    lo_prop->set_filterable( abap_true ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'PullRequestId'
      iv_abap_fieldname = 'PULL_REQUEST_ID' ).
    lo_prop->set_type_edm_int32( ).
    lo_prop->set_filterable( abap_true ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'RepositoryId'
      iv_abap_fieldname = 'REPOSITORY_ID' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 64 ).
    lo_prop->set_filterable( abap_true ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'RepositoryName'
      iv_abap_fieldname = 'REPOSITORY_NAME' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 128 ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'PrStatus'
      iv_abap_fieldname = 'PR_STATUS' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 20 ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'TargetSystem'
      iv_abap_fieldname = 'TARGET_SYSTEM' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 10 ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'TargetClient'
      iv_abap_fieldname = 'TARGET_CLIENT' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 3 ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'ImportStatus'
      iv_abap_fieldname = 'IMPORT_STATUS' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 20 ).
    lo_prop->set_filterable( abap_true ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'ReturnCode'
      iv_abap_fieldname = 'RETURN_CODE' ).
    lo_prop->set_type_edm_int32( ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'Message'
      iv_abap_fieldname = 'MESSAGE' ).
    lo_prop->set_type_edm_string( ).
    lo_prop->set_maxlength( 255 ).

    lo_prop = lo_entity->create_property(
      iv_property_name  = 'ImportedAt'
      iv_abap_fieldname = 'IMPORTED_AT' ).
    lo_prop->set_type_edm_datetime( ).
    lo_prop->set_nullable( abap_true ).

    DATA(lo_set) = lo_entity->create_entity_set( gc_entityset_promotion ).
    lo_set->set_creatable( abap_true ).
    lo_set->set_updatable( abap_false ).
    lo_set->set_deletable( abap_false ).
  ENDMETHOD.

  METHOD define_promote_action.
    DATA(lo_action) = model->create_action( gc_action_promote_by_pr ).
    lo_action->set_http_method( 'POST' ).
    lo_action->set_return_entity_type( gc_entity_promotion ).
    lo_action->set_return_multiplicity( /iwbep/if_mgw_med_odata_types=>gcs_cardinality-cardinality_1_1 ).

    DATA(lo_param) = lo_action->create_input_parameter(
      iv_parameter_name = 'PullRequestId'
      iv_abap_fieldname = 'PULL_REQUEST_ID' ).
    lo_param->set_type_edm_int32( ).
    lo_param->set_nullable( abap_false ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'RepositoryId'
      iv_abap_fieldname = 'REPOSITORY_ID' ).
    lo_param->set_type_edm_string( ).
    lo_param->set_maxlength( 64 ).
    lo_param->set_nullable( abap_false ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'Trkorr'
      iv_abap_fieldname = 'TRKORR' ).
    lo_param->set_type_edm_string( ).
    lo_param->set_maxlength( 20 ).
    lo_param->set_nullable( abap_true ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'TargetSystem'
      iv_abap_fieldname = 'TARGET_SYSTEM' ).
    lo_param->set_type_edm_string( ).
    lo_param->set_maxlength( 10 ).
    lo_param->set_nullable( abap_true ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'TargetClient'
      iv_abap_fieldname = 'TARGET_CLIENT' ).
    lo_param->set_type_edm_string( ).
    lo_param->set_maxlength( 3 ).
    lo_param->set_nullable( abap_true ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'DryRun'
      iv_abap_fieldname = 'DRY_RUN' ).
    lo_param->set_type_edm_boolean( ).
    lo_param->set_nullable( abap_true ).

    lo_param = lo_action->create_input_parameter(
      iv_parameter_name = 'ForceImport'
      iv_abap_fieldname = 'FORCE_IMPORT' ).
    lo_param->set_type_edm_boolean( ).
    lo_param->set_nullable( abap_true ).
  ENDMETHOD.

ENDCLASS.
