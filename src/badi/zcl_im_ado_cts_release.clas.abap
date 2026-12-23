"! BAdI Implementation for CTS_EXPORT_FEEDBACK (IF_EX_CTS_EXPORT_FEEDBACK)
"!
"! Triggered automatically when a Workbench (K) or Customizing (W) Change Request
"! is released and exported in SE09/SE10:
"!   1. Extracts object sources and line-level diffs via ZCL_ADO_CTS_DIFF_UTILS.
"!   2. Resolves the SAP Project and corresponding Azure DevOps repository.
"!   3. Creates & bootstraps the ADO Git repository if it does not yet exist.
"!   4. Pushes all changed objects + diff.json + manifest.json to branch cr/<trkorr>.
"!   5. Creates a Pull Request against the default branch (main).
"!   6. Links the Pull Request back to the CR (ZADO_CR_PR_MAP + E070A attributes)
"!      so Step 3 (Gateway promotion service) can verify & import the CR to TEST.
CLASS zcl_im_ado_cts_release DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_ex_cts_export_feedback.

    METHODS constructor
      IMPORTING
        io_diff_utils TYPE REF TO zcl_ado_cts_diff_utils OPTIONAL
        io_git_client TYPE REF TO zif_ado_git_client     OPTIONAL.

    "! Executes the full sync workflow for a single Change Request and returns
    "! the persisted CR <-> PR mapping record.
    METHODS sync_transport_to_ado
      IMPORTING
        iv_trkorr     TYPE trkorr
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

    "! Testable core orchestration accepting a pre-built diff bundle and config.
    METHODS sync_diff_with_config
      IMPORTING
        is_diff       TYPE zif_ado_cts_types=>ty_transport_diff
        is_config     TYPE zado_proj_cfg
        iv_persist    TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

  PRIVATE SECTION.
    DATA mo_diff_utils TYPE REF TO zcl_ado_cts_diff_utils.
    DATA mo_git_client TYPE REF TO zif_ado_git_client.

    METHODS is_eligible_request
      IMPORTING
        is_request         TYPE cts_feedback_request
      RETURNING
        VALUE(rv_eligible) TYPE abap_bool.

    METHODS resolve_git_client
      IMPORTING
        iv_rfc_dest      TYPE rfcdest
      RETURNING
        VALUE(ro_client) TYPE REF TO zif_ado_git_client.

    METHODS build_pr_web_url
      IMPORTING
        is_repo       TYPE zif_ado_cts_types=>ty_ado_repo
        iv_pr_id      TYPE i
      RETURNING
        VALUE(rv_url) TYPE string.

    METHODS log_sync_event
      IMPORTING
        iv_trkorr   TYPE trkorr
        iv_msgty    TYPE symsgty
        iv_message  TYPE string.

ENDCLASS.

