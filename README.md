# SAP CTS ↔ Azure DevOps Git Sync & Automated Promotion (Modern ABAP)

A clean, modern ABAP (7.50+) implementation connecting **SAP Change and Transport System (CTS)** with **Azure DevOps Git** and **CI/CD Pipelines**:

1. **Diff & JSON Utilities (`ZCL_ADO_CTS_DIFF_UTILS`)** — Scoped strictly to **code-related Workbench CRs (`TRFUNCTION = 'K'`)**: extracts code objects (`CLAS`, `INTF`, `PROG`, `FUGR`, `FUNC`, `DDLS`, `BDEF`, `ENHO`, etc.) and version deltas (`VRSD`), computes structured unified diffs, evaluates ADO PR reviewer approval votes, serializes payloads via `/ui2/cl_json`, and manages CR ↔ PR correlation.
2. **Task-Release Push BAdI (`ZCL_IM_ADO_CTS_RELEASE`)** — Implements `IF_EX_CTS_REQUEST_CHECK~CHECK_BEFORE_RELEASE` for **code-related Workbench tasks (`S`/`R`/`X`) only**: resolves the parent Workbench CR (`K`) & SAP Project, auto-creates & bootstraps the project's ADO Git repo if missing, pushes the task's code + diff manifest to the **per-CR branch** `refs/heads/cr/<parent_cr>` (appending commits if an earlier task already created the branch), opens a Pull Request to `main` (or reuses the active PR for that CR), and links PR ↔ parent CR in `ZADO_CR_PR_MAP`.
3. **CR-Release & Upload PR Approval Guard (`ZCL_IM_ADO_PR_GUARD`)** — Implements `IF_EX_CTS_REQUEST_CHECK~CHECK_BEFORE_RELEASE` (blocks releasing the **Workbench CR (`K`) itself** in SE09/SE10 until its linked ADO Pull Request is approved) and `ZIF_BADI_ADO_IMPORT_GUARD` (defense-in-depth STMS pre-import guard), skipping tasks, Customizing `'W'` CRs, and non-code CRs.
4. **Gateway OData Promotion Service (`ZADO_CTS_PROMOTE_SRV`)** — Exposes an SAP Gateway OData V2 service (`ZCL_ZADO_CTS_MPC_EXT` / `ZCL_ZADO_CTS_DPC_EXT`) and `ZCL_ADO_CTS_PROMOTER` so an Azure DevOps pipeline can trigger automated DEV → TEST import via STMS after PR approval & merge.

---

## Architecture Overview

```mermaid
flowchart LR
    subgraph SAP_DEV["SAP DEV System"]
        SE09_TASK["SE09 / SE10\nRelease Task (S/R/X)"]
        SE09_CR["SE09 / SE10\nRelease CR (K)"]
        BADI["ZCL_IM_ADO_CTS_RELEASE\n(BAdI CTS_REQUEST_CHECK)"]
        GUARD["ZCL_IM_ADO_PR_GUARD\n(BAdI CTS_REQUEST_CHECK +\nZBADI_ADO_IMPORT_GUARD)"]
        DIFF["ZCL_ADO_CTS_DIFF_UTILS"]
        CLIENT["ZCL_ADO_GIT_CLIENT\n(SM59: ZADO_REST_API)"]
        DB[("ZADO_CR_PR_MAP\nZADO_PROJ_CFG")]
        GW["Gateway Service\nZADO_CTS_PROMOTE_SRV"]
        PROMO["ZCL_ADO_CTS_PROMOTER"]
    end

    subgraph ADO["Azure DevOps"]
        GIT["ADO Git Repo\n(1 per SAP Project)"]
        PR["Pull Request\ncr/<PARENT_CR> -> main"]
        PIPE["Azure Pipeline"]
    end

    subgraph SAP_TEST["SAP TEST System"]
        TMS["STMS Import Buffer"]
    end

    SE09_TASK --> BADI
    BADI --> DIFF
    BADI --> CLIENT
    BADI --> DB
    CLIENT -->|"REST API v7.1"| GIT
    GIT --> PR
    SE09_CR --> GUARD
    GUARD -->|"Verify PR Approved"| CLIENT
    GUARD --> DB
    PR -->|"On Merge"| PIPE
    PIPE -->|"HTTPS POST + CSRF"| GW
    GW --> PROMO
    PROMO --> DB
    PROMO -->|"Verify PR Merged"| CLIENT
    PROMO -->|"TMS_MGR_IMPORT_TR_REQUEST"| TMS
```

