INTERFACE zif_ado_cts_types PUBLIC.

  CONSTANTS:
    gc_api_version      TYPE string   VALUE '7.1',
    gc_zero_oid         TYPE string   VALUE '0000000000000000000000000000000000000000',
    gc_default_branch   TYPE string   VALUE 'main',
    gc_attr_cts_project TYPE trattr   VALUE 'SAP_CTS_PROJECT',
    gc_attr_ado_pr_id   TYPE trattr   VALUE 'ZADO_PR_ID',
    gc_attr_ado_pr_url  TYPE trattr   VALUE 'ZADO_PR_URL',
    gc_wildcard_project TYPE trkorr_p VALUE '*'.

  CONSTANTS:
    BEGIN OF gc_change_type,
      add    TYPE string VALUE 'add',
      edit   TYPE string VALUE 'edit',
      delete TYPE string VALUE 'delete',
    END OF gc_change_type,

    BEGIN OF gc_pr_status,
      active    TYPE string VALUE 'active',
      completed TYPE string VALUE 'completed',
      abandoned TYPE string VALUE 'abandoned',
    END OF gc_pr_status,

    BEGIN OF gc_import_status,
      pending  TYPE char20 VALUE 'PENDING',
      verified TYPE char20 VALUE 'VERIFIED',
      imported TYPE char20 VALUE 'IMPORTED',
      failed   TYPE char20 VALUE 'FAILED',
      skipped  TYPE char20 VALUE 'SKIPPED',
    END OF gc_import_status.

  "---------------------------------------------------------------------
  " Diff & Transport Snapshot Structures (JSON-Serializer Ready)
  "---------------------------------------------------------------------
  TYPES:
    ty_string_tab TYPE STANDARD TABLE OF string WITH EMPTY KEY,

    BEGIN OF ty_diff_line,
      op          TYPE c LENGTH 1, " '+' added, '-' removed, ' ' context
      old_line_no TYPE i,
      new_line_no TYPE i,
      content     TYPE string,
    END OF ty_diff_line,
    ty_diff_lines TYPE STANDARD TABLE OF ty_diff_line WITH EMPTY KEY,

    BEGIN OF ty_object_diff,
      pgmid          TYPE pgmid,
      object         TYPE trobjtype,
      obj_name       TYPE sobj_name,
      devclass       TYPE devclass,
      file_path      TYPE string,
      change_type    TYPE string, " add | edit | delete
      old_version    TYPE versno,
      new_version    TYPE versno,
      added_count    TYPE i,
      removed_count  TYPE i,
      unified_diff   TYPE string,
      diff_lines     TYPE ty_diff_lines,
      current_source TYPE string,
    END OF ty_object_diff,
    ty_object_diffs TYPE STANDARD TABLE OF ty_object_diff WITH EMPTY KEY,

    BEGIN OF ty_transport_manifest,
      trkorr        TYPE trkorr,
      trfunction    TYPE trfunction,
      description   TYPE as4text,
      owner         TYPE uname,
      source_system TYPE tmssysnam,
      sap_project   TYPE trkorr_p,
      exported_at   TYPE string,
      object_count  TYPE i,
      total_added   TYPE i,
      total_removed TYPE i,
    END OF ty_transport_manifest,

    BEGIN OF ty_transport_diff,
      trkorr        TYPE trkorr,
      trfunction    TYPE trfunction,
      description   TYPE as4text,
      owner         TYPE uname,
      source_system TYPE tmssysnam,
      sap_project   TYPE trkorr_p,
      exported_at   TYPE string,
      object_count  TYPE i,
      total_added   TYPE i,
      total_removed TYPE i,
      objects       TYPE ty_object_diffs,
    END OF ty_transport_diff.

  "---------------------------------------------------------------------
  " Azure DevOps Git REST API v7.1 Payloads (camelCase via /ui2/cl_json)
  "---------------------------------------------------------------------
  TYPES:
    BEGIN OF ty_ado_project_ref,
      id   TYPE string,
      name TYPE string,
    END OF ty_ado_project_ref,

    BEGIN OF ty_ado_create_repo_req,
      name    TYPE string,
      project TYPE ty_ado_project_ref,
    END OF ty_ado_create_repo_req,

    BEGIN OF ty_ado_repo,
      id             TYPE string,
      name           TYPE string,
      url            TYPE string,
      remote_url     TYPE string,
      web_url        TYPE string,
      default_branch TYPE string,
      size           TYPE i,
      project        TYPE ty_ado_project_ref,
    END OF ty_ado_repo,

    BEGIN OF ty_ado_ref,
      name      TYPE string,
      object_id TYPE string,
    END OF ty_ado_ref,
    ty_ado_refs TYPE STANDARD TABLE OF ty_ado_ref WITH EMPTY KEY,

    BEGIN OF ty_ado_refs_resp,
      count TYPE i,
      value TYPE ty_ado_refs,
    END OF ty_ado_refs_resp,

    BEGIN OF ty_ado_ref_update,
      name          TYPE string,
      old_object_id TYPE string,
    END OF ty_ado_ref_update,
    ty_ado_ref_updates TYPE STANDARD TABLE OF ty_ado_ref_update WITH EMPTY KEY,

    BEGIN OF ty_ado_item,
      path TYPE string,
    END OF ty_ado_item,
    ty_ado_items TYPE STANDARD TABLE OF ty_ado_item WITH EMPTY KEY,

    BEGIN OF ty_ado_items_resp,
      count TYPE i,
      value TYPE ty_ado_items,
    END OF ty_ado_items_resp,

    BEGIN OF ty_ado_new_content,
      content      TYPE string,
      content_type TYPE string, " 'rawtext' | 'base64encoded'
    END OF ty_ado_new_content,

    BEGIN OF ty_ado_change,
      change_type TYPE string, " 'add' | 'edit' | 'delete'
      item        TYPE ty_ado_item,
      new_content TYPE ty_ado_new_content,
    END OF ty_ado_change,
    ty_ado_changes TYPE STANDARD TABLE OF ty_ado_change WITH EMPTY KEY,

    BEGIN OF ty_ado_commit,
      comment TYPE string,
      changes TYPE ty_ado_changes,
    END OF ty_ado_commit,
    ty_ado_commits TYPE STANDARD TABLE OF ty_ado_commit WITH EMPTY KEY,

    BEGIN OF ty_ado_push_req,
      ref_updates TYPE ty_ado_ref_updates,
      commits     TYPE ty_ado_commits,
    END OF ty_ado_push_req,

    BEGIN OF ty_ado_commit_ref,
      commit_id TYPE string,
      comment   TYPE string,
    END OF ty_ado_commit_ref,
    ty_ado_commit_refs TYPE STANDARD TABLE OF ty_ado_commit_ref WITH EMPTY KEY,

    BEGIN OF ty_ado_push_resp,
      push_id TYPE i,
      commits TYPE ty_ado_commit_refs,
    END OF ty_ado_push_resp,

    BEGIN OF ty_ado_label,
      name TYPE string,
    END OF ty_ado_label,
    ty_ado_labels TYPE STANDARD TABLE OF ty_ado_label WITH EMPTY KEY,

    BEGIN OF ty_ado_pr_req,
      source_ref_name TYPE string,
      target_ref_name TYPE string,
      title           TYPE string,
      description     TYPE string,
      labels          TYPE ty_ado_labels,
    END OF ty_ado_pr_req,

    BEGIN OF ty_ado_pr_resp,
      pull_request_id TYPE i,
      status          TYPE string,
      title           TYPE string,
      description     TYPE string,
      source_ref_name TYPE string,
      target_ref_name TYPE string,
      merge_status    TYPE string,
      url             TYPE string,
      repository      TYPE ty_ado_repo,
    END OF ty_ado_pr_resp,

    BEGIN OF ty_ado_error_resp,
      id       TYPE string,
      message  TYPE string,
      type_key TYPE string,
    END OF ty_ado_error_resp.

  "---------------------------------------------------------------------
  " Gateway Promotion Request & Response Structures
  "---------------------------------------------------------------------
  TYPES:
    BEGIN OF ty_promotion_request,
      pull_request_id TYPE i,
      repository_id   TYPE char64,
      trkorr          TYPE trkorr,
      target_system   TYPE tmssysnam,
      target_client   TYPE mandt,
      dry_run         TYPE abap_bool,
      force_import    TYPE abap_bool,
    END OF ty_promotion_request,

    BEGIN OF ty_promotion_result,
      trkorr          TYPE trkorr,
      sap_project     TYPE trkorr_p,
      pull_request_id TYPE i,
      repository_id   TYPE char64,
      repository_name TYPE char128,
      pr_status       TYPE char20,
      target_system   TYPE tmssysnam,
      target_client   TYPE mandt,
      import_status   TYPE char20,
      return_code     TYPE i,
      message         TYPE char255,
      imported_at     TYPE timestampl,
    END OF ty_promotion_result,
    ty_promotion_results TYPE STANDARD TABLE OF ty_promotion_result WITH EMPTY KEY.

ENDINTERFACE.
