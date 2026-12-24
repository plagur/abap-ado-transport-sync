"! ABAP Unit Test Suite for SAP CTS <-> Azure DevOps Integration
"! Local test doubles live in ZCL_ADO_CTS_UNIT_TESTS.CLAS.LOCALS_DEF/IMP.ABAP
"! for full VS Code ADT (abapfs) and abapGit compatibility.
CLASS zcl_ado_cts_unit_tests DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS test_code_object_filter        FOR TESTING.
    METHODS test_badi_triggers_only_tasks  FOR TESTING.
    METHODS test_line_diff_and_json        FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_git_push_reconciles_paths FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_badi_auto_creates_repo_pr FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_second_task_reuses_cr_pr  FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_guard_blocks_missing_pr   FOR TESTING.
    METHODS test_guard_blocks_unapproved   FOR TESTING.
    METHODS test_guard_blocks_rejected_pr  FOR TESTING.
    METHODS test_guard_blocks_cr_release   FOR TESTING.
    METHODS test_guard_allows_cr_release   FOR TESTING.
    METHODS test_guard_allows_approved_pr  FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_guard_skips_non_code_cr   FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_promote_after_pr_merged   FOR TESTING RAISING zcx_ado_cts_error.
    METHODS test_promote_rejects_open_pr   FOR TESTING.
    METHODS test_promote_idempotent_retry  FOR TESTING RAISING zcx_ado_cts_error.

ENDCLASS.

