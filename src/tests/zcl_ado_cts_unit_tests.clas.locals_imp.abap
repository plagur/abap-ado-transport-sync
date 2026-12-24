"* use this source file for the definition and implementation of
"* local helper classes, interface definitions and type
"* declarations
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
    IF iv_branch_name CP 'cr/*'.
      rv_object_id = mv_cr_branch_oid.
      IF rv_object_id IS INITIAL AND iv_allow_not_found = abap_false.
        zcx_ado_cts_error=>raise_with_text(
          iv_message     = |Branch 'refs/heads/{ iv_branch_name }' not found.|
          iv_http_status = 404
          iv_error_code  = 'BRANCH_NOT_FOUND' ).
      ENDIF.
      RETURN.
    ENDIF.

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
    mv_pr_create_count += 1.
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
      target_ref_name = mv_pr_target_ref
      reviewers       = mt_reviewers ).
  ENDMETHOD.

ENDCLASS.

CLASS lcl_release_badi_double IMPLEMENTATION.

  METHOD load_existing_cr_mapping.
    rs_map = ms_existing_map.
  ENDMETHOD.

ENDCLASS.

CLASS lcl_promoter_double IMPLEMENTATION.

  METHOD check_is_code_workbench_cr.
    rv_is_code_wb = mv_is_code_wb.
  ENDMETHOD.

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

CLASS lcl_pr_guard_double IMPLEMENTATION.

  METHOD check_is_code_workbench_cr.
    rv_is_code_wb = mv_is_code_wb.
  ENDMETHOD.

  METHOD load_cr_mapping.
    rs_map = ms_stored_map.
  ENDMETHOD.

  METHOD load_project_config.
    rs_config = ms_stored_cfg.
  ENDMETHOD.

ENDCLASS.
