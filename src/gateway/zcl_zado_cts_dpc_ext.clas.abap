"! SAP Gateway OData V2 Data Provider Extension for ZADO_CTS_PROMOTE_SRV
"!
"! Endpoints for Azure DevOps CI/CD Pipelines:
"!   1. POST /sap/opu/odata/sap/ZADO_CTS_PROMOTE_SRV/PromoteByPullRequest?PullRequestId=42&RepositoryId='...'
"!   2. POST /sap/opu/odata/sap/ZADO_CTS_PROMOTE_SRV/TransportPromotionSet  (JSON body)
"!   3. GET  /sap/opu/odata/sap/ZADO_CTS_PROMOTE_SRV/TransportPromotionSet('DEVK900123')
"!   4. GET  /sap/opu/odata/sap/ZADO_CTS_PROMOTE_SRV/TransportPromotionSet?$filter=SapProject eq '...'
CLASS zcl_zado_cts_dpc_ext DEFINITION
  PUBLIC
  INHERITING FROM /iwbep/cl_mgw_push_abs_data
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    METHODS /iwbep/if_mgw_appl_srv_runtime~execute_action REDEFINITION.
    METHODS /iwbep/if_mgw_appl_srv_runtime~create_entity  REDEFINITION.
    METHODS /iwbep/if_mgw_appl_srv_runtime~get_entity     REDEFINITION.
    METHODS /iwbep/if_mgw_appl_srv_runtime~get_entityset  REDEFINITION.

  PRIVATE SECTION.
    METHODS check_promotion_authority
      RAISING
        zcx_ado_cts_error.

    METHODS get_promoter
      RETURNING
        VALUE(ro_promoter) TYPE REF TO zcl_ado_cts_promoter.

    METHODS parse_bool_param
      IMPORTING
        iv_value       TYPE string
      RETURNING
        VALUE(rv_bool) TYPE abap_bool.

    METHODS raise_gateway_error
      IMPORTING
        ix_error TYPE REF TO zcx_ado_cts_error
      RAISING
        /iwbep/cx_mgw_busi_exception.

ENDCLASS.

