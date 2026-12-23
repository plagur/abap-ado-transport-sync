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
        <<SE19 BAdI Impl>>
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
    zcl_zado_cts_dpc_ext --> zcl_ado_cts_promoter : delegates promotion
    zcl_zado_cts_dpc_ext ..> zcl_zado_cts_mpc_ext : entity/action constants
    zcl_ado_cts_promoter --> zcl_ado_cts_diff_utils : CR lookup & config
    zcl_ado_cts_promoter --> zif_ado_git_client : verifies PR status
    zcl_ado_cts_unit_tests ..> zcl_ado_cts_diff_utils : tests
    zcl_ado_cts_unit_tests ..> zcl_im_ado_cts_release : tests
    zcl_ado_cts_unit_tests ..> zcl_ado_cts_promoter : tests
```

## Per-Object Diagrams

| Object | View Style | Diagram |
| :--- | :--- | :--- |
| `ZIF_ADO_CTS_CONSTANTS` | SE24 Interface View | [zif_ado_cts_constants.md](zif_ado_cts_constants.md) |
| `ZIF_ADO_GIT_CLIENT` | SE24 Interface View | [zif_ado_git_client.md](zif_ado_git_client.md) |
| `ZCX_ADO_CTS_ERROR` | SE24 Exception Class View | [zcx_ado_cts_error.md](zcx_ado_cts_error.md) |
| `ZCL_ADO_CTS_DIFF_UTILS` | SE24 Class Builder View | [zcl_ado_cts_diff_utils.md](zcl_ado_cts_diff_utils.md) |
| `ZCL_ADO_GIT_CLIENT` | SE24 Class Builder View | [zcl_ado_git_client.md](zcl_ado_git_client.md) |
| `ZCL_IM_ADO_CTS_RELEASE` | SE24 / SE19 BAdI View | [zcl_im_ado_cts_release.md](zcl_im_ado_cts_release.md) |
| `ZCL_ADO_CTS_PROMOTER` | SE24 Class Builder View | [zcl_ado_cts_promoter.md](zcl_ado_cts_promoter.md) |
| `ZCL_ZADO_CTS_MPC_EXT` | SEGW Data Model + SE24 View | [zcl_zado_cts_mpc_ext.md](zcl_zado_cts_mpc_ext.md) |
| `ZCL_ZADO_CTS_DPC_EXT` | SEGW Service Impl + SE24 View | [zcl_zado_cts_dpc_ext.md](zcl_zado_cts_dpc_ext.md) |
| `ZCL_ADO_CTS_UNIT_TESTS` | SE24 ABAP Unit View | [zcl_ado_cts_unit_tests.md](zcl_ado_cts_unit_tests.md) |
