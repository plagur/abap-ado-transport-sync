# SE24 Class Builder View: `ZCL_ADO_CTS_PROMOTER`

Source: [zcl_ado_cts_promoter.clas.abap](../../src/gateway/zcl_ado_cts_promoter.clas.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zcl_ado_cts_promoter {
        <<create public, inheritable>>
        #mo_diff_utils : REF TO zcl_ado_cts_diff_utils
        #mo_git_client : REF TO zif_ado_git_client
        +constructor(io_diff_utils, io_git_client)
        +promote_by_pull_request(is_request : zts_ado_promotion_req) zts_ado_promotion_res
        +get_promotion_status(iv_trkorr, iv_repo_id, iv_pr_id) zts_ado_promotion_res
        +list_promotions(iv_sap_project, iv_import_status) ztt_ado_promotion_res
        #load_mapping(is_request : zts_ado_promotion_req) zado_cr_pr_map
        #load_project_config(iv_sap_project : trkorr_p) zado_proj_cfg
        #save_mapping(is_map : zado_cr_pr_map)
        #execute_tms_import(iv_trkorr, iv_target_sys, iv_target_client, iv_target_domain, iv_import_again) ev_return_code, ev_message
        -resolve_git_client(iv_rfc_dest : rfcdest) REF TO zif_ado_git_client
        -map_to_result(is_map : zado_cr_pr_map) zts_ado_promotion_res
    }

    class STMS_APIs {
        <<SAP Standard TMS>>
        TMS_MGR_FORWARD_TR_REQUEST
        TMS_MGR_IMPORT_TR_REQUEST
    }

    class lcl_promoter_double {
        <<ABAP Unit Subclass>>
        #load_mapping()
        #load_project_config()
        #save_mapping()
        #execute_tms_import()
    }

    zcl_ado_cts_promoter --> zcl_ado_cts_diff_utils : CR lookup & config
    zcl_ado_cts_promoter --> zif_ado_git_client : verifies PR status = completed
    zcl_ado_cts_promoter ..> STMS_APIs : DEV -> TEST import
    zcl_ado_cts_promoter ..> zcx_ado_cts_error : raises (400/404/409/412/500)
    zcl_ado_cts_promoter <|-- lcl_promoter_double : subclassed in unit tests
```

## SE24 Attributes & Methods Tab

| SE24 Tab | Name | Level | Visibility | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Attributes** | `MO_DIFF_UTILS` | Instance | Protected | Access to `ZADO_CR_PR_MAP` and `ZADO_PROJ_CFG` |
| **Attributes** | `MO_GIT_CLIENT` | Instance | Protected | Optional injected ADO Git client for server-side PR check |
| **Methods** | `CONSTRUCTOR` | Instance | Public | Supports constructor DI for utils & Git client |
| **Methods** | `PROMOTE_BY_PULL_REQUEST` | Instance | Public | Verifies PR merged into `main`, checks idempotency & imports CR |
| **Methods** | `GET_PROMOTION_STATUS` | Instance | Public | Returns single `ZTS_ADO_PROMOTION_RES` by `TRKORR` or PR ID |
| **Methods** | `LIST_PROMOTIONS` | Instance | Public | Queries `ZADO_CR_PR_MAP` with Open SQL range filters |
| **Methods** | `LOAD_MAPPING` | Instance | Protected | Test seam: loads `ZADO_CR_PR_MAP` row |
| **Methods** | `LOAD_PROJECT_CONFIG` | Instance | Protected | Test seam: loads `ZADO_PROJ_CFG` row |
| **Methods** | `SAVE_MAPPING` | Instance | Protected | Test seam: persists updated import status & return code |
| **Methods** | `EXECUTE_TMS_IMPORT` | Instance | Protected | Test seam: invokes `TMS_MGR_FORWARD_TR_REQUEST` + `TMS_MGR_IMPORT_TR_REQUEST` |
| **Methods** | `RESOLVE_GIT_CLIENT` | Instance | Private | Returns injected double or creates `ZCL_ADO_GIT_CLIENT` |
| **Methods** | `MAP_TO_RESULT` | Instance | Private | Projects `ZADO_CR_PR_MAP` onto Gateway `ZTS_ADO_PROMOTION_RES` |
