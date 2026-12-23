# SAP CTS ↔ Azure DevOps Git Sync & Automated Promotion (Modern ABAP)

A clean, modern ABAP (7.50+) implementation connecting **SAP Change and Transport System (CTS)** with **Azure DevOps Git** and **CI/CD Pipelines**:

1. **Diff & JSON Utilities (`ZCL_ADO_CTS_DIFF_UTILS`)** — Extracts objects and version deltas (`VRSD`) from a Change Request, computes structured unified diffs, serializes payloads to JSON via `/ui2/cl_json`, resolves SAP projects, and manages CR ↔ PR correlation.
2. **Release BAdI (`ZCL_IM_ADO_CTS_RELEASE`)** — Implements `IF_EX_CTS_EXPORT_FEEDBACK~FEEDBACK_AFTER_EXPORT` to resolve the SAP Project on CR release, auto-create & bootstrap the project's Azure DevOps Git repo if missing, push sources + diff manifest to `refs/heads/cr/<trkorr>`, open a Pull Request to `main`, and bind the PR back to the CR.
3. **Gateway OData Promotion Service (`ZADO_CTS_PROMOTE_SRV`)** — Exposes an SAP Gateway OData V2 service (`ZCL_ZADO_CTS_MPC_EXT` / `ZCL_ZADO_CTS_DPC_EXT`) and `ZCL_ADO_CTS_PROMOTER` so an Azure DevOps pipeline can trigger automated DEV → TEST import via STMS after PR completion—with server-side PR status verification against Azure DevOps.

---

## Architecture Overview

```mermaid
flowchart LR
    subgraph SAP_DEV["SAP DEV System"]
        SE09["SE09 / SE10 Release"]
        BADI["ZCL_IM_ADO_CTS_RELEASE\n(BAdI CTS_EXPORT_FEEDBACK)"]
        DIFF["ZCL_ADO_CTS_DIFF_UTILS"]
        CLIENT["ZCL_ADO_GIT_CLIENT\n(SM59: ZADO_REST_API)"]
        DB[("ZADO_CR_PR_MAP\nZADO_PROJ_CFG")]
        GW["Gateway Service\nZADO_CTS_PROMOTE_SRV"]
        PROMO["ZCL_ADO_CTS_PROMOTER"]
    end

    subgraph ADO["Azure DevOps"]
        GIT["ADO Git Repo\n(1 per SAP Project)"]
        PR["Pull Request\ncr/<TRKORR> -> main"]
        PIPE["Azure Pipeline"]
    end

    subgraph SAP_TEST["SAP TEST System"]
        TMS["STMS Import Buffer"]
    end

    SE09 --> BADI
    BADI --> DIFF
    BADI --> CLIENT
    BADI --> DB
    CLIENT -->|"REST API v7.1"| GIT
    GIT --> PR
    PR -->|"On Merge"| PIPE
    PIPE -->|"HTTPS POST + CSRF"| GW
    GW --> PROMO
    PROMO --> DB
    PROMO -->|"Verify PR Merged"| CLIENT
    PROMO -->|"TMS_MGR_IMPORT_TR_REQUEST"| TMS
```

See [docs/architecture-plan.md](docs/architecture-plan.md) for the complete sequence diagram, state machine, and SAP configuration checklist (`SM59`, `SE19`, `SEGW`, `/IWFND/MAINT_SERVICE`), and [docs/diagrams/README.md](docs/diagrams/README.md) for per-class **SE24** and **SEGW** diagrams.

---

## Repository Layout

```text
├── docs/
│   ├── architecture-plan.md             # Full plan, diagrams, and SAP setup guide
│   └── diagrams/                        # Per-class SE24 & SEGW Mermaid diagrams + tables
├── pipelines/
│   └── azure-pipelines-promote.yml      # Azure DevOps pipeline calling Gateway after PR merge
└── src/
    ├── ddic/
    │   ├── domains/                     # 15 SE11 domains (zd_ado_*)
    │   ├── data_elements/               # 15 SE11 data elements (zde_ado_*)
    │   ├── structures/                  # 27 SE11 structures (zts_ado_*)
    │   ├── table_types/                 # 11 SE11 table types (ztt_ado_*)
    │   └── tables/
    │       ├── zado_cr_pr_map.tabl.abap # Transparent table: CR <-> PR mapping & import audit
    │       └── zado_proj_cfg.tabl.abap  # Transparent table: SAP Project -> ADO & TEST config
    ├── core/
    │   ├── zif_ado_cts_constants.intf.abap # Global constants (zero local TYPES)
    │   ├── zif_ado_git_client.intf.abap    # ADO Git HTTP client interface (for DI & mocking)
    │   ├── zcx_ado_cts_error.clas.abap     # Class-based exception
    │   ├── zcl_ado_cts_diff_utils.clas.abap # Step 1: Diff engine, JSON serialization & helpers
    │   └── zcl_ado_git_client.clas.abap    # Azure DevOps Git REST API v7.1 HTTP client
    ├── badi/
    │   └── zcl_im_ado_cts_release.clas.abap # Steps 2 & 4: BAdI CTS_EXPORT_FEEDBACK impl
    ├── gateway/
    │   ├── zcl_ado_cts_promoter.clas.abap   # Step 3 core: PR verification & STMS import
    │   ├── zcl_zado_cts_mpc_ext.clas.abap   # Step 3 GW: OData V2 Model Provider
    │   └── zcl_zado_cts_dpc_ext.clas.abap   # Step 3 GW: OData V2 Data Provider
    └── tests/
        └── zcl_ado_cts_unit_tests.clas.abap # ABAP Unit tests with test doubles
```

## Quick Setup Summary

1. **SE11 DDIC Objects (`SE11` / ADT)**: Create domains (`zd_ado_*`), data elements (`zde_ado_*`), structures (`zts_ado_*`), table types (`ztt_ado_*`), and client-independent tables `ZADO_PROJ_CFG` and `ZADO_CR_PR_MAP` (plus secondary index `PR1` on `ADO_REPO_ID, ADO_PR_ID`). Client-independence ensures `CTS_EXPORT_FEEDBACK` (`RDDFDBCK` in client `000`) and the Gateway service share the same config and mappings.
2. **RFC Destination (`SM59`)**: Create Type `G` destination `ZADO_REST_API` targeting `dev.azure.com` with path prefix `/<your-organization>`, SSL active (`ANONYM` or dedicated client PSE), and Basic Auth (PAT) or OAuth 2.0.
3. **Project Config (`SM30` / Table Maintenance)**: Insert a fallback entry `*` in `ZADO_PROJ_CFG` (or explicit rows per SAP Project) with your ADO Project, `AUTO_CREATE_REPO = 'X'`, `AUTO_CREATE_PR = 'X'`, and TEST `TARGET_SYS` / `TARGET_CLIENT`.
4. **BAdI Activation (`SE19`)**: Create classic/kernel BAdI implementation for `CTS_EXPORT_FEEDBACK` pointing to `ZCL_IM_ADO_CTS_RELEASE`.
5. **Gateway Service (`SEGW` & `/IWFND/MAINT_SERVICE`)**: Register `ZADO_CTS_PROMOTE_SRV` using `ZCL_ZADO_CTS_MPC_EXT` and `ZCL_ZADO_CTS_DPC_EXT`, and assign an authorization role granting `S_TRANSPRT` and `S_CTS_ADMI` to the pipeline technical user.
6. **Azure Pipeline**: Configure `pipelines/azure-pipelines-promote.yml` with your SAP Gateway URL and service credentials in an Azure DevOps secret variable group.
