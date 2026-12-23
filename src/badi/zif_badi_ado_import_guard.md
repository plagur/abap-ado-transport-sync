# SE24 BAdI Interface View: `ZIF_BADI_ADO_IMPORT_GUARD`

Source: [zif_badi_ado_import_guard.intf.abap](zif_badi_ado_import_guard.intf.abap)

## SE24 Class Builder & SE18 Enhancement Spot Diagram

```mermaid
classDiagram
    class if_badi_interface {
        <<SAP Kernel BAdI Marker>>
    }

    class zif_badi_ado_import_guard {
        <<SE18 BAdI Interface: ZBADI_ADO_IMPORT_GUARD>>
        +check_before_import(iv_trkorr : trkorr, iv_target_sys : tmssysnam) zts_ado_pr_approval
    }

    class zcl_im_ado_pr_guard {
        <<SE19 BAdI Implementation>>
    }

    if_badi_interface <|.. zif_badi_ado_import_guard : includes
    zif_badi_ado_import_guard <|.. zcl_im_ado_pr_guard : implements
    zif_badi_ado_import_guard ..> zcx_ado_cts_error : raises (HTTP 412)
```

## SE24 Methods Tab

| Method | Level | Visibility | Returning | Exceptions | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `CHECK_BEFORE_IMPORT` | Instance | Public | `ZTS_ADO_PR_APPROVAL` | `ZCX_ADO_CTS_ERROR` | Blocks STMS upload/import of code Workbench CRs without an approved PR |
