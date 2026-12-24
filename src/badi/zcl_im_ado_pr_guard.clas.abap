"! BAdI Implementation: PR Approval Guard for Code-Related Workbench CRs ('K')
"!
"! Implements TWO BAdI interfaces to block CR release & TEST upload without an approved ADO PR:
"!   1. IF_EX_CTS_REQUEST_CHECK (Standard SAP BAdI CTS_REQUEST_CHECK):
"!        Primary CR release gate in SE09/SE10 — whenever a user tries to release
"!        a code-related Workbench CR ('K'), verifies that its linked Azure DevOps
"!        Pull Request (created on task release) is approved, otherwise blocks
"!        release with MESSAGE ... TYPE 'E' RAISING cancel.
"!   2. ZIF_BADI_ADO_IMPORT_GUARD (BAdI ZBADI_ADO_IMPORT_GUARD):
"!        Defense-in-depth STMS import/upload gate into TEST/QAS/PRD when called
"!        from TMS_MGR_IMPORT_TR_REQUEST or ZCL_ADO_CTS_PROMOTER.
"!
"! Tasks ('S'/'R'/'X'), Customizing CRs ('W'), and non-code CRs bypass this guard.
CLASS zcl_im_ado_pr_guard DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_badi_ado_import_guard.
    INTERFACES if_ex_cts_request_check.

    METHODS constructor
      IMPORTING
        io_diff_utils TYPE REF TO zcl_ado_cts_diff_utils OPTIONAL
        io_git_client TYPE REF TO zif_ado_git_client     OPTIONAL.

    "! Evaluates whether a Change Request may be uploaded/imported:
    "!   - Non-code / non-Workbench CRs -> allowed immediately (IS_CODE_WB_CR = ' ').
    "!   - Code-related Workbench CRs   -> requires a linked, approved ADO Pull Request;
    "!     raises ZCX_ADO_CTS_ERROR (HTTP 412) when missing, unapproved, or rejected.
    METHODS verify_pr_approved_for_cr
      IMPORTING
        iv_trkorr          TYPE trkorr
        iv_target_sys      TYPE tmssysnam OPTIONAL
      RETURNING
        VALUE(rs_approval) TYPE zts_ado_pr_approval
      RAISING
        zcx_ado_cts_error.

  PROTECTED SECTION.
    DATA mo_diff_utils TYPE REF TO zcl_ado_cts_diff_utils.
    DATA mo_git_client TYPE REF TO zif_ado_git_client.

    METHODS check_is_code_workbench_cr
      IMPORTING
        iv_trkorr            TYPE trkorr
      RETURNING
        VALUE(rv_is_code_wb) TYPE zde_ado_flag.

    METHODS load_cr_mapping
      IMPORTING
        iv_trkorr     TYPE trkorr
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map.

    METHODS load_project_config
      IMPORTING
        iv_sap_project   TYPE trkorr_p
      RETURNING
        VALUE(rs_config) TYPE zado_proj_cfg
      RAISING
        zcx_ado_cts_error.

  PRIVATE SECTION.
    METHODS resolve_git_client
      IMPORTING
        iv_rfc_dest      TYPE rfcdest
      RETURNING
        VALUE(ro_client) TYPE REF TO zif_ado_git_client.

ENDCLASS.

