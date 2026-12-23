# SEGW Data Model & SE24 View: `ZCL_ZADO_CTS_MPC_EXT`

Source: [zcl_zado_cts_mpc_ext.clas.abap](../../src/gateway/zcl_zado_cts_mpc_ext.clas.abap)

## SEGW Gateway Service Builder Tree (`ZADO_CTS_PROMOTE_SRV`)

```mermaid
flowchart LR
    PROJ["SEGW Project: ZADO_CTS_PROMOTE_SRV"]

    DM["Data Model"]
    ET_FOLDER["Entity Types"]
    ES_FOLDER["Entity Sets"]
    FI_FOLDER["Function Imports"]
    RT_FOLDER["Runtime Artifacts"]

    ET["Entity Type: TransportPromotion\n(SE11: ZTS_ADO_PROMOTION_RES)"]
    PROPS["Properties\n• Trkorr [KEY, Edm.String(20)]\n• SapProject [Edm.String(20), Filterable]\n• PullRequestId [Edm.Int32, Filterable]\n• RepositoryId [Edm.String(64), Filterable]\n• RepositoryName [Edm.String(128)]\n• PrStatus [Edm.String(20)]\n• TargetSystem [Edm.String(10)]\n• TargetClient [Edm.String(3)]\n• ImportStatus [Edm.String(20), Filterable]\n• ReturnCode [Edm.Int32]\n• Message [Edm.String(255)]\n• ImportedAt [Edm.DateTime, Nullable]"]

    ES["Entity Set: TransportPromotionSet\n(Creatable=X, Updatable= , Deletable= )"]

    FI["Function Import: PromoteByPullRequest\n(HTTP POST -> Return: TransportPromotion 1..1)"]
    PARAMS["Import Parameters\n• PullRequestId [Edm.Int32, Required]\n• RepositoryId [Edm.String(64), Required]\n• Trkorr [Edm.String(20), Optional]\n• TargetSystem [Edm.String(10), Optional]\n• TargetClient [Edm.String(3), Optional]\n• DryRun [Edm.Boolean, Optional]\n• ForceImport [Edm.Boolean, Optional]"]

    MPC["MPC_EXT: ZCL_ZADO_CTS_MPC_EXT"]
    DPC["DPC_EXT: ZCL_ZADO_CTS_DPC_EXT"]

    PROJ --> DM
    PROJ --> RT_FOLDER
    DM --> ET_FOLDER --> ET --> PROPS
    DM --> ES_FOLDER --> ES
    DM --> FI_FOLDER --> FI --> PARAMS
    RT_FOLDER --> MPC
    RT_FOLDER --> DPC
```

## SE24 Class Builder Diagram (`ZCL_ZADO_CTS_MPC_EXT`)

```mermaid
classDiagram
    class _iwbep_cl_mgw_abs_model {
        <<SAP Gateway Base: /IWBEP/CL_MGW_ABS_MODEL>>
        #model : REF TO /iwbep/if_mgw_odata_model
        +define()
    }

    class zcl_zado_cts_mpc_ext {
        <<SEGW MPC_EXT, final>>
        +gc_entity_promotion : /iwbep/med_external_name = 'TransportPromotion'$
        +gc_entityset_promotion : /iwbep/med_external_name = 'TransportPromotionSet'$
        +gc_action_promote_by_pr : /iwbep/med_external_name = 'PromoteByPullRequest'$
        +define()
        -define_promotion_entity()
        -define_promote_action()
    }

    _iwbep_cl_mgw_abs_model <|-- zcl_zado_cts_mpc_ext : inherits
```

## SEGW Property Mapping Table (`TransportPromotion`)

| OData Property | Key | EDM Type | Length | Filterable | ABAP Field (`ZTS_ADO_PROMOTION_RES`) |
| :--- | :-: | :--- | :-: | :-: | :--- |
| `Trkorr` | Yes | `Edm.String` | 20 | — | `TRKORR` |
| `SapProject` | — | `Edm.String` | 20 | Yes | `SAP_PROJECT` |
| `PullRequestId` | — | `Edm.Int32` | — | Yes | `PULL_REQUEST_ID` |
| `RepositoryId` | — | `Edm.String` | 64 | Yes | `REPOSITORY_ID` |
| `RepositoryName` | — | `Edm.String` | 128 | — | `REPOSITORY_NAME` |
| `PrStatus` | — | `Edm.String` | 20 | — | `PR_STATUS` |
| `TargetSystem` | — | `Edm.String` | 10 | — | `TARGET_SYSTEM` |
| `TargetClient` | — | `Edm.String` | 3 | — | `TARGET_CLIENT` |
| `ImportStatus` | — | `Edm.String` | 20 | Yes | `IMPORT_STATUS` |
| `ReturnCode` | — | `Edm.Int32` | — | — | `RETURN_CODE` |
| `Message` | — | `Edm.String` | 255 | — | `MESSAGE` |
| `ImportedAt` | — | `Edm.DateTime` | — | — | `IMPORTED_AT` |
