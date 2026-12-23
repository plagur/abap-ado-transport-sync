CLASS zcl_ado_cts_diff_utils DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      gc_max_lcs_lines TYPE i VALUE 1500.

    "! Builds a complete transport diff snapshot (all objects, sources, line diffs,
    "! and unified patches) ready for JSON serialization and Git push.
    METHODS build_transport_diff
      IMPORTING
        iv_trkorr      TYPE trkorr
      RETURNING
        VALUE(rs_diff) TYPE zif_ado_cts_types=>ty_transport_diff
      RAISING
        zcx_ado_cts_error.

    "! Computes structured line-level diffs and a unified diff string between two
    "! source snapshots. Uses an LCS matrix for normal files and falls back to a
    "! linear replacement diff above GC_MAX_LCS_LINES to bound memory usage.
    METHODS compute_line_diff
      IMPORTING
        it_old_lines    TYPE zif_ado_cts_types=>ty_string_tab
        it_new_lines    TYPE zif_ado_cts_types=>ty_string_tab
        iv_file_label   TYPE string OPTIONAL
      EXPORTING
        et_diff_lines   TYPE zif_ado_cts_types=>ty_diff_lines
        ev_unified_diff TYPE string
        ev_added        TYPE i
        ev_removed      TYPE i.

    "! Serializes any ABAP structure/table (such as TY_TRANSPORT_DIFF or ADO
    "! payloads) into camelCase JSON using /UI2/CL_JSON.
    CLASS-METHODS serialize_to_json
      IMPORTING
        i_data         TYPE any
        iv_camel_case  TYPE abap_bool DEFAULT abap_true
        iv_compress    TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(rv_json) TYPE string.

    "! Deserializes camelCase JSON into a typed ABAP target structure/table.
    CLASS-METHODS deserialize_from_json
      IMPORTING
        iv_json       TYPE string
        iv_camel_case TYPE abap_bool DEFAULT abap_true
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
    "! creating a new CR branch and committing all object sources + JSON artifacts.
    "! Pass IT_EXISTING_PATHS from the target branch to reconcile add/edit/delete.
    METHODS build_git_push_payload
      IMPORTING
        is_diff            TYPE zif_ado_cts_types=>ty_transport_diff
        iv_base_object_id  TYPE string
        iv_branch_name     TYPE string
        it_existing_paths  TYPE zif_ado_cts_types=>ty_string_tab OPTIONAL
      RETURNING
        VALUE(rs_push_req) TYPE zif_ado_cts_types=>ty_ado_push_req
      RAISING
        zcx_ado_cts_error.

    "! Builds the Azure DevOps Pull Request payload with Markdown diff summary
    "! and machine-readable CR correlation tags for Step 3 pipelines.
    METHODS build_pull_request_payload
      IMPORTING
        is_diff          TYPE zif_ado_cts_types=>ty_transport_diff
        iv_source_branch TYPE string
        iv_target_branch TYPE string DEFAULT zif_ado_cts_types=>gc_default_branch
      RETURNING
        VALUE(rs_pr_req) TYPE zif_ado_cts_types=>ty_ado_pr_req.

    "! Derives a valid Git repository or branch segment from an SAP identifier.
    CLASS-METHODS sanitize_git_name
      IMPORTING
        iv_raw              TYPE clike
      RETURNING
        VALUE(rv_sanitized) TYPE string.

    "! Persists the CR <-> Pull Request link in ZADO_CR_PR_MAP and attempts to
    "! record the PR reference in transport attributes (E070A) for SE09 visibility.
    METHODS save_cr_pr_link
      IMPORTING
        is_map           TYPE zado_cr_pr_map
        iv_write_tr_attr TYPE abap_bool DEFAULT abap_true
      RAISING
        zcx_ado_cts_error.

    "! Looks up the CR mapping record using the ADO Repository ID and PR ID.
    METHODS find_cr_by_pr
      IMPORTING
        iv_repo_id    TYPE char64
        iv_pr_id      TYPE i
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_e071_key,
        pgmid    TYPE pgmid,
        object   TYPE trobjtype,
        obj_name TYPE sobj_name,
      END OF ty_e071_key,
      ty_e071_keys TYPE SORTED TABLE OF ty_e071_key
        WITH UNIQUE KEY pgmid object obj_name,

      ty_int_tab TYPE STANDARD TABLE OF i WITH EMPTY KEY.

    METHODS collect_transport_objects
      IMPORTING
        iv_trkorr         TYPE trkorr
      RETURNING
        VALUE(rt_objects) TYPE ty_e071_keys.

    METHODS build_single_object_diff
      IMPORTING
        is_obj              TYPE ty_e071_key
      RETURNING
        VALUE(rs_obj_diff)  TYPE zif_ado_cts_types=>ty_object_diff.

    METHODS read_object_versions
      IMPORTING
        iv_object       TYPE trobjtype
        iv_obj_name     TYPE sobj_name
      EXPORTING
        et_old_lines    TYPE zif_ado_cts_types=>ty_string_tab
        et_new_lines    TYPE zif_ado_cts_types=>ty_string_tab
        ev_old_version  TYPE versno
        ev_new_version  TYPE versno
        ev_deleted      TYPE abap_bool.

    METHODS read_active_source
      IMPORTING
        iv_object       TYPE trobjtype
        iv_obj_name     TYPE sobj_name
      RETURNING
        VALUE(rt_lines) TYPE zif_ado_cts_types=>ty_string_tab.

    METHODS map_object_to_vrsd_type
      IMPORTING
        iv_object          TYPE trobjtype
        iv_obj_name        TYPE sobj_name
      EXPORTING
        ev_vrsd_type       TYPE versobjtyp
        ev_vrsd_name       TYPE versobjnam.

    METHODS build_repo_file_path
      IMPORTING
        iv_devclass    TYPE devclass
        iv_object      TYPE trobjtype
        iv_obj_name    TYPE sobj_name
      RETURNING
        VALUE(rv_path) TYPE string.

    METHODS join_lines
      IMPORTING
        it_lines       TYPE zif_ado_cts_types=>ty_string_tab
      RETURNING
        VALUE(rv_text) TYPE string.

    METHODS write_transport_attribute
      IMPORTING
        iv_trkorr    TYPE trkorr
        iv_attribute TYPE trattr
        iv_value     TYPE trvalue.

