# SE24 / SE19 BAdI Class View: `ZCL_IM_ADO_PR_GUARD`

Source: [zcl_im_ado_pr_guard.clas.abap](zcl_im_ado_pr_guard.clas.abap)

## SE24 Class Builder & Dual-BAdI Guard Diagram

```mermaid
classDiagram
    class zif_badi_ado_import_guard {
        <<SE18 BAdI: ZBADI_ADO_IMPORT_GUARD>>
        +check_before_import(iv_trkorr, iv_target_sys) zts_ado_pr_approval
    }

    class if_ex_cts_request_check {
        <<SAP Standard BAdI: CTS_REQUEST_CHECK>>
        +check_before_release(request, type, ...)
    }

    class zcl_im_ado_pr_guard {
        <<SE19 BAdI Impl, create public>>
        #mo_diff_utils : REF TO zcl_ado_cts_diff_utils
        #mo_git_client : REF TO zif_ado_git_client
        +constructor(io_diff_utils, io_git_client)
        +zif_badi_ado_import_guard~check_before_import(iv_trkorr, iv_target_sys) zts_ado_pr_approval
        +if_ex_cts_request_check~check_before_release(...)
        +verify_pr_approved_for_cr(iv_trkorr, iv_target_sys) zts_ado_pr_approval
        #check_is_code_workbench_cr(iv_trkorr : trkorr) zde_ado_flag
        #load_cr_mapping(iv_trkorr : trkorr) zado_cr_pr_map
        #load_project_config(iv_sap_project : trkorr_p) zado_proj_cfg
        -resolve_git_client(iv_rfc_dest : rfcdest) REF TO zif_ado_git_client
    }

    class lcl_pr_guard_double {
        <<ABAP Unit Subclass>>
    }

    zif_badi_ado_import_guard <|.. zcl_im_ado_pr_guard : blocks STMS import
    if_ex_cts_request_check <|.. zcl_im_ado_pr_guard : blocks CR release in SE09/SE10
    zcl_im_ado_pr_guard --> zcl_ado_cts_diff_utils : code-CR check & vote eval
    zcl_im_ado_pr_guard --> zif_ado_git_client : live ADO PR reviewer check
    zcl_im_ado_pr_guard ..> zcx_ado_cts_error : raises (412 PR_MISSING / PR_NOT_APPROVED)
    zcl_im_ado_pr_guard <|-- lcl_pr_guard_double : subclassed in unit tests
```

## Wiring the Pre-Import Guard into STMS (`TMS_MGR_IMPORT_TR_REQUEST`)

Because SAP Basis does not ship a native synchronous pre-import BAdI in STMS, activate an implicit enhancement at `START-OF-FUNCTION` of `TMS_MGR_IMPORT_TR_REQUEST` calling `ZBADI_ADO_IMPORT_GUARD`:

```abap
DATA lo_import_guard TYPE REF TO zbadi_ado_import_guard.
TRY.
    GET BADI lo_import_guard.
    CALL BADI lo_import_guard->check_before_import
      EXPORTING
        iv_trkorr     = iv_request
        iv_target_sys = iv_system.
  CATCH zcx_ado_cts_error INTO DATA(lo_guard_err).
    DATA(lv_guard_msg) = lo_guard_err->get_text( ).
    MESSAGE lv_guard_msg TYPE 'E' RAISING alert.
ENDTRY.
```

## Guard Decision Matrix

| CR / Task Type | PR Status & Votes | Outcome |
| :--- | :--- | :--- |
| Workbench Task (`S` / `R` / `X`) | Any | **Bypassed** (handled by `ZCL_IM_ADO_CTS_RELEASE` to push & create/update PR) |
| Customizing (`W`) or Non-Code CR | Any / None | **Allowed** (guard bypassed) |
| Code Workbench (`K`) | No linked PR in `ZADO_CR_PR_MAP` | **Blocked on CR release & STMS upload** (`412 PR_MISSING`) |
| Code Workbench (`K`) | PR abandoned or wrong target branch | **Blocked on CR release & STMS upload** (`412 PR_NOT_APPROVED`) |
| Code Workbench (`K`) | Any reviewer voted `-10` (Rejected) or `-5` (Waiting) | **Blocked on CR release & STMS upload** (`412 PR_NOT_APPROVED`) |
| Code Workbench (`K`) | Required reviewer missing or `< MIN_APPROVALS` (`vote >= 10`) | **Blocked on CR release & STMS upload** (`412 PR_NOT_APPROVED`) |
| Code Workbench (`K`) | Approved (`>= MIN_APPROVALS`, zero rejections/waiting) | **Allowed** |
