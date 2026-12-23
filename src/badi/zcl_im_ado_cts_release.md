# SE24 / SE19 BAdI Class View: `ZCL_IM_ADO_CTS_RELEASE`

Source: [zcl_im_ado_cts_release.clas.abap](zcl_im_ado_cts_release.clas.abap)

## SE24 Class Builder & SE19 BAdI Diagram

```mermaid
classDiagram
    class if_ex_cts_export_feedback {
        <<SAP Standard BAdI Interface>>
        +feedback_after_export(it_requests)
    }

    class zcl_im_ado_cts_release {
        <<SE19 BAdI Impl, final>>
        -mo_diff_utils : REF TO zcl_ado_cts_diff_utils
        -mo_git_client : REF TO zif_ado_git_client
        +constructor(io_diff_utils, io_git_client)
        +if_ex_cts_export_feedback~feedback_after_export(it_requests)
        +sync_transport_to_ado(iv_trkorr : trkorr) zado_cr_pr_map
        +sync_diff_with_config(is_diff, is_config, iv_persist) zado_cr_pr_map
        +is_eligible_request(is_request : cts_feedback_request) zde_ado_flag
        -resolve_git_client(iv_rfc_dest : rfcdest) REF TO zif_ado_git_client
        -build_pr_web_url(is_repo : zts_ado_repo, iv_pr_id : zde_ado_pr_id) zde_ado_pr_url
        -log_sync_event(iv_trkorr, iv_msgty, iv_message)
    }

    class zcl_ado_cts_diff_utils {
        <<Collaborator>>
        +resolve_sap_project()
        +get_project_config()
        +build_transport_diff()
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
        +create_pull_request()
    }

    class SLG1_Application_Log {
        <<SAP Standard>>
        BAL_LOG_CREATE
        BAL_LOG_MSG_ADD_FREE_TEXT
        BAL_DB_SAVE
    }

    if_ex_cts_export_feedback <|.. zcl_im_ado_cts_release : implements
    zcl_im_ado_cts_release --> zcl_ado_cts_diff_utils : uses
    zcl_im_ado_cts_release --> zif_ado_git_client : uses
    zcl_im_ado_cts_release ..> SLG1_Application_Log : logs events (ZADO_CTS/RELEASE)
    zcl_im_ado_cts_release ..> zcx_ado_cts_error : handles / raises
```

## SE24 / SE19 Metadata & Methods Tab

| SE24 / SE19 Tab | Name | Level | Visibility | Description |
| :--- | :--- | :--- | :--- | :--- |
| **BAdI Definition** | `CTS_EXPORT_FEEDBACK` | Enhancement | — | Triggered by `tp` / `RDDFDBCK` right after CR export |
| **Interfaces** | `IF_EX_CTS_EXPORT_FEEDBACK` | — | Public | BAdI interface implemented by `ZCL_IM_ADO_CTS_RELEASE` |
| **Attributes** | `MO_DIFF_UTILS` | Instance | Private | Diff, payload & CR-PR persistence helper (DI-enabled) |
| **Attributes** | `MO_GIT_CLIENT` | Instance | Private | Optional injected `ZIF_ADO_GIT_CLIENT` (for unit testing) |
| **Methods** | `CONSTRUCTOR` | Instance | Public | Supports constructor dependency injection |
| **Methods** | `FEEDBACK_AFTER_EXPORT` | Instance | Public | Filters code-related Workbench (`K`) CRs only with RC `<= 4` |
| **Methods** | `SYNC_TRANSPORT_TO_ADO` | Instance | Public | End-to-end sync entry point for a single `TRKORR` |
| **Methods** | `SYNC_DIFF_WITH_CONFIG` | Instance | Public | Testable orchestrator: repo ensure → push → PR → CR link |
| **Methods** | `IS_ELIGIBLE_REQUEST` | Instance | Public | Accepts top-level Workbench (`K`) CRs only; skips Customizing (`W`) and tasks |
| **Methods** | `RESOLVE_GIT_CLIENT` | Instance | Private | Uses injected client or instantiates `ZCL_ADO_GIT_CLIENT` |
| **Methods** | `BUILD_PR_WEB_URL` | Instance | Private | Constructs browser URL to the created Azure DevOps PR |
| **Methods** | `LOG_SYNC_EVENT` | Instance | Private | Persists audit entries to Application Log (`SLG1`) |
