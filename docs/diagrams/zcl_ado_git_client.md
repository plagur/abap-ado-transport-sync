# SE24 Class Builder View: `ZCL_ADO_GIT_CLIENT`

Source: [zcl_ado_git_client.clas.abap](../../src/core/zcl_ado_git_client.clas.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zif_ado_git_client {
        <<interface>>
        +ensure_repository(...) zts_ado_repo
        +get_repository(...) zts_ado_repo
        +create_repository(...) zts_ado_repo
        +initialize_repository(...) zde_ado_commit_id
        +get_branch_object_id(...) zde_ado_commit_id
        +list_repo_paths(...) string_table
        +push_changes(...) zts_ado_push_resp
        +create_pull_request(...) zts_ado_pr_resp
        +get_pull_request(...) zts_ado_pr_resp
    }

    class zcl_ado_git_client {
        <<final, create public>>
        -mv_rfc_dest : rfcdest
        -mv_api_version : string
        +constructor(iv_rfc_destination : rfcdest, iv_api_version : string)
        +zif_ado_git_client~ensure_repository(...) zts_ado_repo
        +zif_ado_git_client~get_repository(...) zts_ado_repo
        +zif_ado_git_client~create_repository(...) zts_ado_repo
        +zif_ado_git_client~initialize_repository(...) zde_ado_commit_id
        +zif_ado_git_client~get_branch_object_id(...) zde_ado_commit_id
        +zif_ado_git_client~list_repo_paths(...) string_table
        +zif_ado_git_client~push_changes(...) zts_ado_push_resp
        +zif_ado_git_client~create_pull_request(...) zts_ado_pr_resp
        +zif_ado_git_client~get_pull_request(...) zts_ado_pr_resp
        -send_request(iv_method, iv_uri, iv_body, iv_allow_not_found) zts_ado_http_resp
        -escape_segment(iv_segment : clike) string
    }

    class cl_http_client {
        <<SAP ICM / SM59>>
        +create_by_destination()$
    }

    class zcl_ado_cts_diff_utils {
        <<JSON Utility>>
        +serialize_to_json()$
        +deserialize_from_json()$
    }

    zif_ado_git_client <|.. zcl_ado_git_client : implements
    zcl_ado_git_client ..> cl_http_client : SM59 Type G HTTP calls
    zcl_ado_git_client ..> zcl_ado_cts_diff_utils : JSON encode/decode
    zcl_ado_git_client ..> zcx_ado_cts_error : raises on HTTP errors
```

## SE24 Properties, Attributes & Methods Tab

| SE24 Tab | Name | Level | Visibility | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Interfaces** | `ZIF_ADO_GIT_CLIENT` | — | Public | Contract for Azure DevOps Git REST v7.1 operations |
| **Attributes** | `MV_RFC_DEST` (`RFCDEST`) | Instance | Private | `SM59` Type G destination (holds host, org path & PAT/OAuth) |
| **Attributes** | `MV_API_VERSION` (`STRING`) | Instance | Private | Azure DevOps REST API version (default `7.1`) |
| **SE11 Structures** | `ZTS_ADO_HTTP_RESP`, `ZTS_ADO_SAP_PROJ_META` | DDIC | Public | HTTP envelope & repo bootstrap metadata (zero local types) |
| **Methods** | `CONSTRUCTOR` | Instance | Public | Binds client to an `SM59` destination and API version |
| **Methods** | `ZIF_ADO_GIT_CLIENT~*` (9 methods) | Instance | Public | Implements repo provisioning, refs, items, push & PR APIs |
| **Methods** | `SEND_REQUEST` | Instance | Private | Executes HTTP request, parses ADO errors & closes ICM client |
| **Methods** | `ESCAPE_SEGMENT` | Instance | Private | URL-encodes project, repo & branch path segments |
