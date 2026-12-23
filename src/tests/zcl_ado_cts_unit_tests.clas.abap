"! ABAP Unit Test Suite for SAP CTS <-> Azure DevOps Integration
"! Uses SE11 DDIC structures (ZTS_*), data elements (ZDE_*), and lo_/lt_/ls_/lv_ naming.
CLASS zcl_ado_cts_unit_tests DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS test_line_diff_and_json        FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_git_push_reconciles_paths FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_badi_auto_creates_repo_pr FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_promote_after_pr_merged   FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_promote_rejects_open_pr   FOR TESTING.
    METHODS test_promote_idempotent_retry  FOR TESTING RAISING zcx_ado_cts_error.

ENDCLASS.

"-----------------------------------------------------------------------
" Local Test Double for Azure DevOps Git REST Client
"-----------------------------------------------------------------------
CLASS lcl_git_client_double DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_ado_git_client.

    DATA mv_repo_created   TYPE zde_ado_flag.
    DATA mv_pr_status      TYPE zde_ado_pr_status VALUE zif_ado_cts_constants=>gc_pr_status-completed.
    DATA mv_pr_target_ref  TYPE string            VALUE 'refs/heads/main'.
    DATA ms_last_push      TYPE zts_ado_push_req.
    DATA ms_last_pr_req    TYPE zts_ado_pr_req.
    DATA mt_existing_paths TYPE string_table.
ENDCLASS.

