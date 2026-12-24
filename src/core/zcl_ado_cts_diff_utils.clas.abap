"! Diff Extraction, JSON Serialization & Shared Utilities for SAP CTS <-> ADO Sync
"! Uses SE11 DDIC structures (ZTS_*), table types (ZTT_*), and data elements (ZDE_*).
CLASS zcl_ado_cts_diff_utils DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Returns ABAP_TRUE when an E071 object entry represents ABAP/repository source code.
    CLASS-METHODS is_code_object
      IMPORTING
        iv_pgmid          TYPE pgmid
        iv_object         TYPE trobjtype
      RETURNING
        VALUE(rv_is_code) TYPE zde_ado_flag.

    "! Returns ABAP_TRUE only for top-level Workbench CRs (TRFUNCTION = 'K') that
    "! contain at least one code-related repository object (excludes Customizing 'W'
    "! and non-code table-content/config transports).
    METHODS is_code_workbench_cr
      IMPORTING
        iv_trkorr            TYPE trkorr
      RETURNING
        VALUE(rv_is_code_wb) TYPE zde_ado_flag.

    "! Returns ABAP_TRUE when the task type represents a Workbench task ('S', 'R', 'X').
    CLASS-METHODS is_workbench_task_type
      IMPORTING
        iv_trfunction          TYPE trfunction
      RETURNING
        VALUE(rv_is_wb_task)   TYPE zde_ado_flag.

    "! Resolves the top-level Workbench ('K') parent CR for a given task TRKORR.
    "! Returns initial when the input is not a task or its parent is not a Workbench CR.
    METHODS resolve_parent_cr
      IMPORTING
        iv_task_trkorr      TYPE trkorr
      RETURNING
        VALUE(rv_parent_cr) TYPE trkorr.

    "! Returns ABAP_TRUE only for tasks ('S'/'R'/'X') belonging to a top-level
    "! Workbench CR ('K') that contain at least one code-related repository object.
    METHODS is_code_workbench_task
      IMPORTING
        iv_task_trkorr           TYPE trkorr
      RETURNING
        VALUE(rv_is_code_task)   TYPE zde_ado_flag.

    "! Evaluates Azure DevOps Pull Request reviewer votes and status against
    "! the minimum required approvals policy.
    CLASS-METHODS evaluate_pr_approval
      IMPORTING
        is_pr              TYPE zts_ado_pr_resp
        iv_trkorr          TYPE trkorr                OPTIONAL
        iv_min_approvals   TYPE zde_ado_min_approvals DEFAULT zif_ado_cts_constants=>gc_default_min_approvals
        iv_expected_target TYPE zde_ado_branch        DEFAULT zif_ado_cts_constants=>gc_default_branch
      RETURNING
        VALUE(rs_approval) TYPE zts_ado_pr_approval.

    "! Builds a complete transport diff snapshot (all code objects, sources, line diffs,
    "! and unified patches) for a code-related Workbench CR.
    METHODS build_transport_diff
      IMPORTING
        iv_trkorr      TYPE trkorr
      RETURNING
        VALUE(rs_diff) TYPE zts_ado_transport_diff
      RAISING
        zcx_ado_cts_error.

    "! Builds a transport diff snapshot triggered by releasing a Workbench task.
    "! Collects code objects from the task while keying the diff to its parent CR
    "! so all tasks under the same CR push to a single CR branch (`cr/<parent_cr>`).
    METHODS build_task_diff
      IMPORTING
        iv_task_trkorr TYPE trkorr
      RETURNING
        VALUE(rs_diff) TYPE zts_ado_transport_diff
      RAISING
        zcx_ado_cts_error.

    "! Computes structured line-level diffs and a unified diff string between two
    "! source snapshots. Uses an LCS matrix up to GC_MAX_LCS_LINES lines.
    METHODS compute_line_diff
      IMPORTING
        it_old_lines    TYPE string_table
        it_new_lines    TYPE string_table
        iv_file_label   TYPE string OPTIONAL
      EXPORTING
        et_diff_lines   TYPE ztt_ado_diff_line
        ev_unified_diff TYPE string
        ev_added        TYPE i
        ev_removed      TYPE i.

    "! Serializes any ABAP structure/table (such as ZTS_ADO_TRANSPORT_DIFF or ADO
    "! payloads) into camelCase JSON using /UI2/CL_JSON.
    CLASS-METHODS serialize_to_json
      IMPORTING
        i_data         TYPE any
        iv_camel_case  TYPE zde_ado_flag DEFAULT abap_true
        iv_compress    TYPE zde_ado_flag DEFAULT abap_true
      RETURNING
        VALUE(rv_json) TYPE string.

    "! Deserializes camelCase JSON into a typed ABAP target structure/table.
    CLASS-METHODS deserialize_from_json
      IMPORTING
        iv_json       TYPE string
        iv_camel_case TYPE zde_ado_flag DEFAULT abap_true
      CHANGING
        c_data        TYPE any
      RAISING
        zcx_ado_cts_error.

    "! Resolves the SAP Project linked to a Change Request:
    "! 1) CTS Project attribute (E070A-SAP_CTS_PROJECT)
    "! 2) Root/primary package of objects in the CR (TADIR / TDEVC)
    "! 3) Fallback 'DEFAULT'
    METHODS resolve_sap_project
      IMPORTING
        iv_trkorr             TYPE trkorr
      RETURNING
        VALUE(rv_sap_project) TYPE trkorr_p.

    "! Reads SAP Project -> ADO mapping configuration from ZADO_PROJ_CFG,
    "! falling back to the '*' wildcard entry when no explicit row exists.
    METHODS get_project_config
      IMPORTING
        iv_sap_project   TYPE trkorr_p
      RETURNING
        VALUE(rs_config) TYPE zado_proj_cfg
      RAISING
        zcx_ado_cts_error.

    "! Converts a transport diff bundle into an Azure DevOps Git Push request
    "! creating or updating the CR branch and committing all object sources + JSON artifacts.
    METHODS build_git_push_payload
      IMPORTING
        is_diff            TYPE zts_ado_transport_diff
        iv_base_object_id  TYPE zde_ado_commit_id
        iv_branch_name     TYPE zde_ado_branch
        it_existing_paths  TYPE string_table OPTIONAL
        iv_task_trkorr     TYPE trkorr       OPTIONAL
      RETURNING
        VALUE(rs_push_req) TYPE zts_ado_push_req
      RAISING
        zcx_ado_cts_error.

    "! Builds the Azure DevOps Pull Request payload with Markdown diff summary
    "! and machine-readable CR correlation tags for Step 3 pipelines.
    METHODS build_pull_request_payload
      IMPORTING
        is_diff          TYPE zts_ado_transport_diff
        iv_source_branch TYPE zde_ado_branch
        iv_target_branch TYPE zde_ado_branch DEFAULT zif_ado_cts_constants=>gc_default_branch
      RETURNING
        VALUE(rs_pr_req) TYPE zts_ado_pr_req.

    "! Derives a valid Git repository or branch segment from an SAP identifier.
    CLASS-METHODS sanitize_git_name
      IMPORTING
        iv_raw              TYPE clike
      RETURNING
        VALUE(rv_sanitized) TYPE string.

    "! Persists the CR <-> Pull Request link in ZADO_CR_PR_MAP and optionally
    "! records the PR reference in transport attributes (E070A).
    METHODS save_cr_pr_link
      IMPORTING
        is_map           TYPE zado_cr_pr_map
        iv_write_tr_attr TYPE zde_ado_flag DEFAULT abap_true
      RAISING
        zcx_ado_cts_error.

    "! Looks up the CR mapping record using the ADO Repository ID and PR ID.
    METHODS find_cr_by_pr
      IMPORTING
        iv_repo_id    TYPE zde_ado_repo_id
        iv_pr_id      TYPE zde_ado_pr_id
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

  PRIVATE SECTION.
    METHODS collect_transport_objects
      IMPORTING
        iv_trkorr         TYPE trkorr
      RETURNING
        VALUE(rt_objects) TYPE ztt_ado_e071_key.

    METHODS build_single_object_diff
      IMPORTING
        is_obj             TYPE zts_ado_e071_key
      RETURNING
        VALUE(rs_obj_diff) TYPE zts_ado_object_diff.

    METHODS read_object_versions
      IMPORTING
        iv_object       TYPE trobjtype
        iv_obj_name     TYPE sobj_name
      EXPORTING
        et_old_lines    TYPE string_table
        et_new_lines    TYPE string_table
        ev_old_version  TYPE versno
        ev_new_version  TYPE versno
        ev_deleted      TYPE zde_ado_flag.

    METHODS read_active_source
      IMPORTING
        iv_object       TYPE trobjtype
        iv_obj_name     TYPE sobj_name
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    METHODS map_object_to_vrsd_type
      IMPORTING
        iv_object    TYPE trobjtype
        iv_obj_name  TYPE sobj_name
      EXPORTING
        ev_vrsd_type TYPE versobjtyp
        ev_vrsd_name TYPE versobjnam.

    METHODS build_repo_file_path
      IMPORTING
        iv_devclass    TYPE devclass
        iv_object      TYPE trobjtype
        iv_obj_name    TYPE sobj_name
      RETURNING
        VALUE(rv_path) TYPE string.

    METHODS join_lines
      IMPORTING
        it_lines       TYPE string_table
      RETURNING
        VALUE(rv_text) TYPE string.

    METHODS write_transport_attribute
      IMPORTING
        iv_trkorr    TYPE trkorr
        iv_attribute TYPE trattr
        iv_value     TYPE trvalue.

