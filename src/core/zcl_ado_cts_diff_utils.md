# SE24 Class Builder View: `ZCL_ADO_CTS_DIFF_UTILS`

Source: [zcl_ado_cts_diff_utils.clas.abap](zcl_ado_cts_diff_utils.clas.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class zcl_ado_cts_diff_utils {
        <<final, create public>>
        +is_code_object(iv_pgmid, iv_object)$ zde_ado_flag
        +is_code_workbench_cr(iv_trkorr : trkorr) zde_ado_flag
        +evaluate_pr_approval(is_pr, iv_trkorr, iv_min_approvals, iv_expected_target)$ zts_ado_pr_approval
        +build_transport_diff(iv_trkorr : trkorr) zts_ado_transport_diff
        +compute_line_diff(it_old_lines, it_new_lines, iv_file_label) et_diff_lines, ev_unified_diff, ev_added, ev_removed
        +serialize_to_json(i_data, iv_camel_case, iv_compress)$ string
        +deserialize_from_json(iv_json, iv_camel_case, c_data)$
        +resolve_sap_project(iv_trkorr : trkorr) trkorr_p
        +get_project_config(iv_sap_project : trkorr_p) zado_proj_cfg
        +build_git_push_payload(is_diff, iv_base_object_id, iv_branch_name, it_existing_paths) zts_ado_push_req
        +build_pull_request_payload(is_diff, iv_source_branch, iv_target_branch) zts_ado_pr_req
        +sanitize_git_name(iv_raw : clike)$ string
        +save_cr_pr_link(is_map : zado_cr_pr_map, iv_write_tr_attr : zde_ado_flag)
        +find_cr_by_pr(iv_repo_id : zde_ado_repo_id, iv_pr_id : zde_ado_pr_id) zado_cr_pr_map
        -collect_transport_objects(iv_trkorr : trkorr) ztt_ado_e071_key
        -build_single_object_diff(is_obj : zts_ado_e071_key) zts_ado_object_diff
        -read_object_versions(iv_object, iv_obj_name) et_old_lines, et_new_lines, ev_old_version, ev_new_version, ev_deleted
        -read_active_source(iv_object, iv_obj_name) string_table
        -map_object_to_vrsd_type(iv_object, iv_obj_name) ev_vrsd_type, ev_vrsd_name
        -build_repo_file_path(iv_devclass, iv_object, iv_obj_name) string
        -join_lines(it_lines : string_table) string
        -write_transport_attribute(iv_trkorr, iv_attribute, iv_value)
    }

    class ui2_cl_json {
        <</UI2/CL_JSON>>
        +serialize()$
        +deserialize()$
    }

    class CTS_DB_And_VRSD {
        <<SAP Standard>>
        E070 / E071 / E07T / E070A
        TADIR / TDEVC / TFDIR / DDDDLSRC
        SVRS_GET_VERSION_DIRECTORY_46
        SVRS_GET_REPS_FROM_OBJECT
        DDIF_TABL_GET
    }

    class Custom_DDIC {
        <<Transparent Tables>>
        ZADO_PROJ_CFG
        ZADO_CR_PR_MAP
    }

    zcl_ado_cts_diff_utils ..> ui2_cl_json : JSON serialization
    zcl_ado_cts_diff_utils ..> CTS_DB_And_VRSD : reads CR & versions
    zcl_ado_cts_diff_utils ..> Custom_DDIC : reads/writes config & CR-PR link
    zcl_ado_cts_diff_utils ..> zcx_ado_cts_error : raises
```

## SE24 Methods Tab

| Method | Level | Visibility | Description |
| :--- | :--- | :--- | :--- |
| `IS_CODE_OBJECT` | Static | Public | Classifies `E071` entries as ABAP/repository code objects (excludes `TABU`/`TDAT`) |
| `IS_CODE_WORKBENCH_CR` | Instance | Public | Verifies top-level Workbench CR (`TRFUNCTION = 'K'`) with at least one code object |
| `EVALUATE_PR_APPROVAL` | Static | Public | Evaluates ADO PR reviewer votes (`+10` / `-10` / `-5` / required reviewers) |
| `BUILD_TRANSPORT_DIFF` | Instance | Public | Builds complete CR snapshot with code object diffs & stats (Workbench `'K'` only) |
| `COMPUTE_LINE_DIFF` | Instance | Public | Pure-ABAP LCS line diff & unified patch generator |
| `SERIALIZE_TO_JSON` | Static | Public | Wraps `/UI2/CL_JSON=>SERIALIZE` (camelCase default) |
| `DESERIALIZE_FROM_JSON` | Static | Public | Wraps `/UI2/CL_JSON=>DESERIALIZE` with error handling |
| `RESOLVE_SAP_PROJECT` | Instance | Public | Resolves `E070A-SAP_CTS_PROJECT` or root package (`TDEVC`) |
| `GET_PROJECT_CONFIG` | Instance | Public | Reads `ZADO_PROJ_CFG` with `*` wildcard fallback |
| `BUILD_GIT_PUSH_PAYLOAD` | Instance | Public | Maps diffs + `manifest.json` + `diff.json` into ADO Push JSON |
| `BUILD_PULL_REQUEST_PAYLOAD` | Instance | Public | Builds PR title, Markdown summary, `SAP-CR` metadata & labels |
| `SANITIZE_GIT_NAME` | Static | Public | Normalizes SAP names into valid lowercase Git identifiers |
| `SAVE_CR_PR_LINK` | Instance | Public | Persists `ZADO_CR_PR_MAP` and optional `E070A` PR attributes |
| `FIND_CR_BY_PR` | Instance | Public | Looks up linked CR using `(ADO_REPO_ID, ADO_PR_ID)` |
| `COLLECT_TRANSPORT_OBJECTS` | Instance | Private | Expands main CR + child tasks (`E070`/`E071`) & normalizes `LIMU` |
| `BUILD_SINGLE_OBJECT_DIFF` | Instance | Private | Combines package lookup, version diff & source snapshot |
| `READ_OBJECT_VERSIONS` | Instance | Private | Fetches active source + previous `VRSD` version |
| `READ_ACTIVE_SOURCE` | Instance | Private | Extracts `PROG`, `CLAS`, `INTF`, `FUNC`, `DDLS`, `TABL` |
| `MAP_OBJECT_TO_VRSD_TYPE` | Instance | Private | Maps `E071` object type to `VRSD` version object type |
| `BUILD_REPO_FILE_PATH` | Instance | Private | Generates `/src/<pkg>/<obj>.<type>.abap` repo path |
| `JOIN_LINES` | Instance | Private | Joins line table with newline delimiter |
| `WRITE_TRANSPORT_ATTRIBUTE` | Instance | Private | Upserts PR metadata into `E070A` |