CLASS lcl_git_client_double IMPLEMENTATION.
  METHOD zif_ado_git_client~ensure_repository.
    mv_repo_created = iv_auto_create.
    rs_repo = VALUE zts_ado_repo(
      id             = 'repo-guid-001'
      name           = iv_repo_name
      web_url        = |https://dev.azure.com/org/{ iv_ado_project }/_git/{ iv_repo_name }|
      default_branch = |refs/heads/{ iv_default_branch }|
      size           = 128 ).
  ENDMETHOD.

  METHOD zif_ado_git_client~get_repository.
    CLEAR rs_repo.
  ENDMETHOD.

  METHOD zif_ado_git_client~create_repository.
    rs_repo = VALUE zts_ado_repo( id = 'repo-guid-001' name = iv_repo_name ).
  ENDMETHOD.

  METHOD zif_ado_git_client~initialize_repository.
    rv_commit_id = '1111111111111111111111111111111111111111'.
  ENDMETHOD.

  METHOD zif_ado_git_client~get_branch_object_id.
    rv_object_id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'.
  ENDMETHOD.

  METHOD zif_ado_git_client~list_repo_paths.
    rt_paths = mt_existing_paths.
  ENDMETHOD.

  METHOD zif_ado_git_client~push_changes.
    ms_last_push = is_push_req.
    rs_push_resp = VALUE zts_ado_push_resp(
      push_id = 101
      commits = VALUE ztt_ado_commit_ref( ( commit_id = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb' ) ) ).
  ENDMETHOD.

  METHOD zif_ado_git_client~create_pull_request.
    ms_last_pr_req = is_pr_req.
    rs_pr_resp = VALUE zts_ado_pr_resp(
      pull_request_id = 42
      status          = zif_ado_cts_constants=>gc_pr_status-active
      title           = is_pr_req-title
      source_ref_name = is_pr_req-source_ref_name
      target_ref_name = is_pr_req-target_ref_name ).
  ENDMETHOD.

  METHOD zif_ado_git_client~get_pull_request.
    rs_pr_resp = VALUE zts_ado_pr_resp(
      pull_request_id = iv_pr_id
      status          = mv_pr_status
      target_ref_name = mv_pr_target_ref ).
  ENDMETHOD.
ENDCLASS.

"-----------------------------------------------------------------------
" Local Test Subclass for ZCL_ADO_CTS_PROMOTER (isolates DB & STMS)
"-----------------------------------------------------------------------
CLASS lcl_promoter_double DEFINITION
  INHERITING FROM zcl_ado_cts_promoter
  FINAL.

  PUBLIC SECTION.
    DATA ms_stored_map TYPE zado_cr_pr_map.
    DATA ms_stored_cfg TYPE zado_proj_cfg.
    DATA mv_tms_called TYPE zde_ado_flag.
    DATA mv_tms_rc     TYPE zde_ado_import_rc VALUE 0.

  PROTECTED SECTION.
    METHODS load_mapping        REDEFINITION.
    METHODS load_project_config REDEFINITION.
    METHODS save_mapping        REDEFINITION.
    METHODS execute_tms_import  REDEFINITION.
ENDCLASS.

CLASS lcl_promoter_double IMPLEMENTATION.
  METHOD load_mapping.
    rs_map = ms_stored_map.
  ENDMETHOD.

  METHOD load_project_config.
    rs_config = ms_stored_cfg.
  ENDMETHOD.

  METHOD save_mapping.
    ms_stored_map = is_map.
  ENDMETHOD.

  METHOD execute_tms_import.
    mv_tms_called  = abap_true.
    ev_return_code = mv_tms_rc.
    ev_message     = |Mock STMS import of { iv_trkorr } into { iv_target_sys } RC={ mv_tms_rc }.|.
  ENDMETHOD.
ENDCLASS.

"-----------------------------------------------------------------------
" Unit Test Implementations
"-----------------------------------------------------------------------
CLASS zcl_ado_cts_unit_tests IMPLEMENTATION.

  METHOD test_line_diff_and_json.
    DATA(lo_utils) = NEW zcl_ado_cts_diff_utils( ).

    DATA(lt_old) = VALUE string_table(
      ( |METHOD calc.| )
      ( |  rv_val = iv_a + 1.| )
      ( |ENDMETHOD.| ) ).

    DATA(lt_new) = VALUE string_table(
      ( |METHOD calc.| )
      ( |  rv_val = iv_a + iv_b.| )
      ( |  rv_val *= 2.| )
      ( |ENDMETHOD.| ) ).

    lo_utils->compute_line_diff(
      EXPORTING
        it_old_lines    = lt_old
        it_new_lines    = lt_new
        iv_file_label   = '/src/zpkg/zcl_calc.clas.abap'
      IMPORTING
        et_diff_lines   = DATA(lt_diff_lines)
        ev_unified_diff = DATA(lv_patch)
        ev_added        = DATA(lv_added)
        ev_removed      = DATA(lv_removed) ).

    cl_abap_unit_assert=>assert_equals( exp = 2 act = lv_added ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lv_removed ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*+  rv_val *= 2.*' act = lv_patch ).

    DATA(ls_transport_diff) = VALUE zts_ado_transport_diff(
      trkorr        = 'DEVK900123'
      sap_project   = 'ZFIN_CORE'
      object_count  = 1
      total_added   = lv_added
      total_removed = lv_removed
      objects       = VALUE ztt_ado_object_diff( (
        pgmid         = 'R3TR'
        object        = 'CLAS'
        obj_name      = 'ZCL_CALC'
        file_path     = '/src/zpkg/zcl_calc.clas.abap'
        change_type   = zif_ado_cts_constants=>gc_change_type-edit
        added_count   = lv_added
        removed_count = lv_removed
        unified_diff  = lv_patch
        diff_lines    = lt_diff_lines ) ) ).

    DATA(lv_json) = zcl_ado_cts_diff_utils=>serialize_to_json( i_data = ls_transport_diff ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*"sapProject":"ZFIN_CORE"*' act = lv_json ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*"totalAdded":2*' act = lv_json ).
  ENDMETHOD.

  METHOD test_git_push_reconciles_paths.
    DATA(lo_utils) = NEW zcl_ado_cts_diff_utils( ).

    DATA(ls_diff) = VALUE zts_ado_transport_diff(
      trkorr      = 'DEVK900200'
      description = 'Test push reconciliation'
      sap_project = 'ZFIN_CORE'
      objects     = VALUE ztt_ado_object_diff(
        ( file_path      = '/src/zfin/zcl_existing.clas.abap'
          change_type    = zif_ado_cts_constants=>gc_change_type-add
          current_source = 'CLASS zcl_existing DEFINITION.' )
        ( file_path      = '/src/zfin/zcl_brand_new.clas.abap'
          change_type    = zif_ado_cts_constants=>gc_change_type-edit
          current_source = 'CLASS zcl_brand_new DEFINITION.' ) ) ).

    DATA(ls_push) = lo_utils->build_git_push_payload(
      is_diff           = ls_diff
      iv_base_object_id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
      iv_branch_name    = 'cr/devk900200'
      it_existing_paths = VALUE string_table( ( '/src/zfin/zcl_existing.clas.abap' ) ) ).

    DATA(lt_changes) = ls_push-commits[ 1 ]-changes.
    cl_abap_unit_assert=>assert_equals(
      exp = zif_ado_cts_constants=>gc_change_type-edit
      act = lt_changes[ 1 ]-change_type ).
    cl_abap_unit_assert=>assert_equals(
      exp = zif_ado_cts_constants=>gc_change_type-add
      act = lt_changes[ 2 ]-change_type ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = lines( lt_changes ) ).
  ENDMETHOD.

  METHOD test_badi_auto_creates_repo_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    DATA(lo_badi)       = NEW zcl_im_ado_cts_release( io_git_client = lo_git_double ).

    DATA(ls_diff) = VALUE zts_ado_transport_diff(
      trkorr        = 'DEVK900123'
      description   = 'Add payment validation'
      owner         = 'DEVELOPER1'
      source_system = 'DEV'
      sap_project   = 'ZFIN_CORE'
      object_count  = 1
      objects       = VALUE ztt_ado_object_diff( (
        pgmid          = 'R3TR'
        object         = 'CLAS'
        obj_name       = 'ZCL_PAY_VALIDATOR'
        devclass       = 'ZFIN'
        file_path      = '/src/zfin/zcl_pay_validator.clas.abap'
        change_type    = zif_ado_cts_constants=>gc_change_type-add
        current_source = 'CLASS zcl_pay_validator DEFINITION PUBLIC. ENDCLASS.' ) ) ).

    DATA(ls_cfg) = VALUE zado_proj_cfg(
      sap_project      = 'ZFIN_CORE'
      active           = abap_true
      rfc_destination  = 'ZADO_REST_API'
      ado_project      = 'SAP-ERP'
      ado_repo_name    = 'sap-zfin-core'
      default_branch   = 'main'
      auto_create_repo = abap_true
      auto_create_pr   = abap_true
      target_sys       = 'QAS'
      target_client    = '200' ).

    DATA(ls_map) = lo_badi->sync_diff_with_config(
      is_diff    = ls_diff
      is_config  = ls_cfg
      iv_persist = abap_false ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_git_double->mv_repo_created ).
    cl_abap_unit_assert=>assert_equals( exp = 'DEVK900123' act = ls_map-trkorr ).
    cl_abap_unit_assert=>assert_equals( exp = 42 act = ls_map-ado_pr_id ).
    cl_abap_unit_assert=>assert_equals( exp = 'cr/devk900123' act = ls_map-ado_branch ).
    cl_abap_unit_assert=>assert_equals( exp = zif_ado_cts_constants=>gc_import_status-pending act = ls_map-import_status ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*SAP-CR: DEVK900123*' act = lo_git_double->ms_last_pr_req-description ).
  ENDMETHOD.

  METHOD test_promote_after_pr_merged.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-completed.

    DATA(lo_promoter) = NEW lcl_promoter_double( io_git_client = lo_git_double ).
    lo_promoter->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr        = 'DEVK900123'
      sap_project   = 'ZFIN_CORE'
      ado_project   = 'SAP-ERP'
      ado_repo_id   = 'repo-guid-001'
      ado_repo_name = 'sap-zfin-core'
      ado_pr_id     = 42
      pr_status     = zif_ado_cts_constants=>gc_pr_status-active
      import_status = zif_ado_cts_constants=>gc_import_status-pending
      target_sys    = 'QAS'
      target_client = '200' ).
    lo_promoter->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project     = 'ZFIN_CORE'
      rfc_destination = 'ZADO_REST_API'
      default_branch  = 'main'
      target_sys      = 'QAS'
      target_client   = '200' ).

    DATA(ls_res) = lo_promoter->promote_by_pull_request( VALUE zts_ado_promotion_req(
      pull_request_id = 42
      repository_id   = 'repo-guid-001' ) ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_promoter->mv_tms_called ).
    cl_abap_unit_assert=>assert_equals( exp = zif_ado_cts_constants=>gc_import_status-imported act = ls_res-import_status ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = ls_res-return_code ).
    cl_abap_unit_assert=>assert_equals( exp = 'QAS' act = ls_res-target_system ).
  ENDMETHOD.

  METHOD test_promote_rejects_open_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.

    DATA(lo_promoter) = NEW lcl_promoter_double( io_git_client = lo_git_double ).
    lo_promoter->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr        = 'DEVK900123'
      sap_project   = 'ZFIN_CORE'
      ado_project   = 'SAP-ERP'
      ado_repo_id   = 'repo-guid-001'
      ado_repo_name = 'sap-zfin-core'
      ado_pr_id     = 42
      import_status = zif_ado_cts_constants=>gc_import_status-pending
      target_sys    = 'QAS'
      target_client = '200' ).
    lo_promoter->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project     = 'ZFIN_CORE'
      rfc_destination = 'ZADO_REST_API'
      default_branch  = 'main'
      target_sys      = 'QAS'
      target_client   = '200' ).

    TRY.
        lo_promoter->promote_by_pull_request( VALUE zts_ado_promotion_req(
          pull_request_id = 42
          repository_id   = 'repo-guid-001' ) ).
        cl_abap_unit_assert=>fail( 'Expected 412 PR_NOT_COMPLETED exception for open PR.' ).
      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        cl_abap_unit_assert=>assert_equals( exp = 412 act = lo_err->mv_http_status ).
        cl_abap_unit_assert=>assert_equals( exp = 'PR_NOT_COMPLETED' act = lo_err->mv_error_code ).
        cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_promoter->mv_tms_called ).
    ENDTRY.
  ENDMETHOD.

  METHOD test_promote_idempotent_retry.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    DATA(lo_promoter)   = NEW lcl_promoter_double( io_git_client = lo_git_double ).

    lo_promoter->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr        = 'DEVK900123'
      ado_repo_id   = 'repo-guid-001'
      ado_pr_id     = 42
      import_status = zif_ado_cts_constants=>gc_import_status-imported
      import_rc     = 0
      target_sys    = 'QAS'
      target_client = '200' ).

    DATA(ls_res) = lo_promoter->promote_by_pull_request( VALUE zts_ado_promotion_req(
      pull_request_id = 42
      repository_id   = 'repo-guid-001' ) ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_promoter->mv_tms_called ).
    cl_abap_unit_assert=>assert_equals( exp = zif_ado_cts_constants=>gc_import_status-imported act = ls_res-import_status ).
  ENDMETHOD.

ENDCLASS.
