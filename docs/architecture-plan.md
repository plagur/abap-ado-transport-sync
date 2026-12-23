# Architecture Plan & Design Documentation

## 1. Goals & Requirements Mapping

| # | Requirement | ABAP Implementation |
| :- | :--- | :--- |
| **1** | Class for getting diffs to pass to a JSON serializer and shared utilities | `ZCL_ADO_CTS_DIFF_UTILS` + `ZIF_ADO_CTS_CONSTANTS` + SE11 `ZTS_*`/`ZDE_*`/`ZD_*` + `ZCX_ADO_CTS_ERROR` |
| **2** | BAdI implementation to push to Azure DevOps Git on CR release; directly connected to an SAP Project; creates repo if missing | `ZCL_IM_ADO_CTS_RELEASE` (`IF_EX_CTS_EXPORT_FEEDBACK`) + `ZCL_ADO_GIT_CLIENT` + `ZADO_PROJ_CFG` |
| **3** | Gateway method/entity called from a pipeline to automatically upload (import) CR from DEV to TEST after a Pull Request | `ZCL_ZADO_CTS_MPC_EXT` + `ZCL_ZADO_CTS_DPC_EXT` (`ZADO_CTS_PROMOTE_SRV`) + `ZCL_ADO_CTS_PROMOTER` |
| **4** | Create a Pull Request when pushing to Git and connect it to the CR for Step 3 | `ZCL_IM_ADO_CTS_RELEASE` -> `ZCL_ADO_GIT_CLIENT->create_pull_request` -> `ZCL_ADO_CTS_DIFF_UTILS->save_cr_pr_link` (`ZADO_CR_PR_MAP` + `E070A` attribute `ZADO_PR_ID`) |

---

## 2. End-to-End Sequence Diagram

```mermaid
sequenceDiagram
    autonumber
    actor Dev as ABAP Developer
    participant CTS as SAP CTS (SE09)
    participant BAdI as ZCL_IM_ADO_CTS_RELEASE
    participant Diff as ZCL_ADO_CTS_DIFF_UTILS
    participant ADO as Azure DevOps REST v7.1
    participant DB as ZADO_CR_PR_MAP
    participant Pipe as Azure Pipeline
    participant GW as ZCL_ZADO_CTS_DPC_EXT
    participant Promo as ZCL_ADO_CTS_PROMOTER
    participant TMS as SAP STMS (TEST)

    Dev->>CTS: Release CR (DEVK900123)
    CTS->>CTS: Export CR objects
    CTS->>BAdI: FEEDBACK_AFTER_EXPORT(it_requests)
    BAdI->>Diff: resolve_sap_project + build_transport_diff
    Diff-->>BAdI: Diff bundle & JSON payload
    BAdI->>ADO: GET /git/repositories/{repoName}
    alt Repo Not Found (404)
        BAdI->>ADO: POST /git/repositories
        BAdI->>ADO: POST /pushes (Initialize main branch)
    end
    BAdI->>ADO: GET /refs?filter=heads/main
    BAdI->>ADO: POST /pushes (Branch cr/devk900123 + source files + diff.json)
    BAdI->>ADO: POST /pullrequests (cr/devk900123 -> main)
    ADO-->>BAdI: PR #42 & Web URL
    BAdI->>DB: Upsert ZADO_CR_PR_MAP + Write ZADO_PR_ID CR attribute

    Dev->>ADO: Review, Approve & Complete PR #42
    ADO->>Pipe: Trigger on merge to main
    Pipe->>GW: GET $metadata (x-csrf-token: Fetch)
    GW-->>Pipe: x-csrf-token + SAP Session Cookies
    Pipe->>GW: POST PromoteByPullRequest(PullRequestId=42, RepositoryId=...)
    GW->>Promo: promote_by_pull_request(...)
    Promo->>DB: SELECT ZADO_CR_PR_MAP BY (ADO_REPO_ID, ADO_PR_ID)
    Promo->>ADO: GET /pullrequests/42
    ADO-->>Promo: status = completed
    Promo->>TMS: TMS_MGR_FORWARD_TR_REQUEST + TMS_MGR_IMPORT_TR_REQUEST
    TMS-->>Promo: Return Code (0/4)
    Promo->>DB: Update IMPORT_STATUS = IMPORTED, RC, IMPORTED_AT
    GW-->>Pipe: HTTP 200 OK (PromotionResult)
```

