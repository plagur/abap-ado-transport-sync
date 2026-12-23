# SEGW Service Implementation & SE24 View: `ZCL_ZADO_CTS_DPC_EXT`

Source: [zcl_zado_cts_dpc_ext.clas.abap](../../src/gateway/zcl_zado_cts_dpc_ext.clas.abap)

## SEGW Service Implementation & Runtime Routing View

```mermaid
flowchart LR
    PIPE["Azure DevOps Pipeline / OData Client"]

    subgraph SEGW_IMPL["SEGW Service Implementation: ZADO_CTS_PROMOTE_SRV"]
        ACT["POST /PromoteByPullRequest\n-> EXECUTE_ACTION"]
        CRT["POST /TransportPromotionSet\n-> CREATE_ENTITY"]
        GET["GET /TransportPromotionSet('TRKORR')\n-> GET_ENTITY"]
        QRY["GET /TransportPromotionSet?$filter=...\n-> GET_ENTITYSET"]
    end

    subgraph DPC["ZCL_ZADO_CTS_DPC_EXT"]
        AUTH["check_promotion_authority()\n(S_CTS_ADMI IMPS + S_TRANSPRT 03)"]
        ERR["raise_gateway_error()\n(HTTP 400/403/404/409/412/500)"]
    end

    PROMO["ZCL_ADO_CTS_PROMOTER\n• promote_by_pull_request()\n• get_promotion_status()\n• list_promotions()"]

    PIPE --> ACT --> AUTH --> PROMO
    PIPE --> CRT --> AUTH
    PIPE --> GET --> PROMO
    PIPE --> QRY --> PROMO
    PROMO -.->|"zcx_ado_cts_error"| ERR
    AUTH -.->|"HTTP 403"| ERR
```

## SE24 Class Builder Diagram (`ZCL_ZADO_CTS_DPC_EXT`)

```mermaid
classDiagram
    class _iwbep_cl_mgw_push_abs_data {
        <<SAP Gateway Base: /IWBEP/CL_MGW_PUSH_ABS_DATA>>
        #mo_context : REF TO /iwbep/if_mgw_context
        #copy_data_to_ref(is_data, cr_data)
        +/iwbep/if_mgw_appl_srv_runtime~execute_action(...)
        +/iwbep/if_mgw_appl_srv_runtime~create_entity(...)
        +/iwbep/if_mgw_appl_srv_runtime~get_entity(...)
        +/iwbep/if_mgw_appl_srv_runtime~get_entityset(...)
    }

    class zcl_zado_cts_dpc_ext {
        <<SEGW DPC_EXT, final>>
        +/iwbep/if_mgw_appl_srv_runtime~execute_action(iv_action_name, it_parameter) er_data
        +/iwbep/if_mgw_appl_srv_runtime~create_entity(iv_entity_name, io_data_provider) er_entity
        +/iwbep/if_mgw_appl_srv_runtime~get_entity(iv_entity_name, it_key_tab) er_entity
        +/iwbep/if_mgw_appl_srv_runtime~get_entityset(iv_entity_name, it_filter_select_options) er_entityset
        -check_promotion_authority()
        -get_promoter() REF TO zcl_ado_cts_promoter
        -parse_bool_param(iv_value : string) zde_ado_flag
        -raise_gateway_error(io_error : REF TO zcx_ado_cts_error)
    }

    _iwbep_cl_mgw_push_abs_data <|-- zcl_zado_cts_dpc_ext : inherits
    zcl_zado_cts_dpc_ext ..> zcl_zado_cts_mpc_ext : entity & action constants
    zcl_zado_cts_dpc_ext --> zcl_ado_cts_promoter : delegates business logic
    zcl_zado_cts_dpc_ext ..> zcx_ado_cts_error : translates to /IWBEP/CX_MGW_BUSI_EXCEPTION
```

## SEGW Operations & Authorization Matrix

| OData Endpoint | DPC Redefined Method | Authority Check | Target Promoter Call |
| :--- | :--- | :--- | :--- |
| `POST /PromoteByPullRequest` | `EXECUTE_ACTION` | `S_CTS_ADMI (IMPS)` + `S_TRANSPRT (03)` | `promote_by_pull_request( )` |
| `POST /TransportPromotionSet` | `CREATE_ENTITY` | `S_CTS_ADMI (IMPS)` + `S_TRANSPRT (03)` | `promote_by_pull_request( )` |
| `GET /TransportPromotionSet('TRKORR')` | `GET_ENTITY` | Service Access | `get_promotion_status( )` |
| `GET /TransportPromotionSet?$filter=...` | `GET_ENTITYSET` | Service Access | `list_promotions( )` |
