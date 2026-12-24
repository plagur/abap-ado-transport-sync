# SE24 / SE19 BAdI Class View: `ZCL_IM_ADO_CTS_RELEASE`

Source: [zcl_im_ado_cts_release.clas.abap](zcl_im_ado_cts_release.clas.abap)

## SE24 Class Builder & SE19 BAdI Diagram

```mermaid
classDiagram
    class if_ex_cts_request_check {
        <<SAP Standard BAdI Interface>>
        +check_before_release(request, type, ...)
    }

    class zcl_im_ado_cts_release {
        <<SE19 BAdI Impl, create public>>
        #mo_diff_utils : REF TO zcl_ado_cts_diff_utils
        #mo_git_client : REF TO zif_ado_git_client
        +constructor(io_diff_utils, io_git_client)
        +if_ex_cts_request_check~check_before_release(request, type, ...)
        +sync_task_to_ado(iv_task_trkorr : trkorr) zado_cr_pr_map
        +sync_transport_to_ado(iv_trkorr : trkorr) zado_cr_pr_map
        +sync_diff_with_config(is_diff, is_config, iv_task_trkorr, iv_persist) zado_cr_pr_map
        +is_eligible_task_type(iv_trfunction : trfunction) zde_ado_flag
        #load_existing_cr_mapping(iv_trkorr : trkorr) zado_cr_pr_map
        -resolve_git_client(iv_rfc_dest : rfcdest) REF TO zif_ado_git_client
        -build_pr_web_url(is_repo : zts_ado_repo, iv_pr_id : zde_ado_pr_id) zde_ado_pr_url
        -log_sync_event(iv_trkorr, iv_msgty, iv_message)
    }

    class zcl_ado_cts_diff_utils {
        <<Collaborator>>
        +is_code_workbench_task()
        +resolve_parent_cr()
        +build_task_diff()
        +get_project_config()
        +build_git_push_payload()
        +build_pull_request_payload()
        +save_cr_pr_link()
    }

    class zif_ado_git_client {
        <<interface>>
        +ensure_repository()
        +get_branch_object_id()
        +list_repo_paths()
        +push_changes()
        +get_pull_request()
        +create_pull_request()
    }

    class SLG1_Application_Log {
        <<SAP Standard>>
        BAL_LOG_CREATE
        BAL_LOG_MSG_ADD_FREE_TEXT
        BAL_DB_SAVE
    }

    if_ex_cts_request_check <|.. zcl_im_ado_cts_release : implements (Task Release)
    zcl_im_ado_cts_release --> zcl_ado_cts_diff_utils : uses
    zcl_im_ado_cts_release --> zif_ado_git_client : uses
    zcl_im_ado_cts_release ..> SLG1_Application_Log : logs events (ZADO_CTS/RELEASE)
    zcl_im_ado_cts_release ..> zcx_ado_cts_error : handles / raises
```

## SE24 / SE19 Metadata & Methods Tab

| SE24 / SE19 Tab | Name | Level | Visibility | Description |
| :--- | :--- | :--- | :--- | :--- |
| **BAdI Definition** | `CTS_REQUEST_CHECK` | Enhancement | — | Triggered in SE09/SE10 when releasing a Workbench **task** (`S`/`R`/`X`) |
| **Interfaces** | `IF_EX_CTS_REQUEST_CHECK` | — | Public | BAdI interface implemented by `ZCL_IM_ADO_CTS_RELEASE` |
| **Attributes** | `MO_DIFF_UTILS` | Instance | Protected | Diff, payload & CR-PR persistence helper (DI-enabled) |
| **Attributes** | `MO_GIT_CLIENT` | Instance | Protected | Optional injected `ZIF_ADO_GIT_CLIENT` (for unit testing) |
| **Methods** | `CONSTRUCTOR` | Instance | Public | Supports constructor dependency injection |
| **Methods** | `CHECK_BEFORE_RELEASE` | Instance | Public | Fires on code-related Workbench tasks (`S`/`R`/`X`); skips CRs (`K`), Customizing (`W`/`Q`), and non-code tasks |
| **Methods** | `SYNC_TASK_TO_ADO` | Instance | Public | End-to-end task-release sync pushing to parent CR branch `cr/<parent_cr>` |
| **Methods** | `SYNC_TRANSPORT_TO_ADO` | Instance | Public | Optional manual full-CR sync entry point |
| **Methods** | `SYNC_DIFF_WITH_CONFIG` | Instance | Public | Creates or appends commits to `cr/<parent_cr>`, creates or reuses active PR, links PR ↔ parent CR |
| **Methods** | `IS_ELIGIBLE_TASK_TYPE` | Instance | Public | Accepts Workbench tasks (`S`, `R`, `X`) only |
| **Methods** | `LOAD_EXISTING_CR_MAPPING` | Instance | Protected | Checks existing CR ↔ PR link in `ZADO_CR_PR_MAP` (reused across multiple tasks) |
| **Methods** | `RESOLVE_GIT_CLIENT` | Instance | Private | Uses injected client or instantiates `ZCL_ADO_GIT_CLIENT` |
| **Methods** | `BUILD_PR_WEB_URL` | Instance | Private | Constructs browser URL to the Azure DevOps PR |
| **Methods** | `LOG_SYNC_EVENT` | Instance | Private | Persists audit entries to Application Log (`SLG1`) |