See [docs/architecture-plan.md](docs/architecture-plan.md) for the complete sequence diagram, state machine, and SAP configuration checklist (`SM59`, `SE19`, `SEGW`, `/IWFND/MAINT_SERVICE`), and [docs/diagrams/README.md](docs/diagrams/README.md) for per-class **SE24** and **SEGW** diagrams.

---

## Interactive SAP SE24 / SE11 / SEGW Viewer (Read-Only)

Open [`viewer/se24-viewer.html`](viewer/se24-viewer.html) in any browser (100% offline, included in the downloadable ZIP bundle) to inspect every class and interface just like **SAP GUI `SE24` (Display Mode)**:

- **All SE24 Tabs**: *Properties, Interfaces, Friends, Attributes, Methods, Events, Types, Aliases*
- **Click any Method** to open the syntax-highlighted ABAP Method Editor with an expandable **Signature** table, **Prev / Next Method**, **Copy ABAP**, and **Back (`F3` / `Esc`)**
- **Form-Based / Source Code-Based** toggle + **Public / Protected / Private Section** and **Local Defs / Imps (`CCDEF`/`CCIMP`)** views
- **SAP Forward Navigation**: Click any `ZTS_*`, `ZTT_*`, `ZDE_*`, `ZD_*`, `ZADO_*`, `ZIF_*`, or `ZCL_*` identifier inside attributes, signatures, or ABAP code to jump straight into **SE11** or **SE24** — plus a built-in **SEGW** tree for `ZADO_CTS_PROMOTE_SRV`
- Regenerate anytime after code changes: `python3 scripts/render-se24-viewer.py`

---

## User-Friendly Download & VS Code ADT Compatibility

This repository is structured for **VS Code ABAP Remote Filesystem / ADT (`murbani.vscode-abap-remote-fs`)** and **abapGit** (`.abapgit.xml`, `*.clas.abap`/`*.clas.xml`, `*.clas.locals_def/imp.abap`, `*.intf.abap`/`*.intf.xml`, `*.doma.xml`, `*.dtel.xml`, `*.tabl.asdbtab`/`*.tabl.xml`, `*.stru.asstruc`, `*.ttyp.xml`), with every **SE24/SEGW diagram co-located right next to its ABAP files**:

1. **One-Click Download (GitHub Release ZIP)**: Open **Releases → Latest** and download `abap-ado-transport-sync.zip` — extracts a clean folder matching the exact Git structure with every diagram sitting next to its class and ABAP files.
2. **Direct Import into SAP via `abapGit`**: Clone this repo directly in transaction `ZABAPGIT` (`.abapgit.xml` automatically imports `/src/` and ignores `*.md` diagram files).
3. **Open in VS Code with ADT**: Open the extracted folder in VS Code and accept the recommended extensions (`ABAP Remote Filesystem`, `abaplint`, `Markdown Preview Mermaid Support`).
4. **Build a Local Bundle Anytime**:
   - macOS / Linux: `./scripts/download-bundle.sh`
   - Windows (PowerShell): `.\scripts\download-bundle.ps1`

---

## Repository Layout (Co-Located Sources + Diagrams)