---

## 3. Data Model Diagram

```mermaid
erDiagram
    ZADO_PROJ_CFG {
        trkorr_p sap_project PK
        abap_boolean active
        rfcdest rfc_destination
        char ado_project
        char ado_repo_name
        char default_branch
        abap_boolean auto_create_repo
        abap_boolean auto_create_pr
        tmssysnam target_sys
        mandt target_client
        tmsdomnam target_domain
        abap_boolean fail_on_error
    }

    ZADO_CR_PR_MAP {
        trkorr trkorr PK
        trkorr_p sap_project FK
        char ado_project
        char ado_repo_id
        char ado_repo_name
        char ado_branch
        char ado_commit_id
        int4 ado_pr_id
        char ado_pr_url
        char pr_status
        char import_status
        int4 import_rc
        tmssysnam target_sys
        mandt target_client
        timestampl created_at
        timestampl imported_at
    }

    ZADO_PROJ_CFG ||--o{ ZADO_CR_PR_MAP : "configures"
```

---

## 4. Lifecycle State Machine

```mermaid
stateDiagram-v2
    [*] --> ReleasedInDev
    ReleasedInDev --> RepoReady: Ensure ADO Repo (Create + Bootstrap if missing)
    RepoReady --> BranchPushed: Push Object Sources + manifest.json + diff.json
    BranchPushed --> PROpen: Create PR & Persist ZADO_CR_PR_MAP
    PROpen --> PRCompleted: Reviewer Approves & Merges PR
    PROpen --> PRAbandoned: Reviewer Abandons PR
    PRCompleted --> VerifiedBySAP: Gateway Verifies PR Status via ADO API
    VerifiedBySAP --> ImportedToTest: STMS Import RC <= 4
    VerifiedBySAP --> ImportFailed: STMS Import RC >= 8
    ImportFailed --> VerifiedBySAP: Manual Fix / Re-run Pipeline
    ImportedToTest --> [*]
```

---

## 5. Design Decisions

1. **Strict ABAP Coding Standards & Modernization (7.54+)**:
   - **SE11 DDIC Naming**: Domains `zd_*`, data elements `zde_*`, structures `zts_*`, table types `ztt_*`.
   - **Local Naming**: `lo_` (objects), `lt_` (internal tables), `ls_` (structures), `lv_` (variables).
   - **No Legacy Constructs**: Zero `TYPE-POOLS`, `FORM`/`PERFORM`, `MODULE`, or local `TYPES:` declarations; uses inline `DATA(...)`, `VALUE #`, `CORRESPONDING #`, `NEW #`, `REDUCE #`, `COND #`, `SWITCH #`, `RAISE EXCEPTION NEW`, functional regex `replace(...)`, and modern Open SQL (`@hostvar`).
2. **Pure-ABAP LCS Line Diff + Version DB (`VRSD`)**: Object sources are read from the active repository and compared against the previous version retrieved via `SVRS_GET_VERSION_DIRECTORY_46` / `SVRS_GET_REPS_FROM_OBJECT`. A self-contained LCS line-diff algorithm builds structured hunks and unified diffs that serialize cleanly with `/ui2/cl_json=>serialize( pretty_name = /ui2/cl_json=>pretty_mode-camel_case )`.
3. **1:1 SAP Project → ADO Git Repository Mapping**:
   - First inspects the CR's CTS Project attribute (`E070A-ATTRIBUTE = 'SAP_CTS_PROJECT'`).
   - Falls back to the primary package (`TADIR-DEVCLASS` / root package in `TDEVC`) if no CTS Project is assigned.
   - Looks up `ZADO_PROJ_CFG` (with `*` wildcard fallback), sanitizes the repository name, and auto-creates + initializes `refs/heads/main` with `README.md` and `.sapproject.json` when the repository does not yet exist.
4. **Zero-Trust Pipeline Promotion**:
   - The Gateway service accepts `PullRequestId` and `RepositoryId` (plus optional `Trkorr`, `TargetSystem`, `TargetClient`, `DryRun`, `ForceImport`).
   - It looks up the CR in `ZADO_CR_PR_MAP`, verifies `Trkorr` matches (if supplied), and calls Azure DevOps `GET /pullrequests/{id}` to confirm `status = 'completed'` before calling `TMS_MGR_FORWARD_TR_REQUEST` and `TMS_MGR_IMPORT_TR_REQUEST`.
