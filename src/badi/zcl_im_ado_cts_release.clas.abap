"! BAdI Implementation for CTS_REQUEST_CHECK (IF_EX_CTS_REQUEST_CHECK)
"! Triggered on TASK release ONLY for code-related Workbench tasks ('S', 'R', 'X')
"! belonging to a top-level Workbench CR ('K'):
"!   1. Resolves the parent Workbench CR ('K') and verifies the task contains code objects.
"!   2. Extracts code object sources and line diffs via ZCL_ADO_CTS_DIFF_UTILS (keyed by parent CR).
"!   3. Resolves SAP Project and ensures its Azure DevOps Git repo exists.
"!   4. Pushes changed code objects + manifest.json + diff.json to the CR branch `cr/<parent_cr>`
"!      (creating the branch on the first task, or appending commits on subsequent tasks).
"!   5. Creates a Pull Request `cr/<parent_cr>` -> main (or reuses the existing active PR)
"!      and links PR <-> parent CR in ZADO_CR_PR_MAP so CR release guard & Step 3 can verify it.
CLASS zcl_im_ado_cts_release DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_ex_cts_request_check.

    METHODS constructor
      IMPORTING
        io_diff_utils TYPE REF TO zcl_ado_cts_diff_utils OPTIONAL
        io_git_client TYPE REF TO zif_ado_git_client     OPTIONAL.

    "! Executes the full task-release sync workflow: diffs the task, pushes onto
    "! the parent CR branch `cr/<parent_cr>`, and creates/updates the CR's Pull Request.
    METHODS sync_task_to_ado
      IMPORTING
        iv_task_trkorr TYPE trkorr
      RETURNING
        VALUE(rs_map)  TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

    "! Executes a full-CR sync workflow (manual / fallback entry point).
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
        is_diff        TYPE zts_ado_transport_diff
        is_config      TYPE zado_proj_cfg
        iv_task_trkorr TYPE trkorr       OPTIONAL
        iv_persist     TYPE zde_ado_flag DEFAULT abap_true
      RETURNING
        VALUE(rs_map)  TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

    "! Evaluates whether a released transport type is a Workbench task ('S', 'R', 'X').
    METHODS is_eligible_task_type
      IMPORTING
        iv_trfunction      TYPE trfunction
      RETURNING
        VALUE(rv_eligible) TYPE zde_ado_flag.

  PROTECTED SECTION.
    DATA mo_diff_utils TYPE REF TO zcl_ado_cts_diff_utils.
    DATA mo_git_client TYPE REF TO zif_ado_git_client.

    METHODS load_existing_cr_mapping
      IMPORTING
        iv_trkorr     TYPE trkorr
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map.

  PRIVATE SECTION.
    METHODS resolve_git_client
      IMPORTING
        iv_rfc_dest      TYPE rfcdest
      RETURNING
        VALUE(ro_client) TYPE REF TO zif_ado_git_client.

    METHODS build_pr_web_url
      IMPORTING
        is_repo       TYPE zts_ado_repo
        iv_pr_id      TYPE zde_ado_pr_id
      RETURNING
        VALUE(rv_url) TYPE zde_ado_pr_url.

    METHODS log_sync_event
      IMPORTING
        iv_trkorr  TYPE trkorr
        iv_msgty   TYPE symsgty
        iv_message TYPE string.

ENDCLASS.

