# SE24 Interface View: `ZIF_ADO_CTS_CONSTANTS`

Source: [zif_ado_cts_constants.intf.abap](../../src/core/zif_ado_cts_constants.intf.abap)

> **Standard Compliance**: All structured types, data elements, and domains live in **SE11 DDIC** (`zts_*`, `ztt_*`, `zde_*`, `zd_*`). This interface defines global constants only (zero local `TYPES`).

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zif_ado_cts_constants {
        <<interface>>
        +gc_api_version : string = '7.1'$
        +gc_zero_oid : zde_ado_commit_id = '0000...0000'$
        +gc_default_branch : zde_ado_branch = 'main'$
        +gc_attr_cts_project : trattr = 'SAP_CTS_PROJECT'$
        +gc_attr_ado_pr_id : trattr = 'ZADO_PR_ID'$
        +gc_attr_ado_pr_url : trattr = 'ZADO_PR_URL'$
        +gc_wildcard_project : trkorr_p = '*'$
        +gc_max_lcs_lines : i = 1500$
        +gc_change_type : struct (add | edit | delete)$
        +gc_pr_status : struct (active | completed | abandoned)$
        +gc_import_status : struct (PENDING | VERIFIED | IMPORTED | FAILED | SKIPPED)$
    }

    class SE11_DDIC_Objects {
        <<SE11 Dictionary>>
        Domains: zd_ado_* (15)
        Data Elements: zde_ado_* (15)
        Structures: zts_ado_* (27)
        Table Types: ztt_ado_* (11)
        Tables: zado_proj_cfg, zado_cr_pr_map
    }

    zif_ado_cts_constants ..> SE11_DDIC_Objects : typed with zde_ado_*
```

## SE24 Attributes Tab

| Constant | Visibility | SE11 Data Element | Value |
| :--- | :--- | :--- | :--- |
| `GC_API_VERSION` | Public Constant | `STRING` | `'7.1'` |
| `GC_ZERO_OID` | Public Constant | `ZDE_ADO_COMMIT_ID` | `'0000...0000'` |
| `GC_DEFAULT_BRANCH` | Public Constant | `ZDE_ADO_BRANCH` | `'main'` |
| `GC_ATTR_CTS_PROJECT` | Public Constant | `TRATTR` | `'SAP_CTS_PROJECT'` |
| `GC_ATTR_ADO_PR_ID` | Public Constant | `TRATTR` | `'ZADO_PR_ID'` |
| `GC_ATTR_ADO_PR_URL` | Public Constant | `TRATTR` | `'ZADO_PR_URL'` |
| `GC_WILDCARD_PROJECT` | Public Constant | `TRKORR_P` | `'*'` |
| `GC_MAX_LCS_LINES` | Public Constant | `I` | `1500` |
| `GC_CHANGE_TYPE-*` | Public Constant | `ZDE_ADO_CHANGE_TYPE` | `add`, `edit`, `delete` |
| `GC_PR_STATUS-*` | Public Constant | `ZDE_ADO_PR_STATUS` | `active`, `completed`, `abandoned` |
| `GC_IMPORT_STATUS-*` | Public Constant | `ZDE_ADO_IMPORT_STATUS` | `PENDING`, `VERIFIED`, `IMPORTED`, `FAILED`, `SKIPPED` |