CLASS zcl_zado_cts_dpc_ext IMPLEMENTATION.

  METHOD /iwbep/if_mgw_appl_srv_runtime~execute_action.
    CASE iv_action_name.
      WHEN zcl_zado_cts_mpc_ext=>gc_action_promote_by_pr.
        TRY.
            check_promotion_authority( ).

            DATA(ls_req) = VALUE zif_ado_cts_types=>ty_promotion_request(
              pull_request_id = CONV i( VALUE #( it_parameter[ name = 'PullRequestId' ]-value OPTIONAL ) )
              repository_id   = CONV char64( VALUE #( it_parameter[ name = 'RepositoryId' ]-value OPTIONAL ) )
              trkorr          = CONV trkorr( to_upper( VALUE #( it_parameter[ name = 'Trkorr' ]-value OPTIONAL ) ) )
              target_system   = CONV tmssysnam( to_upper( VALUE #( it_parameter[ name = 'TargetSystem' ]-value OPTIONAL ) ) )
              target_client   = CONV mandt( VALUE #( it_parameter[ name = 'TargetClient' ]-value OPTIONAL ) )
              dry_run         = parse_bool_param( VALUE #( it_parameter[ name = 'DryRun' ]-value OPTIONAL ) )
              force_import    = parse_bool_param( VALUE #( it_parameter[ name = 'ForceImport' ]-value OPTIONAL ) ) ).

            DATA(ls_result) = get_promoter( )->promote_by_pull_request( ls_req ).

            copy_data_to_ref(
              EXPORTING is_data = ls_result
              CHANGING  cr_data = er_data ).

          CATCH zcx_ado_cts_error INTO DATA(lx_err).
            raise_gateway_error( lx_err ).
        ENDTRY.

      WHEN OTHERS.
        RAISE EXCEPTION TYPE /iwbep/cx_mgw_not_impl_exc.
    ENDCASE.
  ENDMETHOD.

  METHOD /iwbep/if_mgw_appl_srv_runtime~create_entity.
    IF iv_entity_name <> zcl_zado_cts_mpc_ext=>gc_entity_promotion.
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_not_impl_exc.
    ENDIF.

    TRY.
        check_promotion_authority( ).

        DATA ls_payload TYPE zif_ado_cts_types=>ty_promotion_result.
        io_data_provider->read_entry_data( IMPORTING es_data = ls_payload ).

        DATA(ls_req) = VALUE zif_ado_cts_types=>ty_promotion_request(
          pull_request_id = ls_payload-pull_request_id
          repository_id   = ls_payload-repository_id
          trkorr          = CONV trkorr( to_upper( ls_payload-trkorr ) )
          target_system   = CONV tmssysnam( to_upper( ls_payload-target_system ) )
          target_client   = ls_payload-target_client ).

        DATA(ls_result) = get_promoter( )->promote_by_pull_request( ls_req ).

        copy_data_to_ref(
          EXPORTING is_data = ls_result
          CHANGING  cr_data = er_entity ).

      CATCH zcx_ado_cts_error INTO DATA(lx_err).
        raise_gateway_error( lx_err ).
    ENDTRY.
  ENDMETHOD.

  METHOD /iwbep/if_mgw_appl_srv_runtime~get_entity.
    IF iv_entity_name <> zcl_zado_cts_mpc_ext=>gc_entity_promotion.
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_not_impl_exc.
    ENDIF.

    TRY.
        DATA(lv_trkorr) = CONV trkorr( to_upper( VALUE #( it_key_tab[ name = 'Trkorr' ]-value OPTIONAL ) ) ).
        DATA(ls_result) = get_promoter( )->get_promotion_status( iv_trkorr = lv_trkorr ).

        copy_data_to_ref(
          EXPORTING is_data = ls_result
          CHANGING  cr_data = er_entity ).

      CATCH zcx_ado_cts_error INTO DATA(lx_err).
        raise_gateway_error( lx_err ).
    ENDTRY.
  ENDMETHOD.

  METHOD /iwbep/if_mgw_appl_srv_runtime~get_entityset.
    IF iv_entity_name <> zcl_zado_cts_mpc_ext=>gc_entity_promotion.
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_not_impl_exc.
    ENDIF.

    DATA lv_sap_project   TYPE trkorr_p.
    DATA lv_import_status TYPE char20.

    LOOP AT it_filter_select_options INTO DATA(ls_filter).
      DATA(lv_low) = VALUE #( ls_filter-select_options[ 1 ]-low OPTIONAL ).
      CASE to_upper( ls_filter-property ).
        WHEN 'SAPPROJECT' OR 'SAP_PROJECT'.
          lv_sap_project = CONV trkorr_p( to_upper( lv_low ) ).
        WHEN 'IMPORTSTATUS' OR 'IMPORT_STATUS'.
          lv_import_status = CONV char20( to_upper( lv_low ) ).
      ENDCASE.
    ENDLOOP.

    DATA(lt_results) = get_promoter( )->list_promotions(
      iv_sap_project   = lv_sap_project
      iv_import_status = lv_import_status ).

    copy_data_to_ref(
      EXPORTING is_data = lt_results
      CHANGING  cr_data = er_entityset ).
  ENDMETHOD.

  METHOD check_promotion_authority.
    " Standard SAP STMS import authorization check (S_CTS_ADMI: IMPA/IMPS)
    AUTHORITY-CHECK OBJECT 'S_CTS_ADMI'
      ID 'CTS_ADMFCT' FIELD 'IMPS'.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |User { sy-uname } lacks S_CTS_ADMI (IMPS) authorization to import transports into TEST.|
        iv_http_status = 403
        iv_error_code  = 'UNAUTHORIZED_IMPORT' ).
    ENDIF.

    " Standard SAP Transport Organizer display/release authorization check
    AUTHORITY-CHECK OBJECT 'S_TRANSPRT'
      ID 'TTYPE' DUMMY
      ID 'ACTVT' FIELD '03'.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |User { sy-uname } lacks S_TRANSPRT display authorization.|
        iv_http_status = 403
        iv_error_code  = 'UNAUTHORIZED_TRANSPORT' ).
    ENDIF.
  ENDMETHOD.

  METHOD get_promoter.
    ro_promoter = NEW zcl_ado_cts_promoter( ).
  ENDMETHOD.

  METHOD parse_bool_param.
    DATA(lv_norm) = to_lower( condense( iv_value ) ).
    rv_bool = xsdbool( lv_norm = 'true' OR lv_norm = 'x' OR lv_norm = '1' ).
  ENDMETHOD.

  METHOD raise_gateway_error.
    DATA(lo_msg_container) = mo_context->get_message_container( ).
    lo_msg_container->add_message_text_only(
      iv_msg_type = /iwbep/if_message_container=>gcs_message_type-error
      iv_msg_text = CONV bapi_msg( ix_error->get_text( ) ) ).

    DATA(lv_http_code) = SWITCH /iwbep/mgw_http_status_code( ix_error->mv_http_status
      WHEN 400 THEN /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-bad_request
      WHEN 403 THEN /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-forbidden
      WHEN 404 THEN /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-not_found
      WHEN 409 THEN /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-conflict
      WHEN 412 THEN /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-precondition_failed
      ELSE /iwbep/cx_mgw_busi_exception=>gcs_http_status_codes-internal_server_error ).

    RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
      EXPORTING
        message_container = lo_msg_container
        http_status_code  = lv_http_code.
  ENDMETHOD.

ENDCLASS.
