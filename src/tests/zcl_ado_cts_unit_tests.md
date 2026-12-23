# SE24 ABAP Unit View: `ZCL_ADO_CTS_UNIT_TESTS`

Source: [zcl_ado_cts_unit_tests.clas.abap](zcl_ado_cts_unit_tests.clas.abap)

## SE24 Test Class & Local Doubles Diagram

```mermaid
classDiagram
    class zcl_ado_cts_unit_tests {
        <<ABAP Unit, FOR TESTING, SHORT, HARMLESS>>
        -test_code_object_filter()
        -test_badi_skips_customizing_cr()
        -test_line_diff_and_json()
        -test_git_push_reconciles_paths()
        -test_badi_auto_creates_repo_pr()
        -test_guard_blocks_missing_pr()
        -test_guard_blocks_unapproved()
        -test_guard_blocks_rejected_pr()
        -test_guard_allows_approved_pr()
        -test_guard_skips_non_code_cr()
        -test_promote_after_pr_merged()
        -test_promote_rejects_open_pr()
        -test_promote_idempotent_retry()
    }

    class lcl_git_client_double {
        <<Local Test Double>>
        +mv_repo_created : zde_ado_flag
        +mv_pr_status : zde_ado_pr_status
        +mv_pr_target_ref : string
        +ms_last_push : zts_ado_push_req
        +ms_last_pr_req : zts_ado_pr_req
        +mt_existing_paths : string_table
    }

    class lcl_promoter_double {
        <<Local Test Subclass>>
        +ms_stored_map : zado_cr_pr_map
        +ms_stored_cfg : zado_proj_cfg
        +mv_tms_called : zde_ado_flag
        +mv_tms_rc : zde_ado_import_rc
        #load_mapping()
        #load_project_config()
        #save_mapping()
        #execute_tms_import()
    }

    zif_ado_git_client <|.. lcl_git_client_double : implements
    zcl_ado_cts_promoter <|-- lcl_promoter_double : overrides DB & STMS hooks
    zcl_ado_cts_unit_tests ..> lcl_git_client_double : injects into BAdI & Promoter
    zcl_ado_cts_unit_tests ..> lcl_promoter_double : verifies STMS invocation
    zcl_ado_cts_unit_tests ..> zcl_ado_cts_diff_utils : unit tests
    zcl_ado_cts_unit_tests ..> zcl_im_ado_cts_release : unit tests
```

## SE24 Test Methods Coverage Matrix

| Test Method | Target Object(s) | Scenario Verified |
| :--- | :--- | :--- |
| `TEST_LINE_DIFF_AND_JSON` | `ZCL_ADO_CTS_DIFF_UTILS` | LCS diff counts (`+2/-1`), unified patch & camelCase JSON |
| `TEST_GIT_PUSH_RECONCILES_PATHS` | `ZCL_ADO_CTS_DIFF_UTILS` | Reconciles `edit` vs `add` against existing branch files + JSON manifests |
| `TEST_BADI_AUTO_CREATES_REPO_PR` | `ZCL_IM_ADO_CTS_RELEASE` | Auto-creates repo, pushes `cr/<trkorr>`, creates PR & populates `ZADO_CR_PR_MAP` |
| `TEST_PROMOTE_AFTER_PR_MERGED` | `ZCL_ADO_CTS_PROMOTER` | Verifies `status = 'completed'` PR & invokes STMS (`RC = 0`, `IMPORTED`) |
| `TEST_PROMOTE_REJECTS_OPEN_PR` | `ZCL_ADO_CTS_PROMOTER` | Blocks unmerged PR (`active`) with HTTP `412 PR_NOT_COMPLETED` before STMS |
| `TEST_PROMOTE_IDEMPOTENT_RETRY` | `ZCL_ADO_CTS_PROMOTER` | Skips duplicate STMS import when CR is already `IMPORTED` |