CLASS zcl_ado_cts_unit_tests IMPLEMENTATION.

  METHOD test_code_object_filter.
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = zcl_ado_cts_diff_utils=>is_code_object( iv_pgmid = 'R3TR' iv_object = 'CLAS' ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = zcl_ado_cts_diff_utils=>is_code_object( iv_pgmid = 'LIMU' iv_object = 'METH' ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = zcl_ado_cts_diff_utils=>is_code_object( iv_pgmid = 'R3TR' iv_object = 'DDLS' ) ).
    " Customizing / table content / non-code entries must be excluded
    cl_abap_unit_assert=>assert_equals(
      exp = abap_false
      act = zcl_ado_cts_diff_utils=>is_code_object( iv_pgmid = 'R3TR' iv_object = 'TABU' ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_false
      act = zcl_ado_cts_diff_utils=>is_code_object( iv_pgmid = 'R3TR' iv_object = 'TDAT' ) ).
  ENDMETHOD.

  METHOD test_badi_triggers_only_tasks.
    DATA(lo_badi) = NEW zcl_im_ado_cts_release( ).

    " Workbench tasks ('S' Dev/Correction, 'R' Repair, 'X' Unclassified) -> eligible
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = lo_badi->is_eligible_task_type( zif_ado_cts_constants=>gc_trfunc_dev_task ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = lo_badi->is_eligible_task_type( zif_ado_cts_constants=>gc_trfunc_repair_task ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_true
      act = lo_badi->is_eligible_task_type( zif_ado_cts_constants=>gc_trfunc_unclass_task ) ).

    " Main Workbench CR ('K'), Customizing CR ('W'), Customizing Task ('Q') -> NOT eligible
    cl_abap_unit_assert=>assert_equals(
      exp = abap_false
      act = lo_badi->is_eligible_task_type( zif_ado_cts_constants=>gc_trfunc_workbench ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_false
      act = lo_badi->is_eligible_task_type( 'W' ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = abap_false
      act = lo_badi->is_eligible_task_type( 'Q' ) ).
  ENDMETHOD.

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
      trfunction    = 'K'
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
      trfunction  = 'K'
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
      trfunction    = 'K'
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
      is_diff        = ls_diff
      is_config      = ls_cfg
      iv_task_trkorr = 'DEVK900124'
      iv_persist     = abap_false ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_git_double->mv_repo_created ).
    cl_abap_unit_assert=>assert_equals( exp = 'DEVK900123' act = ls_map-trkorr ).
    cl_abap_unit_assert=>assert_equals( exp = 42 act = ls_map-ado_pr_id ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lo_git_double->mv_pr_create_count ).
    cl_abap_unit_assert=>assert_equals( exp = 'cr/devk900123' act = ls_map-ado_branch ).
    cl_abap_unit_assert=>assert_equals( exp = zif_ado_cts_constants=>gc_import_status-pending act = ls_map-import_status ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*Task DEVK900124*' act = lo_git_double->ms_last_push-commits[ 1 ]-comment ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*SAP-CR: DEVK900123*' act = lo_git_double->ms_last_pr_req-description ).
  ENDMETHOD.

  METHOD test_second_task_reuses_cr_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_cr_branch_oid = 'cccccccccccccccccccccccccccccccccccccccc'.
    lo_git_double->mv_pr_status     = zif_ado_cts_constants=>gc_pr_status-active.

    DATA(lo_badi) = NEW lcl_release_badi_double( io_git_client = lo_git_double ).
    lo_badi->ms_existing_map = VALUE zado_cr_pr_map(
      trkorr      = 'DEVK900123'
      ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001'
      ado_branch  = 'cr/devk900123'
      ado_pr_id   = 42 ).

    DATA(ls_diff) = VALUE zts_ado_transport_diff(
      trkorr        = 'DEVK900123'
      trfunction    = 'K'
      description   = 'Add payment validation'
      owner         = 'DEVELOPER2'
      source_system = 'DEV'
      sap_project   = 'ZFIN_CORE'
      object_count  = 1
      objects       = VALUE ztt_ado_object_diff( (
        pgmid          = 'R3TR'
        object         = 'CLAS'
        obj_name       = 'ZCL_PAY_VALIDATOR'
        file_path      = '/src/zfin/zcl_pay_validator.clas.abap'
        change_type    = zif_ado_cts_constants=>gc_change_type-edit
        current_source = 'CLASS zcl_pay_validator DEFINITION PUBLIC. " v2 ENDCLASS.' ) ) ).

    DATA(ls_cfg) = VALUE zado_proj_cfg(
      sap_project      = 'ZFIN_CORE'
      active           = abap_true
      rfc_destination  = 'ZADO_REST_API'
      ado_project      = 'SAP-ERP'
      ado_repo_name    = 'sap-zfin-core'
      default_branch   = 'main'
      auto_create_repo = abap_true
      auto_create_pr   = abap_true ).

    DATA(ls_map) = lo_badi->sync_diff_with_config(
      is_diff        = ls_diff
      is_config      = ls_cfg
      iv_task_trkorr = 'DEVK900125'
      iv_persist     = abap_false ).

    " Must push onto existing CR branch HEAD (not main) and reuse PR #42 without creating a duplicate
    cl_abap_unit_assert=>assert_equals(
      exp = 'cccccccccccccccccccccccccccccccccccccccc'
      act = lo_git_double->ms_last_push-ref_updates[ 1 ]-old_object_id ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'refs/heads/cr/devk900123'
      act = lo_git_double->ms_last_push-ref_updates[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lo_git_double->mv_pr_create_count ).
    cl_abap_unit_assert=>assert_equals( exp = 42 act = ls_map-ado_pr_id ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*updated*' act = ls_map-last_message ).
  ENDMETHOD.

  METHOD test_guard_blocks_missing_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    DATA(lo_guard)      = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project        = 'ZFIN_CORE'
      active             = abap_true
      block_import_no_pr = abap_true
      min_approvals      = 1 ).

    TRY.
        lo_guard->zif_badi_ado_import_guard~check_before_import(
          iv_trkorr     = 'DEVK900300'
          iv_target_sys = 'QAS' ).
        cl_abap_unit_assert=>fail( 'Expected 412 PR_MISSING when code Workbench CR has no linked PR.' ).
      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        cl_abap_unit_assert=>assert_equals( exp = 412 act = lo_err->mv_http_status ).
        cl_abap_unit_assert=>assert_equals( exp = 'PR_MISSING' act = lo_err->mv_error_code ).
    ENDTRY.
  ENDMETHOD.

  METHOD test_guard_blocks_unapproved.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Reviewer A' vote = zif_ado_cts_constants=>gc_pr_vote-no_vote is_required = abap_true ) ).

    DATA(lo_guard) = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr = 'DEVK900301' sap_project = 'ZFIN_CORE' ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001' ado_pr_id = 42 ).
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project = 'ZFIN_CORE' active = abap_true default_branch = 'main'
      min_approvals = 1 block_import_no_pr = abap_true ).

    TRY.
        lo_guard->zif_badi_ado_import_guard~check_before_import(
          iv_trkorr     = 'DEVK900301'
          iv_target_sys = 'QAS' ).
        cl_abap_unit_assert=>fail( 'Expected 412 PR_NOT_APPROVED for unapproved PR.' ).
      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        cl_abap_unit_assert=>assert_equals( exp = 412 act = lo_err->mv_http_status ).
        cl_abap_unit_assert=>assert_equals( exp = 'PR_NOT_APPROVED' act = lo_err->mv_error_code ).
    ENDTRY.
  ENDMETHOD.

  METHOD test_guard_blocks_rejected_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Reviewer A' vote = zif_ado_cts_constants=>gc_pr_vote-approved )
      ( display_name = 'Reviewer B' vote = zif_ado_cts_constants=>gc_pr_vote-rejected ) ).

    DATA(lo_guard) = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr = 'DEVK900302' sap_project = 'ZFIN_CORE' ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001' ado_pr_id = 42 ).
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project = 'ZFIN_CORE' active = abap_true default_branch = 'main'
      min_approvals = 1 block_import_no_pr = abap_true ).

    TRY.
        lo_guard->zif_badi_ado_import_guard~check_before_import(
          iv_trkorr     = 'DEVK900302'
          iv_target_sys = 'QAS' ).
        cl_abap_unit_assert=>fail( 'Expected 412 PR_NOT_APPROVED when any reviewer rejected the PR.' ).
      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        cl_abap_unit_assert=>assert_equals( exp = 412 act = lo_err->mv_http_status ).
        cl_abap_unit_assert=>assert_equals( exp = 'PR_NOT_APPROVED' act = lo_err->mv_error_code ).
    ENDTRY.
  ENDMETHOD.

  METHOD test_guard_blocks_cr_release.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Reviewer A' vote = zif_ado_cts_constants=>gc_pr_vote-no_vote is_required = abap_true ) ).

    DATA(lo_guard) = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr = 'DEVK900305' sap_project = 'ZFIN_CORE' ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001' ado_pr_id = 42 ).
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project = 'ZFIN_CORE' active = abap_true default_branch = 'main' min_approvals = 1 ).

    lo_guard->if_ex_cts_request_check~check_before_release(
      EXPORTING
        request    = 'DEVK900305'
        type       = zif_ado_cts_constants=>gc_trfunc_workbench
        owner      = 'DEVELOPER1'
        text       = 'Release CR without PR approval'
        attributes = VALUE #( )
        objects    = VALUE #( )
        keys       = VALUE #( )
      EXCEPTIONS
        cancel     = 1
        OTHERS     = 2 ).

    cl_abap_unit_assert=>assert_equals( exp = 1 act = sy-subrc ).
  ENDMETHOD.

  METHOD test_guard_allows_cr_release.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Lead Reviewer' vote = zif_ado_cts_constants=>gc_pr_vote-approved is_required = abap_true ) ).

    DATA(lo_guard) = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr = 'DEVK900306' sap_project = 'ZFIN_CORE' ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001' ado_pr_id = 42 ).
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project = 'ZFIN_CORE' active = abap_true default_branch = 'main' min_approvals = 1 ).

    lo_guard->if_ex_cts_request_check~check_before_release(
      EXPORTING
        request    = 'DEVK900306'
        type       = zif_ado_cts_constants=>gc_trfunc_workbench
        owner      = 'DEVELOPER1'
        text       = 'Release CR after PR approval'
        attributes = VALUE #( )
        objects    = VALUE #( )
        keys       = VALUE #( )
      EXCEPTIONS
        cancel     = 1
        OTHERS     = 2 ).

    cl_abap_unit_assert=>assert_equals( exp = 0 act = sy-subrc ).
  ENDMETHOD.

  METHOD test_guard_allows_approved_pr.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-active.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Lead Reviewer' vote = zif_ado_cts_constants=>gc_pr_vote-approved is_required = abap_true ) ).

    DATA(lo_guard) = NEW lcl_pr_guard_double( io_git_client = lo_git_double ).
    lo_guard->mv_is_code_wb = abap_true.
    lo_guard->ms_stored_map = VALUE zado_cr_pr_map(
      trkorr = 'DEVK900303' sap_project = 'ZFIN_CORE' ado_project = 'SAP-ERP'
      ado_repo_id = 'repo-guid-001' ado_pr_id = 42 ).
    lo_guard->ms_stored_cfg = VALUE zado_proj_cfg(
      sap_project = 'ZFIN_CORE' active = abap_true default_branch = 'main'
      min_approvals = 1 block_import_no_pr = abap_true ).

    DATA(ls_res) = lo_guard->zif_badi_ado_import_guard~check_before_import(
      iv_trkorr     = 'DEVK900303'
      iv_target_sys = 'QAS' ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_res-is_approved ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = ls_res-approval_count ).
  ENDMETHOD.

  METHOD test_guard_skips_non_code_cr.
    DATA(lo_guard) = NEW lcl_pr_guard_double( ).
    lo_guard->mv_is_code_wb = abap_false.

    DATA(ls_res) = lo_guard->zif_badi_ado_import_guard~check_before_import(
      iv_trkorr     = 'DEVK900304'
      iv_target_sys = 'QAS' ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_res-is_code_wb_cr ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_res-is_approved ).
  ENDMETHOD.

  METHOD test_promote_after_pr_merged.
    DATA(lo_git_double) = NEW lcl_git_client_double( ).
    lo_git_double->mv_pr_status = zif_ado_cts_constants=>gc_pr_status-completed.
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Lead Reviewer' vote = zif_ado_cts_constants=>gc_pr_vote-approved is_required = abap_true ) ).

    DATA(lo_promoter) = NEW lcl_promoter_double( io_git_client = lo_git_double ).
    lo_promoter->mv_is_code_wb = abap_true.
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
      min_approvals   = 1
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
    lo_git_double->mt_reviewers = VALUE ztt_ado_pr_reviewer(
      ( display_name = 'Lead Reviewer' vote = zif_ado_cts_constants=>gc_pr_vote-approved is_required = abap_true ) ).

    DATA(lo_promoter) = NEW lcl_promoter_double( io_git_client = lo_git_double ).
    lo_promoter->mv_is_code_wb = abap_true.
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
      min_approvals   = 1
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
    lo_promoter->mv_is_code_wb = abap_true.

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