```text
├── .abapgit.xml                             # abapGit manifest (/src/, ignores *.md)
├── .vscode/                                 # VS Code ADT extension & file associations
├── .github/workflows/release-bundle.yml     # Automated downloadable ZIP release workflow
├── docs/
│   ├── architecture-plan.md                 # End-to-end plan, sequence & state diagrams
│   └── diagrams/README.md                   # Master SE24/SEGW overview linking into src/
├── pipelines/
│   └── azure-pipelines-promote.yml          # Azure DevOps pipeline calling Gateway after PR merge
├── scripts/
│   ├── build-se24-viewer.py                 # Parses ABAP & SE11 XML sources into JSON model
│   ├── render-se24-viewer.py                # Generates offline viewer/se24-viewer.html
│   ├── download-bundle.sh                   # Build downloadable directory + ZIP (macOS/Linux)
│   └── download-bundle.ps1                  # Build downloadable directory + ZIP (Windows)
├── viewer/
│   └── se24-viewer.html                     # Interactive offline SE24 / SE11 / SEGW viewer
└── src/
    ├── ddic/
    │   ├── README.md                        # SE11 DDIC ER & object hierarchy diagram
    │   ├── domains/                         # 15 SE11 domains (zd_ado_*.doma.xml)
    │   ├── data_elements/                   # 15 SE11 data elements (zde_ado_*.dtel.xml)
    │   ├── structures/                      # 27 SE11 structures (zts_ado_*.stru.asstruc + .tabl.xml)
    │   ├── table_types/                     # 11 SE11 table types (ztt_ado_*.ttyp.xml)
    │   └── tables/                          # Transparent tables (zado_*.tabl.asdbtab + .tabl.xml)
    ├── core/
    │   ├── zif_ado_cts_constants.{intf.abap,intf.xml,md}
    │   ├── zif_ado_git_client.{intf.abap,intf.xml,md}
    │   ├── zcx_ado_cts_error.{clas.abap,clas.xml,md}
    │   ├── zcl_ado_cts_diff_utils.{clas.abap,clas.xml,md}
    │   └── zcl_ado_git_client.{clas.abap,clas.xml,md}
    ├── badi/
    │   ├── zcl_im_ado_cts_release.{clas.abap,clas.xml,md}
    │   ├── zif_badi_ado_import_guard.{intf.abap,intf.xml,md}
    │   └── zcl_im_ado_pr_guard.{clas.abap,clas.xml,md}
    ├── gateway/
    │   ├── zcl_ado_cts_promoter.{clas.abap,clas.xml,md}
    │   ├── zcl_zado_cts_mpc_ext.{clas.abap,clas.xml,md}
    │   └── zcl_zado_cts_dpc_ext.{clas.abap,clas.xml,md}
    └── tests/
        └── zcl_ado_cts_unit_tests.{clas.abap,clas.locals_def.abap,clas.locals_imp.abap,clas.xml,md}
```

## Quick Setup Summary

1. **SE11 DDIC Objects (`SE11` / ADT)**: Create domains (`zd_ado_*`), data elements (`zde_ado_*`), structures (`zts_ado_*`), table types (`ztt_ado_*`), and client-independent tables `ZADO_PROJ_CFG` and `ZADO_CR_PR_MAP` (plus secondary index `PR1` on `ADO_REPO_ID, ADO_PR_ID`). Client-independence ensures `CTS_EXPORT_FEEDBACK` (`RDDFDBCK` in client `000`) and the Gateway service share the same config and mappings.
2. **RFC Destination (`SM59`)**: Create Type `G` destination `ZADO_REST_API` targeting `dev.azure.com` with path prefix `/<your-organization>`, SSL active (`ANONYM` or dedicated client PSE), and Basic Auth (PAT) or OAuth 2.0.
3. **Project Config (`SM30` / Table Maintenance)**: Insert a fallback entry `*` in `ZADO_PROJ_CFG` (or explicit rows per SAP Project) with your ADO Project, `AUTO_CREATE_REPO = 'X'`, `AUTO_CREATE_PR = 'X'`, and TEST `TARGET_SYS` / `TARGET_CLIENT`.
4. **BAdI Activation (`SE19`)**: Activate two `CTS_REQUEST_CHECK` implementations — `ZCL_IM_ADO_CTS_RELEASE` (triggers on code Workbench **task** release to push to `cr/<parent_cr>` and open/update the PR) and `ZCL_IM_ADO_PR_GUARD` (triggers on code Workbench **CR** release to verify PR approval before releasing) — plus `ZBADI_ADO_IMPORT_GUARD` for STMS pre-import defense-in-depth.
5. **Gateway Service (`SEGW` & `/IWFND/MAINT_SERVICE`)**: Register `ZADO_CTS_PROMOTE_SRV` using `ZCL_ZADO_CTS_MPC_EXT` and `ZCL_ZADO_CTS_DPC_EXT`, and assign an authorization role granting `S_TRANSPRT` and `S_CTS_ADMI` to the pipeline technical user.
6. **Azure Pipeline**: Configure `pipelines/azure-pipelines-promote.yml` with your SAP Gateway URL and service credentials in an Azure DevOps secret variable group.