CLASS zcl_im_ado_cts_release IMPLEMENTATION.

  METHOD constructor.
    mo_diff_utils = COND #(
      WHEN io_diff_utils IS BOUND THEN io_diff_utils
      ELSE NEW zcl_ado_cts_diff_utils( ) ).
    mo_git_client = io_git_client.
  ENDMETHOD.

  METHOD if_ex_cts_export_feedback~feedback_after_export.
    LOOP AT it_requests INTO DATA(ls_req).
      IF is_eligible_request( ls_req ) = abap_false.
        CONTINUE.
      ENDIF.

      DATA lv_fail_on_error TYPE abap_bool VALUE abap_false.

      TRY.
          DATA(lv_sap_proj) = mo_diff_utils->resolve_sap_project( ls_req-trkorr ).
          DATA(ls_cfg)      = mo_diff_utils->get_project_config( lv_sap_proj ).
          lv_fail_on_error  = ls_cfg-fail_on_error.

          DATA(ls_diff) = mo_diff_utils->build_transport_diff( ls_req-trkorr ).
          DATA(ls_map)  = sync_diff_with_config(
            is_diff   = ls_diff
            is_config = ls_cfg ).

          log_sync_event(
            iv_trkorr  = ls_req-trkorr
            iv_msgty   = 'S'
            iv_message = |Pushed CR { ls_req-trkorr } to ADO repo '{ ls_map-ado_repo_name }' |
                      && |branch '{ ls_map-ado_branch }' (PR #{ ls_map-ado_pr_id }).| ).

        CATCH zcx_ado_cts_error INTO DATA(lx_err).
          log_sync_event(
            iv_trkorr  = ls_req-trkorr
            iv_msgty   = 'E'
            iv_message = lx_err->get_text( ) ).

          IF lv_fail_on_error = abap_true.
            MESSAGE lx_err->get_text( ) TYPE 'E'.
          ENDIF.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD sync_transport_to_ado.
    DATA(ls_diff) = mo_diff_utils->build_transport_diff( iv_trkorr ).
    DATA(ls_cfg)  = mo_diff_utils->get_project_config( ls_diff-sap_project ).

    rs_map = sync_diff_with_config(
      is_diff   = ls_diff
      is_config = ls_cfg ).
  ENDMETHOD.

  METHOD sync_diff_with_config.
    DATA(lo_client)      = resolve_git_client( is_config-rfc_destination ).
    DATA(lv_ado_project) = CONV string( is_config-ado_project ).
    DATA(lv_repo_name)   = CONV string( is_config-ado_repo_name ).
    DATA(lv_default_br)  = CONV string( COND #(
      WHEN is_config-default_branch IS NOT INITIAL
        THEN is_config-default_branch
      ELSE zif_ado_cts_types=>gc_default_branch ) ).

    " 1. Ensure a repo directly connected to the SAP Project exists (create & bootstrap if missing)
    DATA(ls_repo) = lo_client->ensure_repository(
      iv_ado_project    = lv_ado_project
      iv_repo_name      = lv_repo_name
      iv_sap_project    = is_diff-sap_project
      iv_default_branch = lv_default_br
      iv_auto_create    = is_config-auto_create_repo ).

    " 2. Fetch HEAD SHA and current file tree of the default branch
    DATA(lv_base_oid) = lo_client->get_branch_object_id(
      iv_ado_project = lv_ado_project
      iv_repo_id     = ls_repo-id
      iv_branch_name = lv_default_br ).

    DATA(lt_existing_paths) = lo_client->list_repo_paths(
      iv_ado_project = lv_ado_project
      iv_repo_id     = ls_repo-id
      iv_branch_name = lv_default_br ).

    " 3. Create feature branch cr/<trkorr> and push all object sources + diff/manifest JSON
    DATA(lv_cr_branch) = |cr/{ zcl_ado_cts_diff_utils=>sanitize_git_name( is_diff-trkorr ) }|.

    DATA(ls_push_req) = mo_diff_utils->build_git_push_payload(
      is_diff           = is_diff
      iv_base_object_id = lv_base_oid
      iv_branch_name    = lv_cr_branch
      it_existing_paths = lt_existing_paths ).

    DATA(ls_push_resp) = lo_client->push_changes(
      iv_ado_project = lv_ado_project
      iv_repo_id     = ls_repo-id
      is_push_req    = ls_push_req ).

    DATA(lv_commit_id) = VALUE #( ls_push_resp-commits[ 1 ]-commit_id OPTIONAL ).

    " 4. Create Pull Request from cr/<trkorr> -> main (Step 4)
    DATA ls_pr_resp TYPE zif_ado_cts_types=>ty_ado_pr_resp.
    IF is_config-auto_create_pr = abap_true.
      DATA(ls_pr_req) = mo_diff_utils->build_pull_request_payload(
        is_diff          = is_diff
        iv_source_branch = lv_cr_branch
        iv_target_branch = lv_default_br ).

      ls_pr_resp = lo_client->create_pull_request(
        iv_ado_project = lv_ado_project
        iv_repo_id     = ls_repo-id
        is_pr_req      = ls_pr_req ).
    ENDIF.

    " 5. Connect Pull Request back to the CR for Step 3 pipeline promotion
    rs_map = VALUE zado_cr_pr_map(
      trkorr         = is_diff-trkorr
      sap_project    = is_diff-sap_project
      ado_project    = is_config-ado_project
      ado_repo_id    = ls_repo-id
      ado_repo_name  = ls_repo-name
      ado_branch     = lv_cr_branch
      ado_commit_id  = lv_commit_id
      ado_pr_id      = ls_pr_resp-pull_request_id
      ado_pr_url     = build_pr_web_url( is_repo = ls_repo iv_pr_id = ls_pr_resp-pull_request_id )
      pr_status      = COND #( WHEN ls_pr_resp-status IS NOT INITIAL
                               THEN ls_pr_resp-status
                               ELSE zif_ado_cts_types=>gc_pr_status-active )
      import_status  = zif_ado_cts_types=>gc_import_status-pending
      target_sys     = is_config-target_sys
      target_client  = is_config-target_client
      source_sys     = is_diff-source_system
      cr_owner       = is_diff-owner
      cr_description = is_diff-description
      last_message   = |Pushed to { ls_repo-name } ({ lv_cr_branch }); PR #{ ls_pr_resp-pull_request_id } created.| ).

    IF iv_persist = abap_true.
      mo_diff_utils->save_cr_pr_link(
        is_map           = rs_map
        iv_write_tr_attr = abap_true ).
    ENDIF.
  ENDMETHOD.

  METHOD is_eligible_request.
    " Process only top-level Workbench ('K') and Customizing ('W') requests that exported cleanly
    rv_eligible = xsdbool(
      is_request-strkorr IS INITIAL
      AND ( is_request-trfunction = 'K' OR is_request-trfunction = 'W' )
      AND is_request-retcode <= 4 ).
  ENDMETHOD.

  METHOD resolve_git_client.
    ro_client = COND #(
      WHEN mo_git_client IS BOUND THEN mo_git_client
      ELSE NEW zcl_ado_git_client( iv_rfc_destination = iv_rfc_dest ) ).
  ENDMETHOD.

  METHOD build_pr_web_url.
    IF iv_pr_id <= 0.
      RETURN.
    ENDIF.

    rv_url = COND #(
      WHEN is_repo-web_url IS NOT INITIAL
        THEN |{ is_repo-web_url }/pullrequest/{ iv_pr_id }|
      ELSE |{ is_repo-url }/pullrequests/{ iv_pr_id }| ).
  ENDMETHOD.

  METHOD log_sync_event.
    " Write to SAP Application Log (SLG1) when object ZADO_CTS exists; safe fallback otherwise
    DATA ls_log TYPE bal_s_log.
    DATA lv_log_handle TYPE balloghndl.

    ls_log = VALUE #(
      object    = 'ZADO_CTS'
      subobject = 'RELEASE'
      extnumber = iv_trkorr
      aluser    = sy-uname
      aldate    = sy-datum
      altime    = sy-uzeit ).

    CALL FUNCTION 'BAL_LOG_CREATE'
      EXPORTING
        i_s_log                 = ls_log
      IMPORTING
        e_log_handle            = lv_log_handle
      EXCEPTIONS
        log_header_inconsistent = 1
        OTHERS                  = 2.

    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    CALL FUNCTION 'BAL_LOG_MSG_ADD_FREE_TEXT'
      EXPORTING
        i_log_handle = lv_log_handle
        i_msgty      = iv_msgty
        i_text       = CONV char200( iv_message )
      EXCEPTIONS
        OTHERS       = 1.

    DATA lt_handles TYPE bal_t_logh.
    APPEND lv_log_handle TO lt_handles.

    CALL FUNCTION 'BAL_DB_SAVE'
      EXPORTING
        i_t_log_handle = lt_handles
      EXCEPTIONS
        OTHERS         = 1.
  ENDMETHOD.

ENDCLASS.
