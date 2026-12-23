# SE11 Data Dictionary (DDIC) Overview

All ABAP Dictionary objects in this package follow strict SE11 naming and VS Code ADT / abapGit formats:

| Folder | Prefix | Format | Count | Purpose |
| :--- | :--- | :--- | :-: | :--- |
| `domains/` | `zd_ado_*` | `.doma.xml` | 17 | Technical types, PR votes, lowercase flags & fixed values |
| `data_elements/` | `zde_ado_*` | `.dtel.xml` | 17 | Field semantics & labels bound to `zd_ado_*` |
| `structures/` | `zts_ado_*` | `.stru.asstruc` + `.tabl.xml` | 29 | Diff, ADO REST v7.1, PR reviewer/approval & Gateway structures |
| `table_types/` | `ztt_ado_*` | `.ttyp.xml` | 12 | Table types for nested structure components |
| `tables/` | `zado_*` | `.tabl.asdbtab` + `.tabl.xml` | 2 | Client-independent config & CR ↔ PR mapping |

## SE11 Entity-Relationship & Structure Hierarchy

```mermaid
erDiagram
    ZADO_PROJ_CFG {
        trkorr_p sap_project PK
        zde_ado_flag active
        rfcdest rfc_destination
        zde_ado_project ado_project
        zde_ado_repo_name ado_repo_name
        zde_ado_branch default_branch
        zde_ado_flag auto_create_repo
        zde_ado_flag auto_create_pr
        zde_ado_min_approvals min_approvals
        zde_ado_flag block_import_no_pr
        zde_ado_flag block_release_no_pr
        tmssysnam target_sys
        mandt target_client
        tmsdomnam target_domain
        zde_ado_flag fail_on_error
    }

    ZADO_CR_PR_MAP {
        trkorr trkorr PK
        trkorr_p sap_project FK
        zde_ado_project ado_project
        zde_ado_repo_id ado_repo_id
        zde_ado_repo_name ado_repo_name
        zde_ado_branch ado_branch
        zde_ado_commit_id ado_commit_id
        zde_ado_pr_id ado_pr_id
        zde_ado_pr_url ado_pr_url
        zde_ado_pr_status pr_status
        zde_ado_import_status import_status
        zde_ado_import_rc import_rc
        tmssysnam target_sys
        mandt target_client
        zde_ado_message last_message
    }

    ZADO_PROJ_CFG ||--o{ ZADO_CR_PR_MAP : "configures"
```

```mermaid
flowchart LR
    DOM["Domains (15)\nzd_ado_*.doma.xml"]
    DTEL["Data Elements (15)\nzde_ado_*.dtel.xml"]
    STRU["Structures (27)\nzts_ado_*.stru.asstruc\nzts_ado_*.tabl.xml"]
    TTYP["Table Types (11)\nztt_ado_*.ttyp.xml"]
    TABL["Transparent Tables (2)\nzado_*.tabl.asdbtab\nzado_*.tabl.xml"]

    DOM --> DTEL
    DTEL --> STRU
    DTEL --> TABL
    STRU --> TTYP
    TTYP --> STRU
```
