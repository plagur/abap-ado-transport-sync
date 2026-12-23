# SE24 Interface View: `ZIF_ADO_CTS_TYPES`

Source: [zif_ado_cts_types.intf.abap](../../src/core/zif_ado_cts_types.intf.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zif_ado_cts_types {
        <<interface>>
        +gc_api_version : string = '7.1'$
        +gc_zero_oid : string = '0000...0000'$
        +gc_default_branch : string = 'main'$
        +gc_attr_cts_project : trattr = 'SAP_CTS_PROJECT'$
        +gc_attr_ado_pr_id : trattr = 'ZADO_PR_ID'$
        +gc_attr_ado_pr_url : trattr = 'ZADO_PR_URL'$
        +gc_wildcard_project : trkorr_p = '*'$
        +gc_change_type : struct (add | edit | delete)$
        +gc_pr_status : struct (active | completed | abandoned)$
        +gc_import_status : struct (PENDING | VERIFIED | IMPORTED | FAILED | SKIPPED)$
    }

    class DiffTypes {
        <<SE24 Types Group>>
        +ty_string_tab
        +ty_diff_line
        +ty_diff_lines
        +ty_object_diff
        +ty_object_diffs
        +ty_transport_manifest
        +ty_transport_diff
    }

    class AdoRestTypes {
        <<SE24 Types Group>>
        +ty_ado_project_ref
        +ty_ado_create_repo_req
        +ty_ado_repo
        +ty_ado_ref / ty_ado_refs_resp
        +ty_ado_item / ty_ado_items_resp
        +ty_ado_ref_update / ty_ado_new_content
        +ty_ado_change / ty_ado_commit
        +ty_ado_push_req / ty_ado_push_resp
        +ty_ado_label / ty_ado_pr_req / ty_ado_pr_resp
        +ty_ado_error_resp
    }

    class GatewayTypes {
        <<SE24 Types Group>>
        +ty_promotion_request
        +ty_promotion_result
        +ty_promotion_results
    }

    zif_ado_cts_types *-- DiffTypes : defines
    zif_ado_cts_types *-- AdoRestTypes : defines
    zif_ado_cts_types *-- GatewayTypes : defines
```

## SE24 Properties & Types Summary

| SE24 Tab | Element | Visibility | Description |
| :--- | :--- | :--- | :--- |
| **Attributes** | `GC_API_VERSION`, `GC_ZERO_OID`, `GC_DEFAULT_BRANCH` | Public Constant | Azure DevOps REST v7.1 & Git defaults |
| **Attributes** | `GC_ATTR_CTS_PROJECT`, `GC_ATTR_ADO_PR_ID`, `GC_ATTR_ADO_PR_URL` | Public Constant | `E070A` transport attribute identifiers |
| **Attributes** | `GC_CHANGE_TYPE`, `GC_PR_STATUS`, `GC_IMPORT_STATUS` | Public Constant | Structured status & Git change-type enums |
| **Types** | `TY_TRANSPORT_DIFF`, `TY_OBJECT_DIFF`, `TY_DIFF_LINE` | Public Type | JSON-serializable transport diff hierarchy |
| **Types** | `TY_ADO_PUSH_REQ`, `TY_ADO_PR_REQ`, `TY_ADO_REPO`, `TY_ADO_PR_RESP` | Public Type | Azure DevOps Git REST API v7.1 camelCase contracts |
| **Types** | `TY_PROMOTION_REQUEST`, `TY_PROMOTION_RESULT` | Public Type | Gateway OData entity & promotion action contracts |