ENDCLASS.

CLASS zcl_ado_cts_diff_utils IMPLEMENTATION.

  METHOD build_transport_diff.
    SELECT SINGLE trkorr, trfunction, as4user, as4date, as4time
      FROM e070
      WHERE trkorr = @iv_trkorr
      INTO @DATA(ls_e070).

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message = |Change request { iv_trkorr } was not found in E070.|
        iv_trkorr  = iv_trkorr ).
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

    DATA(lv_timestamp) = |{ ls_e070-as4date DATE = ISO }T{ ls_e070-as4time TIME = ISO }Z|.

    rs_diff = VALUE #(
      trkorr        = ls_e070-trkorr
      trfunction    = ls_e070-trfunction
      description   = lv_description
      owner         = ls_e070-as4user
      source_system = sy-sysid
      sap_project   = resolve_sap_project( iv_trkorr )
      exported_at   = lv_timestamp ).

    DATA(lt_objects) = collect_transport_objects( iv_trkorr ).

    LOOP AT lt_objects INTO DATA(ls_obj).
      DATA(ls_obj_diff) = build_single_object_diff( ls_obj ).
      APPEND ls_obj_diff TO rs_diff-objects.
      rs_diff-total_added   += ls_obj_diff-added_count.
      rs_diff-total_removed += ls_obj_diff-removed_count.
    ENDLOOP.

    rs_diff-object_count = lines( rs_diff-objects ).
  ENDMETHOD.

  METHOD collect_transport_objects.
    DATA lt_trkorrs TYPE STANDARD TABLE OF trkorr WITH EMPTY KEY.

    " Include both the main CR and all child tasks (STRKORR = iv_trkorr)
    APPEND iv_trkorr TO lt_trkorrs.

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
      " Normalize LIMU sub-objects (e.g. METH/CPUB/REPS) up to parent R3TR where appropriate
      DATA(ls_key) = VALUE ty_e071_key(
        pgmid    = ls_raw-pgmid
        object   = ls_raw-object
        obj_name = ls_raw-obj_name ).

      IF ls_key-pgmid = 'LIMU' AND ( ls_key-object = 'CPUB'
                                  OR ls_key-object = 'CPRI'
                                  OR ls_key-object = 'CPRO'
                                  OR ls_key-object = 'METH'
                                  OR ls_key-object = 'CLSD' ).
        ls_key-pgmid    = 'R3TR'.
        ls_key-object   = 'CLAS'.
        ls_key-obj_name = ls_raw-obj_name(30).
      ENDIF.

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

    DATA(lv_change_type) = COND string(
      WHEN lv_deleted = abap_true
        THEN zif_ado_cts_types=>gc_change_type-delete
      WHEN lt_old_lines IS INITIAL
        THEN zif_ado_cts_types=>gc_change_type-add
      ELSE zif_ado_cts_types=>gc_change_type-edit ).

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

    rs_obj_diff = VALUE #(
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
    DATA lt_vrsd      TYPE STANDARD TABLE OF vrsd.
    DATA lt_old_reps  TYPE STANDARD TABLE OF abaptxt255.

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

        " Find the previous historical version (skipping active version '00000' and latest)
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
            et_old_lines = VALUE #( FOR ls_r IN lt_old_reps ( CONV string( ls_r-line ) ) ).
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.

    IF et_new_lines IS INITIAL AND et_old_lines IS NOT INITIAL.
      ev_deleted = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD read_active_source.
    DATA lt_source TYPE STANDARD TABLE OF string.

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
        " Fallback: collect public/protected/private/method includes if classpool is minimal
        IF lines( lt_source ) <= 5.
          DATA(lt_includes) = cl_oo_classname_service=>get_all_class_includes( lv_clsname ).
          CLEAR lt_source.
          LOOP AT lt_includes INTO DATA(lv_inc).
            DATA lt_inc_src TYPE STANDARD TABLE OF string.
            READ REPORT lv_inc INTO lt_inc_src.
            IF sy-subrc = 0.
              APPEND |"*--- Include: { lv_inc } ---| TO lt_source.
              APPEND LINES OF lt_inc_src TO lt_source.
            ENDIF.
          ENDLOOP.
        ENDIF.
        rt_lines = lt_source.

      WHEN 'FUNC'.
        DATA lv_pname   TYPE progname.
        DATA lv_include TYPE progname.
        SELECT SINGLE pname, include
          FROM tfdir
          WHERE funcname = @iv_obj_name
          INTO ( @lv_pname, @lv_include ).
        IF sy-subrc = 0 AND strlen( lv_pname ) > 4.
          DATA(lv_func_inc) = CONV progname( |{ lv_pname+3 }U{ lv_include }| ).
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
        DATA lt_dd03p TYPE STANDARD TABLE OF dd03p.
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
          APPEND |@EndUserText.label : '{ ls_dd02v-ddtext }'| TO rt_lines.
          APPEND |define table { iv_obj_name CASE = LOWER } \{| TO rt_lines.
          LOOP AT lt_dd03p INTO DATA(ls_fld).
            DATA(lv_key) = COND string( WHEN ls_fld-keyflag = abap_true THEN 'key ' ELSE '' ).
            APPEND |  { lv_key }{ ls_fld-fieldname CASE = LOWER } : { ls_fld-rollname CASE = LOWER };| TO rt_lines.
          ENDLOOP.
          APPEND |\}| TO rt_lines.
        ENDIF.

      WHEN OTHERS.
        " Non-source metadata object: emit deterministic descriptor for auditability
        APPEND |* SAP Transport Object Descriptor| TO rt_lines.
        APPEND |* Type: { iv_object } / Name: { iv_obj_name }| TO rt_lines.
    ENDCASE.
  ENDMETHOD.

  METHOD map_object_to_vrsd_type.
    CLEAR: ev_vrsd_type, ev_vrsd_name.
    CASE iv_object.
      WHEN 'PROG' OR 'REPS'.
        ev_vrsd_type = 'REPS'.
        ev_vrsd_name = iv_obj_name.
      WHEN 'CLAS'.
        ev_vrsd_type = 'CLSD'.
        ev_vrsd_name = iv_obj_name.
      WHEN 'INTF'.
        ev_vrsd_type = 'INTD'.
        ev_vrsd_name = iv_obj_name.
      WHEN 'FUNC'.
        ev_vrsd_type = 'FUNC'.
        ev_vrsd_name = iv_obj_name.
      WHEN 'TABL'.
        ev_vrsd_type = 'TABD'.
        ev_vrsd_name = iv_obj_name.
      WHEN 'DDLS'.
        ev_vrsd_type = 'DDLS'.
        ev_vrsd_name = iv_obj_name.
    ENDCASE.
  ENDMETHOD.

  METHOD compute_line_diff.
    CLEAR: et_diff_lines, ev_unified_diff, ev_added, ev_removed.

    DATA(lv_m) = lines( it_old_lines ).
    DATA(lv_n) = lines( it_new_lines ).

    " Guard for very large files: emit clean delete/add summary instead of O(M*N) matrix
    IF lv_m > gc_max_lcs_lines OR lv_n > gc_max_lcs_lines.
      LOOP AT it_old_lines INTO DATA(lv_old_big).
        APPEND VALUE #( op = '-' old_line_no = sy-tabix content = lv_old_big ) TO et_diff_lines.
        ev_removed += 1.
      ENDLOOP.
      LOOP AT it_new_lines INTO DATA(lv_new_big).
        APPEND VALUE #( op = '+' new_line_no = sy-tabix content = lv_new_big ) TO et_diff_lines.
        ev_added += 1.
      ENDLOOP.
    ELSE.
      " Build flattened (M+1) x (N+1) LCS DP table
      DATA(lv_cols) = lv_n + 1.
      DATA lt_dp TYPE ty_int_tab.
      DO ( lv_m + 1 ) * lv_cols TIMES.
        APPEND 0 TO lt_dp.
      ENDDO.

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

      " Backtrack from (1, 1) to emit ordered diff operations
      lv_i = 1.
      lv_j = 1.
      WHILE lv_i <= lv_m OR lv_j <= lv_n.
        IF lv_i <= lv_m AND lv_j <= lv_n AND it_old_lines[ lv_i ] = it_new_lines[ lv_j ].
          APPEND VALUE #(
            op          = ' '
            old_line_no = lv_i
            new_line_no = lv_j
            content     = it_new_lines[ lv_j ] ) TO et_diff_lines.
          lv_i += 1.
          lv_j += 1.
        ELSEIF lv_j <= lv_n AND ( lv_i > lv_m
          OR lt_dp[ ( lv_i - 1 ) * lv_cols + ( lv_j + 1 ) ] >= lt_dp[ lv_i * lv_cols + lv_j ] ).
          APPEND VALUE #(
            op          = '+'
            new_line_no = lv_j
            content     = it_new_lines[ lv_j ] ) TO et_diff_lines.
          ev_added += 1.
          lv_j += 1.
        ELSE.
          APPEND VALUE #(
            op          = '-'
            old_line_no = lv_i
            content     = it_old_lines[ lv_i ] ) TO et_diff_lines.
          ev_removed += 1.
          lv_i += 1.
        ENDIF.
      ENDWHILE.
    ENDIF.

    " Render standard unified diff header + changed lines
    DATA(lv_label) = COND string( WHEN iv_file_label IS NOT INITIAL THEN iv_file_label ELSE 'object.abap' ).
    DATA(lt_patch) = VALUE zif_ado_cts_types=>ty_string_tab(
      ( |--- a{ lv_label }| )
      ( |+++ b{ lv_label }| )
      ( |@@ -1,{ lv_m } +1,{ lv_n } @@| ) ).

    LOOP AT et_diff_lines INTO DATA(ls_dl).
      APPEND |{ ls_dl-op }{ ls_dl-content }| TO lt_patch.
    ENDLOOP.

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
      CATCH cx_root INTO DATA(lx_err).
        zcx_ado_cts_error=>raise_with_text(
          iv_message  = |Failed to deserialize JSON payload: { lx_err->get_text( ) }|
          io_previous = lx_err ).
    ENDTRY.
  ENDMETHOD.

  METHOD resolve_sap_project.
    " Priority 1: Explicit SAP CTS Project assigned to the Change Request
    SELECT SINGLE reference
      FROM e070a
      WHERE trkorr    = @iv_trkorr
        AND attribute = @zif_ado_cts_types=>gc_attr_cts_project
      INTO @DATA(lv_cts_proj).

    IF sy-subrc = 0 AND lv_cts_proj IS NOT INITIAL.
      rv_sap_project = CONV trkorr_p( lv_cts_proj ).
      RETURN.
    ENDIF.

    " Priority 2: Derive from the root package of objects contained in the CR
    DATA(lt_objects) = collect_transport_objects( iv_trkorr ).
    LOOP AT lt_objects INTO DATA(ls_obj).
      SELECT SINGLE devclass
        FROM tadir
        WHERE pgmid    = @ls_obj-pgmid
          AND object   = @ls_obj-object
          AND obj_name = @ls_obj-obj_name
        INTO @DATA(lv_pkg).

      IF sy-subrc = 0 AND lv_pkg IS NOT INITIAL AND lv_pkg <> '$TMP'.
        " Walk up to the top-level parent package (SAP Project package)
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

    " Priority 3: Fallback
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
        WHERE sap_project = @zif_ado_cts_types=>gc_wildcard_project
          AND active      = @abap_true
        INTO @rs_config.
    ENDIF.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message = |No active configuration in ZADO_PROJ_CFG for SAP project '{ iv_sap_project }' or wildcard '*'.| ).
    ENDIF.

    IF rs_config-default_branch IS INITIAL.
      rs_config-default_branch = zif_ado_cts_types=>gc_default_branch.
    ENDIF.

    IF rs_config-ado_repo_name IS INITIAL.
      rs_config-ado_repo_name = |sap-{ sanitize_git_name( iv_sap_project ) }|.
    ENDIF.
  ENDMETHOD.

  METHOD build_git_push_payload.
    DATA lt_changes  TYPE zif_ado_cts_types=>ty_ado_changes.
    DATA lt_existing TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.

    LOOP AT it_existing_paths INTO DATA(lv_existing_path).
      INSERT lv_existing_path INTO TABLE lt_existing.
    ENDLOOP.

    " 1. Add source file changes for each object in the CR, reconciling against Git state
    LOOP AT is_diff-objects INTO DATA(ls_obj).
      DATA(lv_exists_in_git) = xsdbool( line_exists( lt_existing[ table_line = ls_obj-file_path ] ) ).

      DATA(lv_git_change_type) = COND string(
        WHEN ls_obj-change_type = zif_ado_cts_types=>gc_change_type-delete
          THEN COND #( WHEN lv_exists_in_git = abap_true
                       THEN zif_ado_cts_types=>gc_change_type-delete
                       ELSE '' )
        WHEN it_existing_paths IS SUPPLIED
          THEN COND #( WHEN lv_exists_in_git = abap_true
                       THEN zif_ado_cts_types=>gc_change_type-edit
                       ELSE zif_ado_cts_types=>gc_change_type-add )
        ELSE ls_obj-change_type ).

      IF lv_git_change_type IS INITIAL.
        CONTINUE.
      ENDIF.

      DATA(ls_change) = VALUE zif_ado_cts_types=>ty_ado_change(
        change_type = lv_git_change_type
        item        = VALUE #( path = ls_obj-file_path ) ).

      IF lv_git_change_type <> zif_ado_cts_types=>gc_change_type-delete.
        ls_change-new_content = VALUE #(
          content      = ls_obj-current_source
          content_type = 'rawtext' ).
      ENDIF.

      APPEND ls_change TO lt_changes.
    ENDLOOP.

    " 2. Add machine-readable transport manifest.json & full diff.json
    DATA(ls_manifest)     = CORRESPONDING zif_ado_cts_types=>ty_transport_manifest( is_diff ).
    DATA(lv_tr_lower)     = sanitize_git_name( is_diff-trkorr ).
    DATA(lv_manifest_pth) = |/transports/{ lv_tr_lower }/manifest.json|.
    DATA(lv_diff_pth)     = |/transports/{ lv_tr_lower }/diff.json|.

    APPEND VALUE #(
      change_type = COND #(
        WHEN line_exists( lt_existing[ table_line = lv_manifest_pth ] )
          THEN zif_ado_cts_types=>gc_change_type-edit
        ELSE zif_ado_cts_types=>gc_change_type-add )
      item        = VALUE #( path = lv_manifest_pth )
      new_content = VALUE #(
        content      = serialize_to_json( i_data = ls_manifest )
        content_type = 'rawtext' ) ) TO lt_changes.

    APPEND VALUE #(
      change_type = COND #(
        WHEN line_exists( lt_existing[ table_line = lv_diff_pth ] )
          THEN zif_ado_cts_types=>gc_change_type-edit
        ELSE zif_ado_cts_types=>gc_change_type-add )
      item        = VALUE #( path = lv_diff_pth )
      new_content = VALUE #(
        content      = serialize_to_json( i_data = is_diff )
        content_type = 'rawtext' ) ) TO lt_changes.

    rs_push_req = VALUE #(
      ref_updates = VALUE #( (
        name          = |refs/heads/{ iv_branch_name }|
        old_object_id = iv_base_object_id ) )
      commits     = VALUE #( (
        comment = |[{ is_diff-trkorr }] { is_diff-description } (SAP Project: { is_diff-sap_project })|
        changes = lt_changes ) ) ).
  ENDMETHOD.

  METHOD build_pull_request_payload.
    DATA(lt_md) = VALUE zif_ado_cts_types=>ty_string_tab(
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
      ( |\| :--- \| :--- \| :--- \| :--- \| ---: \| ---: \|| ) ).

    LOOP AT is_diff-objects INTO DATA(ls_obj).
      APPEND |\| { ls_obj-object } \| `{ ls_obj-obj_name }` \| `{ ls_obj-devclass }` \| { ls_obj-change_type } \| +{ ls_obj-added_count } \| -{ ls_obj-removed_count } \|| TO lt_md.
    ENDLOOP.

    APPEND || TO lt_md.
    APPEND |<!-- SAP-CTS-METADATA -->| TO lt_md.
    APPEND |SAP-CR: { is_diff-trkorr }| TO lt_md.
    APPEND |SAP-PROJECT: { is_diff-sap_project }| TO lt_md.

    rs_pr_req = VALUE #(
      source_ref_name = |refs/heads/{ iv_source_branch }|
      target_ref_name = |refs/heads/{ iv_target_branch }|
      title           = |[{ is_diff-trkorr }] { is_diff-description }|
      description     = join_lines( lt_md )
      labels          = VALUE #(
        ( name = 'sap-cr' )
        ( name = |cr:{ sanitize_git_name( is_diff-trkorr ) }| )
        ( name = |project:{ sanitize_git_name( is_diff-sap_project ) }| ) ) ).
  ENDMETHOD.

  METHOD sanitize_git_name.
    DATA(lv_work) = to_lower( condense( CONV string( iv_raw ) ) ).
    REPLACE ALL OCCURRENCES OF REGEX '[^a-z0-9._-]+' IN lv_work WITH '-'.
    REPLACE ALL OCCURRENCES OF REGEX '-{2,}'         IN lv_work WITH '-'.
    SHIFT lv_work LEFT  DELETING LEADING  '-'.
    SHIFT lv_work RIGHT DELETING TRAILING '-'.
    rv_sanitized = COND #( WHEN lv_work IS NOT INITIAL THEN condense( lv_work ) ELSE 'default' ).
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
        iv_attribute = zif_ado_cts_types=>gc_attr_ado_pr_id
        iv_value     = CONV trvalue( |{ ls_db-ado_pr_id }| ) ).

      IF ls_db-ado_pr_url IS NOT INITIAL.
        write_transport_attribute(
          iv_trkorr    = ls_db-trkorr
          iv_attribute = zif_ado_cts_types=>gc_attr_ado_pr_url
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
    " Optional SE09/SE10 visibility: record PR reference in client-independent E070A.
    " ZADO_CR_PR_MAP remains the authoritative store for Step 3 lookups.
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