CLASS zcl_im_ado_cts_release IMPLEMENTATION.

  METHOD constructor.
    mo_diff_utils = COND #(
      WHEN io_diff_utils IS BOUND THEN io_diff_utils
      ELSE NEW zcl_ado_cts_diff_utils( ) ).
    mo_git_client = io_git_client.
  ENDMETHOD.

  METHOD if_ex_cts_request_check~check_before_release.
    " Trigger ONLY when releasing a Workbench task ('S', 'R', 'X');
    " releasing the top-level CR ('K') is guarded by ZCL_IM_ADO_PR_GUARD.
    IF is_eligible_task_type( type ) = abap_false.
      RETURN.
    ENDIF.

    IF mo_diff_utils->is_code_workbench_task( request ) = abap_false.
      RETURN.
    ENDIF.

    DATA(lv_fail_on_error) = CONV zde_ado_flag( abap_false ).

    TRY.
        DATA(ls_diff) = mo_diff_utils->build_task_diff( request ).
        DATA(ls_cfg)  = mo_diff_utils->get_project_config( ls_diff-sap_project ).
        lv_fail_on_error = ls_cfg-fail_on_error.

        DATA(ls_map) = sync_diff_with_config(
          is_diff        = ls_diff
          is_config      = ls_cfg
          iv_task_trkorr = request ).

        log_sync_event(
          iv_trkorr  = ls_diff-trkorr
          iv_msgty   = 'S'
          iv_message = |Task { request } pushed to CR { ls_diff-trkorr } branch '{ ls_map-ado_branch }' |
                    && |in ADO repo '{ ls_map-ado_repo_name }' (PR #{ ls_map-ado_pr_id }).| ).

      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        DATA(lv_err_text) = lo_err->get_text( ).
        log_sync_event(
          iv_trkorr  = request
          iv_msgty   = 'E'
          iv_message = lv_err_text ).

        IF lv_fail_on_error = abap_true.
          MESSAGE lv_err_text TYPE 'E' RAISING cancel.
        ENDIF.
    ENDTRY.
  ENDMETHOD.

  METHOD sync_task_to_ado.
    DATA(ls_diff) = mo_diff_utils->build_task_diff( iv_task_trkorr ).
    DATA(ls_cfg)  = mo_diff_utils->get_project_config( ls_diff-sap_project ).

    rs_map = sync_diff_with_config(
      is_diff        = ls_diff
      is_config      = ls_cfg
      iv_task_trkorr = iv_task_trkorr ).
  ENDMETHOD.

  METHOD sync_transport_to_ado.
    DATA(ls_diff) = mo_diff_utils->build_transport_diff( iv_trkorr ).
    DATA(ls_cfg)  = mo_diff_utils->get_project_config( ls_diff-sap_project ).

    rs_map = sync_diff_with_config(
      is_diff   = ls_diff
      is_config = ls_cfg ).
  ENDMETHOD.

  METHOD sync_diff_with_config.
    DATA(lo_client)     = resolve_git_client( is_config-rfc_destination ).
    DATA(lv_default_br) = COND zde_ado_branch(
      WHEN is_config-default_branch IS NOT INITIAL
        THEN is_config-default_branch
      ELSE zif_ado_cts_constants=>gc_default_branch ).

    " 1. Ensure an ADO Git repo directly connected to the SAP Project exists
    DATA(ls_repo) = lo_client->ensure_repository(
      iv_ado_project    = is_config-ado_project
      iv_repo_name      = is_config-ado_repo_name
      iv_sap_project    = is_diff-sap_project
      iv_default_branch = lv_default_br
      iv_auto_create    = is_config-auto_create_repo ).

    DATA(lv_repo_id) = CONV zde_ado_repo_id( ls_repo-id ).

    " 2. Branch is ALWAYS per parent CR: cr/<trkorr>.
    "    If an earlier task under the same CR already created cr/<trkorr>,
    "    append a new commit onto cr/<trkorr>; otherwise branch off default_branch.
    DATA(lv_cr_branch) = CONV zde_ado_branch(
      |cr/{ zcl_ado_cts_diff_utils=>sanitize_git_name( is_diff-trkorr ) }| ).

    DATA(lv_existing_cr_oid) = lo_client->get_branch_object_id(
      iv_ado_project     = is_config-ado_project
      iv_repo_id         = lv_repo_id
      iv_branch_name     = lv_cr_branch
      iv_allow_not_found = abap_true ).

    DATA(lv_base_oid) = COND zde_ado_commit_id(
      WHEN lv_existing_cr_oid IS NOT INITIAL
        THEN lv_existing_cr_oid
      ELSE lo_client->get_branch_object_id(
        iv_ado_project = is_config-ado_project
        iv_repo_id     = lv_repo_id
        iv_branch_name = lv_default_br ) ).

    DATA(lv_paths_branch) = COND zde_ado_branch(
      WHEN lv_existing_cr_oid IS NOT INITIAL THEN lv_cr_branch
      ELSE lv_default_br ).

    DATA(lt_existing_paths) = lo_client->list_repo_paths(
      iv_ado_project = is_config-ado_project
      iv_repo_id     = lv_repo_id
      iv_branch_name = lv_paths_branch ).

    " 3. Push object sources + manifest.json + diff.json to cr/<parent_cr>
    DATA(ls_push_req) = mo_diff_utils->build_git_push_payload(
      is_diff           = is_diff
      iv_base_object_id = lv_base_oid
      iv_branch_name    = lv_cr_branch
      it_existing_paths = lt_existing_paths
      iv_task_trkorr    = iv_task_trkorr ).

    DATA(ls_push_resp) = lo_client->push_changes(
      iv_ado_project = is_config-ado_project
      iv_repo_id     = lv_repo_id
      is_push_req    = ls_push_req ).

    DATA(lv_commit_id) = CONV zde_ado_commit_id(
      VALUE #( ls_push_resp-commits[ 1 ]-commit_id OPTIONAL ) ).

    " 4. Reuse an existing active Pull Request for this CR if one already exists
    "    (subsequent task release), otherwise create a new PR from cr/<trkorr> -> main.
    DATA ls_pr_resp TYPE zts_ado_pr_resp.
    DATA(lv_pr_reused) = CONV zde_ado_flag( abap_false ).

    DATA(ls_existing_map) = load_existing_cr_mapping( is_diff-trkorr ).
    IF ls_existing_map-ado_pr_id > 0 AND ls_existing_map-ado_repo_id = lv_repo_id.
      TRY.
          DATA(ls_live_pr) = lo_client->get_pull_request(
            iv_ado_project = is_config-ado_project
            iv_repo_id     = lv_repo_id
            iv_pr_id       = ls_existing_map-ado_pr_id ).

          DATA(lv_live_status) = CONV zde_ado_pr_status( to_lower( condense( CONV string( ls_live_pr-status ) ) ) ).
          IF lv_live_status = zif_ado_cts_constants=>gc_pr_status-active.
            ls_pr_resp   = ls_live_pr.
            lv_pr_reused = abap_true.
          ENDIF.
        CATCH zcx_ado_cts_error.
          CLEAR ls_pr_resp.
      ENDTRY.
    ENDIF.

    IF ls_pr_resp-pull_request_id <= 0 AND is_config-auto_create_pr = abap_true.
      DATA(ls_pr_req) = mo_diff_utils->build_pull_request_payload(
        is_diff          = is_diff
        iv_source_branch = lv_cr_branch
        iv_target_branch = lv_default_br ).

      ls_pr_resp = lo_client->create_pull_request(
        iv_ado_project = is_config-ado_project
        iv_repo_id     = lv_repo_id
        is_pr_req      = ls_pr_req ).
    ENDIF.

    DATA(lv_pr_action) = COND string(
      WHEN lv_pr_reused = abap_true THEN 'updated'
      ELSE 'created' ).

    DATA(lv_src_label) = COND string(
      WHEN iv_task_trkorr IS NOT INITIAL THEN |Task { iv_task_trkorr } (CR { is_diff-trkorr })|
      ELSE |CR { is_diff-trkorr }| ).

    " 5. Connect Pull Request back to the parent CR for CR-release check & Step 3 promotion
    rs_map = VALUE zado_cr_pr_map(
      trkorr         = is_diff-trkorr
      sap_project    = is_diff-sap_project
      ado_project    = is_config-ado_project
      ado_repo_id    = lv_repo_id
      ado_repo_name  = CONV zde_ado_repo_name( ls_repo-name )
      ado_branch     = lv_cr_branch
      ado_commit_id  = lv_commit_id
      ado_pr_id      = ls_pr_resp-pull_request_id
      ado_pr_url     = build_pr_web_url( is_repo = ls_repo iv_pr_id = ls_pr_resp-pull_request_id )
      pr_status      = COND #( WHEN ls_pr_resp-status IS NOT INITIAL
                               THEN ls_pr_resp-status
                               ELSE zif_ado_cts_constants=>gc_pr_status-active )
      import_status  = zif_ado_cts_constants=>gc_import_status-pending
      target_sys     = is_config-target_sys
      target_client  = is_config-target_client
      source_sys     = is_diff-source_system
      cr_owner       = is_diff-owner
      cr_description = is_diff-description
      last_message   = |{ lv_src_label } pushed to { ls_repo-name } ({ lv_cr_branch }); PR #{ ls_pr_resp-pull_request_id } { lv_pr_action }.| ).

    IF iv_persist = abap_true.
      mo_diff_utils->save_cr_pr_link(
        is_map           = rs_map
        iv_write_tr_attr = abap_true ).
    ENDIF.
  ENDMETHOD.

  METHOD is_eligible_task_type.
    rv_eligible = zcl_ado_cts_diff_utils=>is_workbench_task_type( iv_trfunction ).
  ENDMETHOD.

  METHOD load_existing_cr_mapping.
    SELECT SINGLE *
      FROM zado_cr_pr_map
      WHERE trkorr = @iv_trkorr
      INTO @rs_map.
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

    rv_url = CONV zde_ado_pr_url( COND string(
      WHEN is_repo-web_url IS NOT INITIAL
        THEN |{ is_repo-web_url }/pullrequest/{ iv_pr_id }|
      ELSE |{ is_repo-url }/pullrequests/{ iv_pr_id }| ) ).
  ENDMETHOD.

  METHOD log_sync_event.
    DATA(ls_log) = VALUE bal_s_log(
      object    = 'ZADO_CTS'
      subobject = 'RELEASE'
      extnumber = iv_trkorr
      aluser    = sy-uname
      aldate    = sy-datum
      altime    = sy-uzeit ).

    DATA lv_log_handle TYPE balloghndl.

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

    DATA(lt_handles) = VALUE bal_t_logh( ( lv_log_handle ) ).

    CALL FUNCTION 'BAL_DB_SAVE'
      EXPORTING
        i_t_log_handle = lt_handles
      EXCEPTIONS
        OTHERS         = 1.
  ENDMETHOD.

ENDCLASS.
