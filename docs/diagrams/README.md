# SE24 & SEGW Class Diagrams

Detailed **SE24 (Class Builder)** and **SEGW (SAP Gateway Service Builder)** architectural diagrams for every class and interface in this repository.

## Overall Object Collaboration (SE24 Overview)

```mermaid
classDiagram
    direction LR

    class zif_ado_cts_constants {
        <<interface>>
    }
    class zif_ado_git_client {
        <<interface>>
    }
    class zcx_ado_cts_error {
        <<exception>>
    }
    class zcl_ado_cts_diff_utils {
        <<SE24 Class>>
    }
    class zcl_ado_git_client {
        <<SE24 Class>>
    }
    class zcl_im_ado_cts_release {
        <<SE19 Release BAdI>>
    }
    class zif_badi_ado_import_guard {
        <<SE18 Guard BAdI Intf>>
    }
    class zcl_im_ado_pr_guard {
        <<SE19 PR Guard BAdI>>
    }
    class zcl_ado_cts_promoter {
        <<SE24 Class>>
    }
    class zcl_zado_cts_mpc_ext {
        <<SEGW MPC_EXT>>
    }
    class zcl_zado_cts_dpc_ext {
        <<SEGW DPC_EXT>>
    }
    class zcl_ado_cts_unit_tests {
        <<ABAP Unit>>
    }

    zif_ado_git_client <|.. zcl_ado_git_client : implements
    zcl_ado_git_client ..> zcl_ado_cts_diff_utils : JSON helpers
    zcl_ado_git_client ..> zcx_ado_cts_error : raises
    zcl_ado_cts_diff_utils ..> zif_ado_cts_constants : uses constants
    zcl_ado_cts_diff_utils ..> zcx_ado_cts_error : raises
    zcl_im_ado_cts_release --> zcl_ado_cts_diff_utils : extracts diffs & saves link
    zcl_im_ado_cts_release --> zif_ado_git_client : ensures repo, pushes & creates PR
    zif_badi_ado_import_guard <|.. zcl_im_ado_pr_guard : blocks unapproved uploads
    zcl_im_ado_pr_guard --> zcl_ado_cts_diff_utils : code-CR check & vote eval
    zcl_im_ado_pr_guard --> zif_ado_git_client : verifies PR approval votes
    zcl_zado_cts_dpc_ext --> zcl_ado_cts_promoter : delegates promotion
    zcl_zado_cts_dpc_ext ..> zcl_zado_cts_mpc_ext : entity/action constants
    zcl_ado_cts_promoter --> zcl_ado_cts_diff_utils : CR lookup & config
    zcl_ado_cts_promoter --> zif_ado_git_client : verifies PR status
    zcl_ado_cts_unit_tests ..> zcl_ado_cts_diff_utils : tests
    zcl_ado_cts_unit_tests ..> zcl_im_ado_cts_release : tests
    zcl_ado_cts_unit_tests ..> zcl_ado_cts_promoter : tests
```

## Per-Object Diagrams (Co-Located with ABAP Sources)

Every diagram lives directly beside its corresponding ABAP / ADT source file in `src/`:

| Object | View Style | Diagram (Co-Located) | ABAP Source |
| :--- | :--- | :--- | :--- |
| `SE11 DDIC` | SE11 ER & Dictionary Map | [src/ddic/README.md](../../src/ddic/README.md) | `src/ddic/*` |
| `ZIF_ADO_CTS_CONSTANTS` | SE24 Interface View | [src/core/zif_ado_cts_constants.md](../../src/core/zif_ado_cts_constants.md) | [zif_ado_cts_constants.intf.abap](../../src/core/zif_ado_cts_constants.intf.abap) |
| `ZIF_ADO_GIT_CLIENT` | SE24 Interface View | [src/core/zif_ado_git_client.md](../../src/core/zif_ado_git_client.md) | [zif_ado_git_client.intf.abap](../../src/core/zif_ado_git_client.intf.abap) |
| `ZCX_ADO_CTS_ERROR` | SE24 Exception Class View | [src/core/zcx_ado_cts_error.md](../../src/core/zcx_ado_cts_error.md) | [zcx_ado_cts_error.clas.abap](../../src/core/zcx_ado_cts_error.clas.abap) |
| `ZCL_ADO_CTS_DIFF_UTILS` | SE24 Class Builder View | [src/core/zcl_ado_cts_diff_utils.md](../../src/core/zcl_ado_cts_diff_utils.md) | [zcl_ado_cts_diff_utils.clas.abap](../../src/core/zcl_ado_cts_diff_utils.clas.abap) |
| `ZCL_ADO_GIT_CLIENT` | SE24 Class Builder View | [src/core/zcl_ado_git_client.md](../../src/core/zcl_ado_git_client.md) | [zcl_ado_git_client.clas.abap](../../src/core/zcl_ado_git_client.clas.abap) |
| `ZCL_IM_ADO_CTS_RELEASE` | SE24 / SE19 BAdI View | [src/badi/zcl_im_ado_cts_release.md](../../src/badi/zcl_im_ado_cts_release.md) | [zcl_im_ado_cts_release.clas.abap](../../src/badi/zcl_im_ado_cts_release.clas.abap) |
| `ZIF_BADI_ADO_IMPORT_GUARD` | SE24 / SE18 Guard Interface | [src/badi/zif_badi_ado_import_guard.md](../../src/badi/zif_badi_ado_import_guard.md) | [zif_badi_ado_import_guard.intf.abap](../../src/badi/zif_badi_ado_import_guard.intf.abap) |
| `ZCL_IM_ADO_PR_GUARD` | SE24 / SE19 Guard BAdI View | [src/badi/zcl_im_ado_pr_guard.md](../../src/badi/zcl_im_ado_pr_guard.md) | [zcl_im_ado_pr_guard.clas.abap](../../src/badi/zcl_im_ado_pr_guard.clas.abap) |
| `ZCL_ADO_CTS_PROMOTER` | SE24 Class Builder View | [src/gateway/zcl_ado_cts_promoter.md](../../src/gateway/zcl_ado_cts_promoter.md) | [zcl_ado_cts_promoter.clas.abap](../../src/gateway/zcl_ado_cts_promoter.clas.abap) |
| `ZCL_ZADO_CTS_MPC_EXT` | SEGW Data Model + SE24 View | [src/gateway/zcl_zado_cts_mpc_ext.md](../../src/gateway/zcl_zado_cts_mpc_ext.md) | [zcl_zado_cts_mpc_ext.clas.abap](../../src/gateway/zcl_zado_cts_mpc_ext.clas.abap) |
| `ZCL_ZADO_CTS_DPC_EXT` | SEGW Service Impl + SE24 View | [src/gateway/zcl_zado_cts_dpc_ext.md](../../src/gateway/zcl_zado_cts_dpc_ext.md) | [zcl_zado_cts_dpc_ext.clas.abap](../../src/gateway/zcl_zado_cts_dpc_ext.clas.abap) |
| `ZCL_ADO_CTS_UNIT_TESTS` | SE24 ABAP Unit View | [src/tests/zcl_ado_cts_unit_tests.md](../../src/tests/zcl_ado_cts_unit_tests.md) | [zcl_ado_cts_unit_tests.clas.abap](../../src/tests/zcl_ado_cts_unit_tests.clas.abap) |