ENDCLASS.

CLASS zcl_ado_cts_diff_utils IMPLEMENTATION.

  METHOD is_code_object.
    IF iv_pgmid <> 'R3TR' AND iv_pgmid <> 'LIMU'.
      rv_is_code = abap_false.
      RETURN.
    ENDIF.

    rv_is_code = xsdbool(
         iv_object = 'PROG' OR iv_object = 'REPS' OR iv_object = 'REPT'
      OR iv_object = 'CLAS' OR iv_object = 'INTF' OR iv_object = 'METH'
      OR iv_object = 'CPUB' OR iv_object = 'CPRO' OR iv_object = 'CPRI'
      OR iv_object = 'CLSD' OR iv_object = 'CINC'
      OR iv_object = 'FUGR' OR iv_object = 'FUNC' OR iv_object = 'FUGS' OR iv_object = 'FUGX'
      OR iv_object = 'DDLS' OR iv_object = 'BDEF' OR iv_object = 'SRVD'
      OR iv_object = 'DCLS' OR iv_object = 'DDLX'
      OR iv_object = 'ENHO' OR iv_object = 'ENHS' OR iv_object = 'SXCI'
      OR iv_object = 'WDYN' OR iv_object = 'WAPA' OR iv_object = 'XSLT' ).
  ENDMETHOD.

  METHOD is_code_workbench_cr.
    SELECT SINGLE trfunction, strkorr
      FROM e070
      WHERE trkorr = @iv_trkorr
      INTO @DATA(ls_e070).

    IF sy-subrc <> 0
       OR ls_e070-strkorr IS NOT INITIAL
       OR ls_e070-trfunction <> zif_ado_cts_constants=>gc_trfunc_workbench.
      rv_is_code_wb = abap_false.
      RETURN.
    ENDIF.

    DATA(lt_code_objects) = collect_transport_objects( iv_trkorr ).
    rv_is_code_wb = xsdbool( lt_code_objects IS NOT INITIAL ).
  ENDMETHOD.

  METHOD is_workbench_task_type.
    rv_is_wb_task = xsdbool(
      iv_trfunction = zif_ado_cts_constants=>gc_trfunc_dev_task
      OR iv_trfunction = zif_ado_cts_constants=>gc_trfunc_repair_task
      OR iv_trfunction = zif_ado_cts_constants=>gc_trfunc_unclass_task ).
  ENDMETHOD.

  METHOD resolve_parent_cr.
    SELECT SINGLE trfunction, strkorr
      FROM e070
      WHERE trkorr = @iv_task_trkorr
      INTO @DATA(ls_task).

    IF sy-subrc <> 0
       OR ls_task-strkorr IS INITIAL
       OR is_workbench_task_type( ls_task-trfunction ) = abap_false.
      CLEAR rv_parent_cr.
      RETURN.
    ENDIF.

    SELECT SINGLE trkorr, trfunction, strkorr
      FROM e070
      WHERE trkorr = @ls_task-strkorr
      INTO @DATA(ls_parent).

    IF sy-subrc = 0
       AND ls_parent-strkorr IS INITIAL
       AND ls_parent-trfunction = zif_ado_cts_constants=>gc_trfunc_workbench.
      rv_parent_cr = ls_parent-trkorr.
    ENDIF.
  ENDMETHOD.

  METHOD is_code_workbench_task.
    DATA(lv_parent_cr) = resolve_parent_cr( iv_task_trkorr ).
    IF lv_parent_cr IS INITIAL.
      rv_is_code_task = abap_false.
      RETURN.
    ENDIF.

    DATA(lt_code_objects) = collect_transport_objects( iv_task_trkorr ).
    rv_is_code_task = xsdbool( lt_code_objects IS NOT INITIAL ).
  ENDMETHOD.

  METHOD evaluate_pr_approval.
    DATA(lv_min) = COND zde_ado_min_approvals(
      WHEN iv_min_approvals > 0 THEN iv_min_approvals
      ELSE zif_ado_cts_constants=>gc_default_min_approvals ).

    DATA(lv_status) = CONV zde_ado_pr_status( to_lower( condense( CONV string( is_pr-status ) ) ) ).
    DATA(lv_expected_ref) = |refs/heads/{ COND zde_ado_branch(
      WHEN iv_expected_target IS NOT INITIAL THEN iv_expected_target
      ELSE zif_ado_cts_constants=>gc_default_branch ) }|.

    DATA(lv_approvals)  = 0.
    DATA(lv_rejections) = 0.
    DATA(lv_waiting)    = 0.
    DATA(lv_req_missing) = 0.

    LOOP AT is_pr-reviewers INTO DATA(ls_rev).
      IF ls_rev-vote <= zif_ado_cts_constants=>gc_pr_vote-rejected.
        lv_rejections += 1.
      ELSEIF ls_rev-vote <= zif_ado_cts_constants=>gc_pr_vote-waiting_for_author.
        lv_waiting += 1.
      ELSEIF ls_rev-vote >= zif_ado_cts_constants=>gc_pr_vote-approved.
        lv_approvals += 1.
      ENDIF.

      IF ls_rev-is_required = abap_true
         AND ls_rev-vote < zif_ado_cts_constants=>gc_pr_vote-approved_suggestions.
        lv_req_missing += 1.
      ENDIF.
    ENDLOOP.

    rs_approval = VALUE zts_ado_pr_approval(
      trkorr          = iv_trkorr
      is_code_wb_cr   = abap_true
      pr_id           = is_pr-pull_request_id
      pr_status       = lv_status
      approval_count  = lv_approvals
      rejection_count = lv_rejections ).

    IF is_pr-pull_request_id <= 0.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = 'No Pull Request is linked to this code Workbench CR.'.
      RETURN.
    ENDIF.

    IF lv_status = zif_ado_cts_constants=>gc_pr_status-abandoned.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |Pull Request #{ is_pr-pull_request_id } was abandoned.|.
      RETURN.
    ENDIF.

    IF is_pr-target_ref_name IS NOT INITIAL AND is_pr-target_ref_name <> lv_expected_ref.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } targets '{ is_pr-target_ref_name }'; expected '{ lv_expected_ref }'.|.
      RETURN.
    ENDIF.

    IF lv_rejections > 0.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } has { lv_rejections } rejection vote(s).|.
      RETURN.
    ENDIF.

    IF lv_waiting > 0.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } is marked 'Waiting for author'.|.
      RETURN.
    ENDIF.

    IF lv_req_missing > 0.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } is missing approval from { lv_req_missing } required reviewer(s).|.
      RETURN.
    ENDIF.

    IF lv_approvals >= lv_min
       OR ( lv_status = zif_ado_cts_constants=>gc_pr_status-completed AND is_pr-reviewers IS INITIAL ).
      rs_approval-is_approved = abap_true.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } approved ({ lv_approvals } approval(s), status={ lv_status }).|.
    ELSE.
      rs_approval-is_approved = abap_false.
      rs_approval-reason      = |PR #{ is_pr-pull_request_id } has { lv_approvals }/{ lv_min } required approval(s).|.
    ENDIF.
  ENDMETHOD.

  METHOD build_transport_diff.
    SELECT SINGLE trkorr, trfunction, strkorr, as4user, as4date, as4time
      FROM e070
      WHERE trkorr = @iv_trkorr
      INTO @DATA(ls_e070).

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message = |Change request { iv_trkorr } was not found in E070.|
        iv_trkorr  = iv_trkorr ).
    ENDIF.

    IF ls_e070-strkorr IS NOT INITIAL
       OR ls_e070-trfunction <> zif_ado_cts_constants=>gc_trfunc_workbench.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |CR { iv_trkorr } (type '{ ls_e070-trfunction }') is not a top-level Workbench CR ('K').|
        iv_http_status = 400
        iv_error_code  = 'NOT_WORKBENCH_CR'
        iv_trkorr      = iv_trkorr ).
    ENDIF.

    SELECT SINGLE as4text
      FROM e07t
      WHERE trkorr = @iv_trkorr
        AND langu  = @sy-langu
      INTO @DATA(lv_description).

    IF lv_description IS INITIAL.
      SELECT SINGLE as4text
        FROM e07t
        WHERE trkorr = @iv_trkorr
        INTO @lv_description.
    ENDIF.

    DATA(lt_objects) = collect_transport_objects( iv_trkorr ).
    IF lt_objects IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Workbench CR { iv_trkorr } contains no code-related repository objects.|
        iv_http_status = 400
        iv_error_code  = 'NO_CODE_OBJECTS'
        iv_trkorr      = iv_trkorr ).
    ENDIF.

    rs_diff = VALUE zts_ado_transport_diff(
      trkorr        = ls_e070-trkorr
      trfunction    = ls_e070-trfunction
      description   = lv_description
      owner         = ls_e070-as4user
      source_system = sy-sysid
      sap_project   = resolve_sap_project( iv_trkorr )
      exported_at   = |{ ls_e070-as4date DATE = ISO }T{ ls_e070-as4time TIME = ISO }Z|
      objects       = VALUE ztt_ado_object_diff(
        FOR ls_obj IN lt_objects ( build_single_object_diff( ls_obj ) ) ) ).

    rs_diff-object_count  = lines( rs_diff-objects ).
    rs_diff-total_added   = REDUCE i( INIT lv_sum = 0 FOR ls_d IN rs_diff-objects NEXT lv_sum = lv_sum + ls_d-added_count ).
    rs_diff-total_removed = REDUCE i( INIT lv_sum = 0 FOR ls_d IN rs_diff-objects NEXT lv_sum = lv_sum + ls_d-removed_count ).
  ENDMETHOD.

  METHOD build_task_diff.
    DATA(lv_parent_cr) = resolve_parent_cr( iv_task_trkorr ).
    IF lv_parent_cr IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Task { iv_task_trkorr } is not a Workbench task belonging to a top-level Workbench CR ('K').|
        iv_http_status = 400
        iv_error_code  = 'NOT_WORKBENCH_TASK'
        iv_trkorr      = iv_task_trkorr ).
    ENDIF.

    SELECT SINGLE trkorr, trfunction, as4user, as4date, as4time
      FROM e070
      WHERE trkorr = @lv_parent_cr
      INTO @DATA(ls_cr_e070).

    SELECT SINGLE as4user, as4date, as4time
      FROM e070
      WHERE trkorr = @iv_task_trkorr
      INTO @DATA(ls_task_e070).

    SELECT SINGLE as4text
      FROM e07t
      WHERE trkorr = @lv_parent_cr
        AND langu  = @sy-langu
      INTO @DATA(lv_description).

    IF lv_description IS INITIAL.
      SELECT SINGLE as4text
        FROM e07t
        WHERE trkorr = @lv_parent_cr
        INTO @lv_description.
    ENDIF.

    " Collect code objects owned by the released task
    DATA(lt_objects) = collect_transport_objects( iv_task_trkorr ).
    IF lt_objects IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Workbench task { iv_task_trkorr } (CR { lv_parent_cr }) contains no code-related repository objects.|
        iv_http_status = 400
        iv_error_code  = 'NO_CODE_OBJECTS'
        iv_trkorr      = lv_parent_cr ).
    ENDIF.

    " Key the diff to the parent CR so the branch & PR remain per CR (cr/<parent_cr>)
    DATA(lv_sap_proj) = resolve_sap_project( lv_parent_cr ).
    IF lv_sap_proj = 'DEFAULT'.
      lv_sap_proj = resolve_sap_project( iv_task_trkorr ).
    ENDIF.

    DATA(lv_date) = COND d( WHEN ls_task_e070-as4date IS NOT INITIAL THEN ls_task_e070-as4date ELSE sy-datum ).
    DATA(lv_time) = COND t( WHEN ls_task_e070-as4time IS NOT INITIAL THEN ls_task_e070-as4time ELSE sy-uzeit ).

    rs_diff = VALUE zts_ado_transport_diff(
      trkorr        = lv_parent_cr
      trfunction    = ls_cr_e070-trfunction
      description   = lv_description
      owner         = COND #( WHEN ls_task_e070-as4user IS NOT INITIAL THEN ls_task_e070-as4user ELSE ls_cr_e070-as4user )
      source_system = sy-sysid
      sap_project   = lv_sap_proj
      exported_at   = |{ lv_date DATE = ISO }T{ lv_time TIME = ISO }Z|
      objects       = VALUE ztt_ado_object_diff(
        FOR ls_obj IN lt_objects ( build_single_object_diff( ls_obj ) ) ) ).

    rs_diff-object_count  = lines( rs_diff-objects ).
    rs_diff-total_added   = REDUCE i( INIT lv_sum = 0 FOR ls_d IN rs_diff-objects NEXT lv_sum = lv_sum + ls_d-added_count ).
    rs_diff-total_removed = REDUCE i( INIT lv_sum = 0 FOR ls_d IN rs_diff-objects NEXT lv_sum = lv_sum + ls_d-removed_count ).
  ENDMETHOD.

  METHOD collect_transport_objects.
    DATA(lt_trkorrs) = VALUE trkorrs( ( iv_trkorr ) ).

    SELECT trkorr
      FROM e070
      WHERE strkorr = @iv_trkorr
      APPENDING TABLE @lt_trkorrs.

    IF lt_trkorrs IS INITIAL.
      RETURN.
    ENDIF.

    SELECT pgmid, object, obj_name
      FROM e071
      FOR ALL ENTRIES IN @lt_trkorrs
      WHERE trkorr = @lt_trkorrs-table_line
        AND pgmid  IN ( 'R3TR', 'LIMU' )
      INTO TABLE @DATA(lt_raw).

    LOOP AT lt_raw INTO DATA(ls_raw).
      IF is_code_object( iv_pgmid = ls_raw-pgmid iv_object = ls_raw-object ) = abap_false.
        CONTINUE.
      ENDIF.

      DATA(lv_is_class_sub) = xsdbool(
        ls_raw-pgmid = 'LIMU' AND ( ls_raw-object = 'CPUB'
                                 OR ls_raw-object = 'CPRI'
                                 OR ls_raw-object = 'CPRO'
                                 OR ls_raw-object = 'METH'
                                 OR ls_raw-object = 'CLSD'
                                 OR ls_raw-object = 'CINC' ) ).

      DATA(ls_key) = COND zts_ado_e071_key(
        WHEN lv_is_class_sub = abap_true
          THEN VALUE #(
            pgmid    = 'R3TR'
            object   = 'CLAS'
            obj_name = substring(
              val = ls_raw-obj_name
              len = nmin( val1 = strlen( ls_raw-obj_name ) val2 = 30 ) ) )
        ELSE VALUE #(
          pgmid    = ls_raw-pgmid
          object   = ls_raw-object
          obj_name = ls_raw-obj_name ) ).

      INSERT ls_key INTO TABLE rt_objects.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_single_object_diff.
    SELECT SINGLE devclass
      FROM tadir
      WHERE pgmid    = @is_obj-pgmid
        AND object   = @is_obj-object
        AND obj_name = @is_obj-obj_name
      INTO @DATA(lv_devclass).

    IF lv_devclass IS INITIAL.
      lv_devclass = '$TMP'.
    ENDIF.

    DATA(lv_file_path) = build_repo_file_path(
      iv_devclass = lv_devclass
      iv_object   = is_obj-object
      iv_obj_name = is_obj-obj_name ).

    read_object_versions(
      EXPORTING
        iv_object      = is_obj-object
        iv_obj_name    = is_obj-obj_name
      IMPORTING
        et_old_lines   = DATA(lt_old_lines)
        et_new_lines   = DATA(lt_new_lines)
        ev_old_version = DATA(lv_old_ver)
        ev_new_version = DATA(lv_new_ver)
        ev_deleted     = DATA(lv_deleted) ).

    DATA(lv_change_type) = COND zde_ado_change_type(
      WHEN lv_deleted = abap_true
        THEN zif_ado_cts_constants=>gc_change_type-delete
      WHEN lt_old_lines IS INITIAL
        THEN zif_ado_cts_constants=>gc_change_type-add
      ELSE zif_ado_cts_constants=>gc_change_type-edit ).

    compute_line_diff(
      EXPORTING
        it_old_lines    = lt_old_lines
        it_new_lines    = lt_new_lines
        iv_file_label   = lv_file_path
      IMPORTING
        et_diff_lines   = DATA(lt_diff_lines)
        ev_unified_diff = DATA(lv_unified_diff)
        ev_added        = DATA(lv_added)
        ev_removed      = DATA(lv_removed) ).

    rs_obj_diff = VALUE zts_ado_object_diff(
      pgmid          = is_obj-pgmid
      object         = is_obj-object
      obj_name       = is_obj-obj_name
      devclass       = lv_devclass
      file_path      = lv_file_path
      change_type    = lv_change_type
      old_version    = lv_old_ver
      new_version    = lv_new_ver
      added_count    = lv_added
      removed_count  = lv_removed
      unified_diff   = lv_unified_diff
      diff_lines     = lt_diff_lines
      current_source = join_lines( lt_new_lines ) ).
  ENDMETHOD.

  METHOD read_object_versions.
    DATA lt_vrsd     TYPE STANDARD TABLE OF vrsd WITH EMPTY KEY.
    DATA lt_old_reps TYPE STANDARD TABLE OF abaptxt255 WITH EMPTY KEY.

    CLEAR: et_old_lines, et_new_lines, ev_old_version, ev_new_version, ev_deleted.

    et_new_lines = read_active_source(
      iv_object   = iv_object
      iv_obj_name = iv_obj_name ).

    map_object_to_vrsd_type(
      EXPORTING
        iv_object    = iv_object
        iv_obj_name  = iv_obj_name
      IMPORTING
        ev_vrsd_type = DATA(lv_vrsd_type)
        ev_vrsd_name = DATA(lv_vrsd_name) ).

    IF lv_vrsd_type IS NOT INITIAL.
      CALL FUNCTION 'SVRS_GET_VERSION_DIRECTORY_46'
        EXPORTING
          objname      = lv_vrsd_name
          objtype      = lv_vrsd_type
        TABLES
          version_list = lt_vrsd
        EXCEPTIONS
          no_entry     = 1
          OTHERS       = 2.

      IF sy-subrc = 0 AND lt_vrsd IS NOT INITIAL.
        SORT lt_vrsd BY versno DESCENDING.
        ev_new_version = lt_vrsd[ 1 ]-versno.

        LOOP AT lt_vrsd INTO DATA(ls_vrsd) FROM 2.
          IF ls_vrsd-versno <> '00000' AND ls_vrsd-versno <> ev_new_version.
            ev_old_version = ls_vrsd-versno.
            EXIT.
          ENDIF.
        ENDLOOP.

        IF ev_old_version IS NOT INITIAL.
          CALL FUNCTION 'SVRS_GET_REPS_FROM_OBJECT'
            EXPORTING
              object_name = lv_vrsd_name
              object_type = lv_vrsd_type
              versno      = ev_old_version
            TABLES
              repos_tab   = lt_old_reps
            EXCEPTIONS
              no_version  = 1
              OTHERS      = 2.

          IF sy-subrc = 0.
            et_old_lines = VALUE string_table(
              FOR ls_rep IN lt_old_reps ( CONV string( ls_rep-line ) ) ).
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.

    ev_deleted = xsdbool( et_new_lines IS INITIAL AND et_old_lines IS NOT INITIAL ).
  ENDMETHOD.

  METHOD read_active_source.
    DATA lt_source TYPE string_table.

    CASE iv_object.
      WHEN 'PROG' OR 'REPS'.
        DATA(lv_prog) = CONV progname( iv_obj_name ).
        READ REPORT lv_prog INTO lt_source.
        rt_lines = lt_source.

      WHEN 'CLAS' OR 'INTF'.
        DATA(lv_clsname) = CONV seoclsname( iv_obj_name ).
        DATA(lv_pool) = cl_oo_classname_service=>get_classpool_name( lv_clsname ).
        IF lv_pool IS NOT INITIAL.
          READ REPORT lv_pool INTO lt_source.
        ENDIF.

        IF lines( lt_source ) <= 5.
          DATA(lt_includes) = cl_oo_classname_service=>get_all_class_includes( lv_clsname ).
          CLEAR lt_source.
          LOOP AT lt_includes INTO DATA(lv_inc).
            DATA lt_inc_src TYPE string_table.
            READ REPORT lv_inc INTO lt_inc_src.
            IF sy-subrc = 0.
              lt_source = VALUE #(
                BASE lt_source
                ( |"*--- Include: { lv_inc } ---| )
                ( LINES OF lt_inc_src ) ).
            ENDIF.
          ENDLOOP.
        ENDIF.
        rt_lines = lt_source.

      WHEN 'FUNC'.
        SELECT SINGLE pname, include
          FROM tfdir
          WHERE funcname = @iv_obj_name
          INTO ( @DATA(lv_pname), @DATA(lv_include) ).

        IF sy-subrc = 0 AND strlen( lv_pname ) > 4.
          DATA(lv_func_inc) = CONV progname( |{ substring( val = lv_pname off = 3 ) }U{ lv_include }| ).
          READ REPORT lv_func_inc INTO lt_source.
          rt_lines = lt_source.
        ENDIF.

      WHEN 'DDLS'.
        SELECT SINGLE source
          FROM ddddlsrc
          WHERE ddlname  = @iv_obj_name
            AND as4local = 'A'
          INTO @DATA(lv_ddl_src).
        IF sy-subrc = 0 AND lv_ddl_src IS NOT INITIAL.
          SPLIT lv_ddl_src AT cl_abap_char_utilities=>newline INTO TABLE rt_lines.
        ENDIF.

      WHEN 'TABL'.
        DATA ls_dd02v TYPE dd02v.
        DATA lt_dd03p TYPE STANDARD TABLE OF dd03p WITH EMPTY KEY.
        CALL FUNCTION 'DDIF_TABL_GET'
          EXPORTING
            name      = CONV ddobjname( iv_obj_name )
            state     = 'A'
          IMPORTING
            dd02v_wa  = ls_dd02v
          TABLES
            dd03p_tab = lt_dd03p
          EXCEPTIONS
            OTHERS    = 1.

        IF sy-subrc = 0 AND ls_dd02v IS NOT INITIAL.
          rt_lines = VALUE string_table(
            ( |@EndUserText.label : '{ ls_dd02v-ddtext }'| )
            ( |define table { iv_obj_name CASE = LOWER } \{| )
            ( LINES OF VALUE string_table(
                FOR ls_fld IN lt_dd03p
                ( |  { COND string( WHEN ls_fld-keyflag = abap_true THEN 'key ' ELSE '' ) }|
               && |{ ls_fld-fieldname CASE = LOWER } : { ls_fld-rollname CASE = LOWER };| ) ) )
            ( |\}| ) ).
        ENDIF.

      WHEN OTHERS.
        rt_lines = VALUE string_table(
          ( |* SAP Transport Object Descriptor| )
          ( |* Type: { iv_object } / Name: { iv_obj_name }| ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD map_object_to_vrsd_type.
    CLEAR: ev_vrsd_type, ev_vrsd_name.
    ev_vrsd_type = SWITCH versobjtyp( iv_object
      WHEN 'PROG' OR 'REPS' THEN 'REPS'
      WHEN 'CLAS'           THEN 'CLSD'
      WHEN 'INTF'           THEN 'INTD'
      WHEN 'FUNC'           THEN 'FUNC'
      WHEN 'TABL'           THEN 'TABD'
      WHEN 'DDLS'           THEN 'DDLS'
      ELSE '' ).

    IF ev_vrsd_type IS NOT INITIAL.
      ev_vrsd_name = iv_obj_name.
    ENDIF.
  ENDMETHOD.

  METHOD compute_line_diff.
    CLEAR: et_diff_lines, ev_unified_diff, ev_added, ev_removed.

    DATA(lv_m) = lines( it_old_lines ).
    DATA(lv_n) = lines( it_new_lines ).

    IF lv_m > zif_ado_cts_constants=>gc_max_lcs_lines
       OR lv_n > zif_ado_cts_constants=>gc_max_lcs_lines.
      et_diff_lines = VALUE ztt_ado_diff_line(
        ( LINES OF VALUE #(
            FOR lv_old_big IN it_old_lines INDEX INTO lv_old_idx
            ( op = '-' old_line_no = lv_old_idx content = lv_old_big ) ) )
        ( LINES OF VALUE #(
            FOR lv_new_big IN it_new_lines INDEX INTO lv_new_idx
            ( op = '+' new_line_no = lv_new_idx content = lv_new_big ) ) ) ).
      ev_removed = lv_m.
      ev_added   = lv_n.
    ELSE.
      DATA(lv_cols) = lv_n + 1.
      DATA(lt_dp)   = VALUE int4_table(
        FOR lv_k = 1 UNTIL lv_k > ( lv_m + 1 ) * lv_cols ( 0 ) ).

      DATA(lv_i) = lv_m.
      WHILE lv_i >= 1.
        DATA(lv_old_line) = it_old_lines[ lv_i ].
        DATA(lv_j) = lv_n.
        WHILE lv_j >= 1.
          DATA(lv_idx) = ( lv_i - 1 ) * lv_cols + lv_j.
          IF lv_old_line = it_new_lines[ lv_j ].
            DATA(lv_diag) = lv_i * lv_cols + ( lv_j + 1 ).
            lt_dp[ lv_idx ] = lt_dp[ lv_diag ] + 1.
          ELSE.
            DATA(lv_down)  = lv_i * lv_cols + lv_j.
            DATA(lv_right) = ( lv_i - 1 ) * lv_cols + ( lv_j + 1 ).
            lt_dp[ lv_idx ] = nmax( val1 = lt_dp[ lv_down ] val2 = lt_dp[ lv_right ] ).
          ENDIF.
          lv_j -= 1.
        ENDWHILE.
        lv_i -= 1.
      ENDWHILE.

      lv_i = 1.
      lv_j = 1.
      WHILE lv_i <= lv_m OR lv_j <= lv_n.
        IF lv_i <= lv_m AND lv_j <= lv_n AND it_old_lines[ lv_i ] = it_new_lines[ lv_j ].
          et_diff_lines = VALUE #(
            BASE et_diff_lines
            ( op = ' ' old_line_no = lv_i new_line_no = lv_j content = it_new_lines[ lv_j ] ) ).
          lv_i += 1.
          lv_j += 1.
        ELSEIF lv_j <= lv_n AND ( lv_i > lv_m
          OR lt_dp[ ( lv_i - 1 ) * lv_cols + ( lv_j + 1 ) ] >= lt_dp[ lv_i * lv_cols + lv_j ] ).
          et_diff_lines = VALUE #(
            BASE et_diff_lines
            ( op = '+' new_line_no = lv_j content = it_new_lines[ lv_j ] ) ).
          ev_added += 1.
          lv_j += 1.
        ELSE.
          et_diff_lines = VALUE #(
            BASE et_diff_lines
            ( op = '-' old_line_no = lv_i content = it_old_lines[ lv_i ] ) ).
          ev_removed += 1.
          lv_i += 1.
        ENDIF.
      ENDWHILE.
    ENDIF.

    DATA(lv_label) = COND string( WHEN iv_file_label IS NOT INITIAL THEN iv_file_label ELSE 'object.abap' ).
    DATA(lt_patch) = VALUE string_table(
      ( |--- a{ lv_label }| )
      ( |+++ b{ lv_label }| )
      ( |@@ -1,{ lv_m } +1,{ lv_n } @@| )
      ( LINES OF VALUE string_table(
          FOR ls_dl IN et_diff_lines ( |{ ls_dl-op }{ ls_dl-content }| ) ) ) ).

    ev_unified_diff = join_lines( lt_patch ).
  ENDMETHOD.

  METHOD serialize_to_json.
    DATA(lv_pretty) = COND /ui2/cl_json=>pretty_name_mode(
      WHEN iv_camel_case = abap_true
        THEN /ui2/cl_json=>pretty_mode-camel_case
      ELSE /ui2/cl_json=>pretty_mode-low_case ).

    rv_json = /ui2/cl_json=>serialize(
      data        = i_data
      compress    = iv_compress
      pretty_name = lv_pretty ).
  ENDMETHOD.

  METHOD deserialize_from_json.
    IF iv_json IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_pretty) = COND /ui2/cl_json=>pretty_name_mode(
      WHEN iv_camel_case = abap_true
        THEN /ui2/cl_json=>pretty_mode-camel_case
      ELSE /ui2/cl_json=>pretty_mode-low_case ).

    TRY.
        /ui2/cl_json=>deserialize(
          EXPORTING
            json        = iv_json
            pretty_name = lv_pretty
          CHANGING
            data        = c_data ).
      CATCH cx_root INTO DATA(lo_err).
        zcx_ado_cts_error=>raise_with_text(
          iv_message  = |Failed to deserialize JSON payload: { lo_err->get_text( ) }|
          io_previous = lo_err ).
    ENDTRY.
  ENDMETHOD.

  METHOD resolve_sap_project.
    SELECT SINGLE reference
      FROM e070a
      WHERE trkorr    = @iv_trkorr
        AND attribute = @zif_ado_cts_constants=>gc_attr_cts_project
      INTO @DATA(lv_cts_proj).

    IF sy-subrc = 0 AND lv_cts_proj IS NOT INITIAL.
      rv_sap_project = CONV trkorr_p( lv_cts_proj ).
      RETURN.
    ENDIF.

    DATA(lt_objects) = collect_transport_objects( iv_trkorr ).
    LOOP AT lt_objects INTO DATA(ls_obj).
      SELECT SINGLE devclass
        FROM tadir
        WHERE pgmid    = @ls_obj-pgmid
          AND object   = @ls_obj-object
          AND obj_name = @ls_obj-obj_name
        INTO @DATA(lv_pkg).

      IF sy-subrc = 0 AND lv_pkg IS NOT INITIAL AND lv_pkg <> '$TMP'.
        DATA(lv_curr) = lv_pkg.
        DO 10 TIMES.
          SELECT SINGLE parentcl
            FROM tdevc
            WHERE devclass = @lv_curr
            INTO @DATA(lv_parent).
          IF sy-subrc <> 0 OR lv_parent IS INITIAL OR lv_parent = lv_curr.
            EXIT.
          ENDIF.
          lv_curr = lv_parent.
        ENDDO.
        rv_sap_project = CONV trkorr_p( lv_curr ).
        RETURN.
      ENDIF.
    ENDLOOP.

    rv_sap_project = 'DEFAULT'.
  ENDMETHOD.

  METHOD get_project_config.
    SELECT SINGLE *
      FROM zado_proj_cfg
      WHERE sap_project = @iv_sap_project
        AND active      = @abap_true
      INTO @rs_config.

    IF sy-subrc <> 0.
      SELECT SINGLE *
        FROM zado_proj_cfg
        WHERE sap_project = @zif_ado_cts_constants=>gc_wildcard_project
          AND active      = @abap_true
        INTO @rs_config.
    ENDIF.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message = |No active configuration in ZADO_PROJ_CFG for SAP project '{ iv_sap_project }' or wildcard '*'.| ).
    ENDIF.

    IF rs_config-default_branch IS INITIAL.
      rs_config-default_branch = zif_ado_cts_constants=>gc_default_branch.
    ENDIF.

    IF rs_config-ado_repo_name IS INITIAL.
      rs_config-ado_repo_name = |sap-{ sanitize_git_name( iv_sap_project ) }|.
    ENDIF.
  ENDMETHOD.

  METHOD build_git_push_payload.
    DATA lt_changes  TYPE ztt_ado_change.
    DATA lt_existing TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.

    LOOP AT it_existing_paths INTO DATA(lv_existing_path).
      INSERT lv_existing_path INTO TABLE lt_existing.
    ENDLOOP.

    LOOP AT is_diff-objects INTO DATA(ls_obj).
      DATA(lv_exists_in_git) = xsdbool( line_exists( lt_existing[ table_line = ls_obj-file_path ] ) ).

      DATA(lv_git_change_type) = COND zde_ado_change_type(
        WHEN ls_obj-change_type = zif_ado_cts_constants=>gc_change_type-delete
          THEN COND #( WHEN lv_exists_in_git = abap_true
                       THEN zif_ado_cts_constants=>gc_change_type-delete
                       ELSE '' )
        WHEN it_existing_paths IS SUPPLIED
          THEN COND #( WHEN lv_exists_in_git = abap_true
                       THEN zif_ado_cts_constants=>gc_change_type-edit
                       ELSE zif_ado_cts_constants=>gc_change_type-add )
        ELSE ls_obj-change_type ).

      IF lv_git_change_type IS INITIAL.
        CONTINUE.
      ENDIF.

      DATA(ls_change) = VALUE zts_ado_change(
        change_type = lv_git_change_type
        item        = VALUE #( path = ls_obj-file_path )
        new_content = COND #(
          WHEN lv_git_change_type <> zif_ado_cts_constants=>gc_change_type-delete
            THEN VALUE #( content = ls_obj-current_source content_type = 'rawtext' ) ) ).

      lt_changes = VALUE #( BASE lt_changes ( ls_change ) ).
    ENDLOOP.

    DATA(ls_manifest)     = CORRESPONDING zts_ado_transport_manifest( is_diff ).
    DATA(lv_tr_lower)     = sanitize_git_name( is_diff-trkorr ).
    DATA(lv_manifest_pth) = |/transports/{ lv_tr_lower }/manifest.json|.
    DATA(lv_diff_pth)     = |/transports/{ lv_tr_lower }/diff.json|.

    lt_changes = VALUE #(
      BASE lt_changes
      ( change_type = COND #(
          WHEN line_exists( lt_existing[ table_line = lv_manifest_pth ] )
            THEN zif_ado_cts_constants=>gc_change_type-edit
          ELSE zif_ado_cts_constants=>gc_change_type-add )
        item        = VALUE #( path = lv_manifest_pth )
        new_content = VALUE #(
          content      = serialize_to_json( i_data = ls_manifest )
          content_type = 'rawtext' ) )
      ( change_type = COND #(
          WHEN line_exists( lt_existing[ table_line = lv_diff_pth ] )
            THEN zif_ado_cts_constants=>gc_change_type-edit
          ELSE zif_ado_cts_constants=>gc_change_type-add )
        item        = VALUE #( path = lv_diff_pth )
        new_content = VALUE #(
          content      = serialize_to_json( i_data = is_diff )
          content_type = 'rawtext' ) ) ).

    DATA(lv_commit_prefix) = COND string(
      WHEN iv_task_trkorr IS NOT INITIAL
        THEN |[{ is_diff-trkorr } / Task { iv_task_trkorr }]|
      ELSE |[{ is_diff-trkorr }]| ).

    rs_push_req = VALUE zts_ado_push_req(
      ref_updates = VALUE ztt_ado_ref_update( (
        name          = |refs/heads/{ iv_branch_name }|
        old_object_id = iv_base_object_id ) )
      commits     = VALUE ztt_ado_commit( (
        comment = |{ lv_commit_prefix } { is_diff-description } (SAP Project: { is_diff-sap_project })|
        changes = lt_changes ) ) ).
  ENDMETHOD.

  METHOD build_pull_request_payload.
    DATA(lt_md) = VALUE string_table(
      ( |## SAP Change Request `{ is_diff-trkorr }`| )
      ( || )
      ( |- **SAP Project**: `{ is_diff-sap_project }` | )
      ( |- **Source System**: `{ is_diff-source_system }` | )
      ( |- **Owner**: `{ is_diff-owner }` | )
      ( |- **Exported At**: `{ is_diff-exported_at }` | )
      ( |- **Objects Changed**: `{ is_diff-object_count }` (`+{ is_diff-total_added }` / `-{ is_diff-total_removed }`) | )
      ( || )
      ( |### Changed Objects| )
      ( |\| Type \| Object \| Package \| Change \| +Lines \| -Lines \|| )
      ( |\| :--- \| :--- \| :--- \| :--- \| ---: \| ---: \|| )
      ( LINES OF VALUE string_table(
          FOR ls_obj IN is_diff-objects
          ( |\| { ls_obj-object } \| `{ ls_obj-obj_name }` \| `{ ls_obj-devclass }` |
         && |\| { ls_obj-change_type } \| +{ ls_obj-added_count } \| -{ ls_obj-removed_count } \|| ) ) )
      ( || )
      ( |<!-- SAP-CTS-METADATA -->| )
      ( |SAP-CR: { is_diff-trkorr }| )
      ( |SAP-PROJECT: { is_diff-sap_project }| ) ).

    rs_pr_req = VALUE zts_ado_pr_req(
      source_ref_name = |refs/heads/{ iv_source_branch }|
      target_ref_name = |refs/heads/{ iv_target_branch }|
      title           = |[{ is_diff-trkorr }] { is_diff-description }|
      description     = join_lines( lt_md )
      labels          = VALUE ztt_ado_label(
        ( name = 'sap-cr' )
        ( name = |cr:{ sanitize_git_name( is_diff-trkorr ) }| )
        ( name = |project:{ sanitize_git_name( is_diff-sap_project ) }| ) ) ).
  ENDMETHOD.

  METHOD sanitize_git_name.
    DATA(lv_clean) = replace(
      val   = to_lower( condense( CONV string( iv_raw ) ) )
      regex = '[^a-z0-9._-]+'
      with  = '-'
      occ   = 0 ).
    lv_clean = replace( val = lv_clean regex = '-{2,}'   with = '-' occ = 0 ).
    lv_clean = replace( val = lv_clean regex = '^-+|-+$' with = ''  occ = 0 ).

    rv_sanitized = COND #( WHEN lv_clean IS NOT INITIAL THEN lv_clean ELSE 'default' ).
  ENDMETHOD.

  METHOD save_cr_pr_link.
    DATA(ls_db) = is_map.

    GET TIME STAMP FIELD DATA(lv_now).
    IF ls_db-created_at IS INITIAL.
      ls_db-created_at = lv_now.
      ls_db-created_by = sy-uname.
    ENDIF.
    ls_db-updated_at = lv_now.

    MODIFY zado_cr_pr_map FROM @ls_db.
    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message = |Failed to persist CR <-> PR link in ZADO_CR_PR_MAP.|
        iv_trkorr  = ls_db-trkorr ).
    ENDIF.

    IF iv_write_tr_attr = abap_true AND ls_db-ado_pr_id > 0.
      write_transport_attribute(
        iv_trkorr    = ls_db-trkorr
        iv_attribute = zif_ado_cts_constants=>gc_attr_ado_pr_id
        iv_value     = CONV trvalue( |{ ls_db-ado_pr_id }| ) ).

      IF ls_db-ado_pr_url IS NOT INITIAL.
        write_transport_attribute(
          iv_trkorr    = ls_db-trkorr
          iv_attribute = zif_ado_cts_constants=>gc_attr_ado_pr_url
          iv_value     = CONV trvalue( ls_db-ado_pr_url ) ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD find_cr_by_pr.
    SELECT SINGLE *
      FROM zado_cr_pr_map
      WHERE ado_repo_id = @iv_repo_id
        AND ado_pr_id   = @iv_pr_id
      INTO @rs_map.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |No SAP Change Request linked to ADO Repo '{ iv_repo_id }' and PR #{ iv_pr_id }.|
        iv_http_status = 404
        iv_error_code  = 'CR_MAPPING_NOT_FOUND' ).
    ENDIF.
  ENDMETHOD.

  METHOD build_repo_file_path.
    DATA(lv_pkg)  = sanitize_git_name( iv_devclass ).
    DATA(lv_name) = sanitize_git_name( iv_obj_name ).
    DATA(lv_type) = sanitize_git_name( iv_object ).

    DATA(lv_ext) = SWITCH string( iv_object
      WHEN 'DDLS' THEN 'ddls.asddls'
      WHEN 'TABL' THEN 'tabl.abap'
      ELSE |{ lv_type }.abap| ).

    rv_path = |/src/{ lv_pkg }/{ lv_name }.{ lv_ext }|.
  ENDMETHOD.

  METHOD join_lines.
    rv_text = concat_lines_of(
      table = it_lines
      sep   = cl_abap_char_utilities=>newline ).
  ENDMETHOD.

  METHOD write_transport_attribute.
    SELECT SINGLE pos
      FROM e070a
      WHERE trkorr    = @iv_trkorr
        AND attribute = @iv_attribute
      INTO @DATA(lv_pos).

    IF sy-subrc <> 0.
      SELECT MAX( pos )
        FROM e070a
        WHERE trkorr = @iv_trkorr
        INTO @lv_pos.
      lv_pos += 1.
    ENDIF.

    DATA(ls_e070a) = VALUE e070a(
      trkorr    = iv_trkorr
      attribute = iv_attribute
      pos       = lv_pos
      reference = CONV trref( iv_value ) ).

    MODIFY e070a FROM @ls_e070a.
  ENDMETHOD.

ENDCLASS.
