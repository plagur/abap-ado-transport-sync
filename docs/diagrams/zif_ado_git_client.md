# SE24 Interface View: `ZIF_ADO_GIT_CLIENT`

Source: [zif_ado_git_client.intf.abap](../../src/core/zif_ado_git_client.intf.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zif_ado_git_client {
        <<interface>>
        +ensure_repository(iv_ado_project, iv_repo_name, iv_sap_project, iv_default_branch, iv_auto_create) zts_ado_repo
        +get_repository(iv_ado_project, iv_repo_name) zts_ado_repo
        +create_repository(iv_ado_project, iv_repo_name) zts_ado_repo
        +initialize_repository(iv_ado_project, iv_repo_id, iv_sap_project, iv_default_branch) zde_ado_commit_id
        +get_branch_object_id(iv_ado_project, iv_repo_id, iv_branch_name) zde_ado_commit_id
        +list_repo_paths(iv_ado_project, iv_repo_id, iv_branch_name) string_table
        +push_changes(iv_ado_project, iv_repo_id, is_push_req) zts_ado_push_resp
        +create_pull_request(iv_ado_project, iv_repo_id, is_pr_req) zts_ado_pr_resp
        +get_pull_request(iv_ado_project, iv_repo_id, iv_pr_id) zts_ado_pr_resp
    }

    class zcl_ado_git_client {
        <<Production Impl>>
    }

    class lcl_git_client_double {
        <<ABAP Unit Double>>
    }

    class zcx_ado_cts_error {
        <<exception>>
    }

    zif_ado_git_client <|.. zcl_ado_git_client : implements
    zif_ado_git_client <|.. lcl_git_client_double : implements
    zif_ado_git_client ..> zcx_ado_cts_error : raises
```

## SE24 Methods Tab

| Method | Level | Visibility | Returning | Exceptions | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `ENSURE_REPOSITORY` | Instance | Public | `ZTS_ADO_REPO` | `ZCX_ADO_CTS_ERROR` | Finds repo or creates & bootstraps `main` if missing |
| `GET_REPOSITORY` | Instance | Public | `ZTS_ADO_REPO` | `ZCX_ADO_CTS_ERROR` | Looks up repo by name (returns initial on HTTP 404) |
| `CREATE_REPOSITORY` | Instance | Public | `ZTS_ADO_REPO` | `ZCX_ADO_CTS_ERROR` | Creates a new ADO Git repo in the target project |
| `INITIALIZE_REPOSITORY` | Instance | Public | `ZDE_ADO_COMMIT_ID` | `ZCX_ADO_CTS_ERROR` | Creates initial commit (`README.md`, `.sapproject.json`) |
| `GET_BRANCH_OBJECT_ID` | Instance | Public | `ZDE_ADO_COMMIT_ID` | `ZCX_ADO_CTS_ERROR` | Reads current HEAD commit SHA of a branch |
| `LIST_REPO_PATHS` | Instance | Public | `STRING_TABLE` | `ZCX_ADO_CTS_ERROR` | Lists all paths on a branch for `add`/`edit` reconciliation |
| `PUSH_CHANGES` | Instance | Public | `ZTS_ADO_PUSH_RESP` | `ZCX_ADO_CTS_ERROR` | Pushes a new branch & commit bundle atomically |
| `CREATE_PULL_REQUEST` | Instance | Public | `ZTS_ADO_PR_RESP` | `ZCX_ADO_CTS_ERROR` | Opens a PR from CR branch to default branch |
| `GET_PULL_REQUEST` | Instance | Public | `ZTS_ADO_PR_RESP` | `ZCX_ADO_CTS_ERROR` | Reads PR status & target ref for Step 3 verification |