CLASS zcl_im_ado_pr_guard IMPLEMENTATION.

  METHOD constructor.
    mo_diff_utils = COND #(
      WHEN io_diff_utils IS BOUND THEN io_diff_utils
      ELSE NEW zcl_ado_cts_diff_utils( ) ).
    mo_git_client = io_git_client.
  ENDMETHOD.

  METHOD zif_badi_ado_import_guard~check_before_import.
    rs_approval = verify_pr_approved_for_cr(
      iv_trkorr     = iv_trkorr
      iv_target_sys = iv_target_sys ).
  ENDMETHOD.

  METHOD if_ex_cts_request_check~check_before_release.
    " Only govern top-level code-related Workbench ('K') CRs.
    " Tasks ('S'/'R'/'X') are synced to Git by ZCL_IM_ADO_CTS_RELEASE and must not be blocked here.
    IF type <> zif_ado_cts_constants=>gc_trfunc_workbench.
      RETURN.
    ENDIF.

    IF check_is_code_workbench_cr( request ) = abap_false.
      RETURN.
    ENDIF.

    TRY.
        " Always enforce approved PR before allowing a code Workbench CR to be released
        verify_pr_approved_for_cr( iv_trkorr = request ).

      CATCH zcx_ado_cts_error INTO DATA(lo_err).
        DATA(lv_err_msg) = lo_err->get_text( ).
        MESSAGE lv_err_msg TYPE 'E' RAISING cancel.
    ENDTRY.
  ENDMETHOD.

  METHOD verify_pr_approved_for_cr.
    " 1. Bypass guard for Customizing ('W') or non-code Workbench CRs
    IF check_is_code_workbench_cr( iv_trkorr ) = abap_false.
      rs_approval = VALUE zts_ado_pr_approval(
        trkorr        = iv_trkorr
        is_code_wb_cr = abap_false
        is_approved   = abap_true
        reason        = |CR { iv_trkorr } is not a code-related Workbench CR; PR approval guard bypassed.| ).
      RETURN.
    ENDIF.

    " 2. Load CR <-> PR mapping (mandatory for every code-related Workbench CR)
    DATA(ls_map) = load_cr_mapping( iv_trkorr ).
    DATA(lv_sap_proj) = COND trkorr_p(
      WHEN ls_map-sap_project IS NOT INITIAL THEN ls_map-sap_project
      ELSE mo_diff_utils->resolve_sap_project( iv_trkorr ) ).

    DATA(ls_cfg) = load_project_config( lv_sap_proj ).

    " Allow explicit project-level opt-out only if BLOCK_IMPORT_NO_PR is explicitly disabled
    IF iv_target_sys IS NOT INITIAL AND ls_cfg-block_import_no_pr = abap_false AND ls_cfg-active = abap_false.
      rs_approval = VALUE zts_ado_pr_approval(
        trkorr        = iv_trkorr
        is_code_wb_cr = abap_true
        is_approved   = abap_true
        reason        = |PR guard disabled for inactive project '{ lv_sap_proj }'.| ).
      RETURN.
    ENDIF.

    DATA(lv_action_lbl) = COND string(
      WHEN iv_target_sys IS NOT INITIAL THEN 'Upload blocked'
      ELSE 'CR release blocked' ).

    IF ls_map-ado_pr_id <= 0 OR ls_map-ado_repo_id IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |{ lv_action_lbl }: Code Workbench CR { iv_trkorr } has no linked Azure DevOps Pull Request (release a code task first).|
        iv_http_status = 412
        iv_error_code  = 'PR_MISSING'
        iv_trkorr      = iv_trkorr ).
    ENDIF.

    " 3. Fetch live Pull Request & reviewer votes from Azure DevOps
    DATA(lo_client) = resolve_git_client( ls_cfg-rfc_destination ).
    DATA(ls_pr) = lo_client->get_pull_request(
      iv_ado_project = ls_map-ado_project
      iv_repo_id     = ls_map-ado_repo_id
      iv_pr_id       = ls_map-ado_pr_id ).

    DATA(lv_expected_branch) = COND zde_ado_branch(
      WHEN ls_cfg-default_branch IS NOT INITIAL THEN ls_cfg-default_branch
      ELSE zif_ado_cts_constants=>gc_default_branch ).

    rs_approval = zcl_ado_cts_diff_utils=>evaluate_pr_approval(
      is_pr              = ls_pr
      iv_trkorr          = iv_trkorr
      iv_min_approvals   = ls_cfg-min_approvals
      iv_expected_target = lv_expected_branch ).

    IF rs_approval-is_approved = abap_false.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |{ lv_action_lbl } for CR { iv_trkorr }: { rs_approval-reason }|
        iv_http_status = 412
        iv_error_code  = 'PR_NOT_APPROVED'
        iv_trkorr      = iv_trkorr ).
    ENDIF.
  ENDMETHOD.

  METHOD check_is_code_workbench_cr.
    rv_is_code_wb = mo_diff_utils->is_code_workbench_cr( iv_trkorr ).
  ENDMETHOD.

  METHOD load_cr_mapping.
    SELECT SINGLE *
      FROM zado_cr_pr_map
      WHERE trkorr = @iv_trkorr
      INTO @rs_map.
  ENDMETHOD.

  METHOD load_project_config.
    rs_config = mo_diff_utils->get_project_config( iv_sap_project ).
  ENDMETHOD.

  METHOD resolve_git_client.
    ro_client = COND #(
      WHEN mo_git_client IS BOUND THEN mo_git_client
      ELSE NEW zcl_ado_git_client( iv_rfc_destination = iv_rfc_dest ) ).
  ENDMETHOD.

ENDCLASS.
