"! Core Promotion Orchestrator for Step 3 (DEV -> TEST Import after PR Merge)
"! Uses SE11 DDIC structures (ZTS_*), table types (ZTT_*), and data elements (ZDE_*).
CLASS zcl_ado_cts_promoter DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING
        io_diff_utils TYPE REF TO zcl_ado_cts_diff_utils OPTIONAL
        io_git_client TYPE REF TO zif_ado_git_client     OPTIONAL.

    METHODS promote_by_pull_request
      IMPORTING
        is_request       TYPE zts_ado_promotion_req
      RETURNING
        VALUE(rs_result) TYPE zts_ado_promotion_res
      RAISING
        zcx_ado_cts_error.

    METHODS get_promotion_status
      IMPORTING
        iv_trkorr        TYPE trkorr          OPTIONAL
        iv_repo_id       TYPE zde_ado_repo_id OPTIONAL
        iv_pr_id         TYPE zde_ado_pr_id   OPTIONAL
      RETURNING
        VALUE(rs_result) TYPE zts_ado_promotion_res
      RAISING
        zcx_ado_cts_error.

    METHODS list_promotions
      IMPORTING
        iv_sap_project    TYPE trkorr_p              OPTIONAL
        iv_import_status  TYPE zde_ado_import_status OPTIONAL
      RETURNING
        VALUE(rt_results) TYPE ztt_ado_promotion_res.

  PROTECTED SECTION.
    DATA mo_diff_utils TYPE REF TO zcl_ado_cts_diff_utils.
    DATA mo_git_client TYPE REF TO zif_ado_git_client.

    METHODS check_is_code_workbench_cr
      IMPORTING
        iv_trkorr            TYPE trkorr
      RETURNING
        VALUE(rv_is_code_wb) TYPE zde_ado_flag.

    METHODS load_mapping
      IMPORTING
        is_request    TYPE zts_ado_promotion_req
      RETURNING
        VALUE(rs_map) TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

    METHODS load_project_config
      IMPORTING
        iv_sap_project   TYPE trkorr_p
      RETURNING
        VALUE(rs_config) TYPE zado_proj_cfg
      RAISING
        zcx_ado_cts_error.

    METHODS save_mapping
      IMPORTING
        is_map TYPE zado_cr_pr_map
      RAISING
        zcx_ado_cts_error.

    METHODS execute_tms_import
      IMPORTING
        iv_trkorr        TYPE trkorr
        iv_target_sys    TYPE tmssysnam
        iv_target_client TYPE mandt
        iv_target_domain TYPE tmsdomnam    OPTIONAL
        iv_import_again  TYPE zde_ado_flag DEFAULT abap_false
      EXPORTING
        ev_return_code   TYPE zde_ado_import_rc
        ev_message       TYPE string
      RAISING
        zcx_ado_cts_error.

  PRIVATE SECTION.
    METHODS resolve_git_client
      IMPORTING
        iv_rfc_dest      TYPE rfcdest
      RETURNING
        VALUE(ro_client) TYPE REF TO zif_ado_git_client.

    METHODS map_to_result
      IMPORTING
        is_map           TYPE zado_cr_pr_map
      RETURNING
        VALUE(rs_result) TYPE zts_ado_promotion_res.

ENDCLASS.

CLASS zcl_ado_cts_promoter IMPLEMENTATION.

  METHOD constructor.
    mo_diff_utils = COND #(
      WHEN io_diff_utils IS BOUND THEN io_diff_utils
      ELSE NEW zcl_ado_cts_diff_utils( ) ).
    mo_git_client = io_git_client.
  ENDMETHOD.

  METHOD promote_by_pull_request.
    " 1. Resolve persisted CR <-> PR mapping and enforce code-related Workbench CR scope
    DATA(ls_map) = load_mapping( is_request ).

    IF check_is_code_workbench_cr( ls_map-trkorr ) = abap_false.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |CR { ls_map-trkorr } is not a code-related Workbench CR ('K') and cannot be promoted here.|
        iv_http_status = 400
        iv_error_code  = 'NOT_CODE_WORKBENCH_CR'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    IF is_request-trkorr IS NOT INITIAL AND is_request-trkorr <> ls_map-trkorr.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Requested CR '{ is_request-trkorr }' does not match PR #{ ls_map-ado_pr_id } |
                      && |(linked to '{ ls_map-trkorr }').|
        iv_http_status = 409
        iv_error_code  = 'TRKORR_PR_MISMATCH'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    " 2. Idempotency check: skip re-import if already imported unless ForceImport
    IF ls_map-import_status = zif_ado_cts_constants=>gc_import_status-imported
       AND is_request-force_import = abap_false.
      rs_result = map_to_result( ls_map ).
      rs_result-message = |CR { ls_map-trkorr } was already imported to { ls_map-target_sys } (RC={ ls_map-import_rc }).|.
      RETURN.
    ENDIF.

    " 3. Server-side Pull Request verification directly against Azure DevOps
    DATA(ls_cfg)    = load_project_config( ls_map-sap_project ).
    DATA(lo_client) = resolve_git_client( ls_cfg-rfc_destination ).

    DATA(ls_pr) = lo_client->get_pull_request(
      iv_ado_project = ls_map-ado_project
      iv_repo_id     = ls_map-ado_repo_id
      iv_pr_id       = ls_map-ado_pr_id ).

    DATA(lv_expected_branch) = COND zde_ado_branch(
      WHEN ls_cfg-default_branch IS NOT INITIAL
        THEN ls_cfg-default_branch
      ELSE zif_ado_cts_constants=>gc_default_branch ).

    DATA(ls_approval) = zcl_ado_cts_diff_utils=>evaluate_pr_approval(
      is_pr              = ls_pr
      iv_trkorr          = ls_map-trkorr
      iv_min_approvals   = ls_cfg-min_approvals
      iv_expected_target = lv_expected_branch ).

    IF ls_approval-is_approved = abap_false.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Blocked DEV -> TEST promotion: { ls_approval-reason }|
        iv_http_status = 412
        iv_error_code  = 'PR_NOT_APPROVED'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    DATA(lv_pr_status) = CONV zde_ado_pr_status( to_lower( condense( CONV string( ls_pr-status ) ) ) ).
    IF lv_pr_status <> zif_ado_cts_constants=>gc_pr_status-completed.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Pull Request #{ ls_map-ado_pr_id } is '{ ls_pr-status }' (must be 'completed' before TEST import).|
        iv_http_status = 412
        iv_error_code  = 'PR_NOT_COMPLETED'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    " 4. Determine & validate Target TEST System and Client
    DATA(lv_target_sys) = COND tmssysnam(
      WHEN is_request-target_system IS NOT INITIAL THEN is_request-target_system
      WHEN ls_map-target_sys        IS NOT INITIAL THEN ls_map-target_sys
      ELSE ls_cfg-target_sys ).

    DATA(lv_target_cli) = COND mandt(
      WHEN is_request-target_client IS NOT INITIAL THEN is_request-target_client
      WHEN ls_map-target_client     IS NOT INITIAL THEN ls_map-target_client
      ELSE ls_cfg-target_client ).

    IF lv_target_sys IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |No target TEST system configured for SAP project '{ ls_map-sap_project }'.|
        iv_http_status = 400
        iv_error_code  = 'TARGET_SYSTEM_MISSING'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    IF lv_target_sys = sy-sysid.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Refusing to promote CR { ls_map-trkorr } into its own source system '{ sy-sysid }'.|
        iv_http_status = 400
        iv_error_code  = 'TARGET_EQUALS_SOURCE'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.

    ls_map-pr_status     = zif_ado_cts_constants=>gc_pr_status-completed.
    ls_map-target_sys    = lv_target_sys.
    ls_map-target_client = lv_target_cli.

    " 5. Dry-run mode (verifies PR & config without invoking STMS)
    IF is_request-dry_run = abap_true.
      ls_map-import_status = zif_ado_cts_constants=>gc_import_status-verified.
      ls_map-last_message  = |Dry-run succeeded: PR #{ ls_map-ado_pr_id } verified; ready for { lv_target_sys }({ lv_target_cli }).|.
      save_mapping( ls_map ).
      rs_result = map_to_result( ls_map ).
      RETURN.
    ENDIF.

    " 6. Forward & import the CR from DEV to TEST via STMS
    execute_tms_import(
      EXPORTING
        iv_trkorr        = ls_map-trkorr
        iv_target_sys    = lv_target_sys
        iv_target_client = lv_target_cli
        iv_target_domain = ls_cfg-target_domain
        iv_import_again  = is_request-force_import
      IMPORTING
        ev_return_code   = DATA(lv_rc)
        ev_message       = DATA(lv_tms_msg) ).

    GET TIME STAMP FIELD DATA(lv_imported_at).
    ls_map-import_rc    = lv_rc.
    ls_map-imported_by  = sy-uname.
    ls_map-imported_at  = lv_imported_at.
    ls_map-last_message = CONV zde_ado_message( lv_tms_msg ).

    IF lv_rc <= 4.
      ls_map-import_status = zif_ado_cts_constants=>gc_import_status-imported.
      save_mapping( ls_map ).
      rs_result = map_to_result( ls_map ).
    ELSE.
      ls_map-import_status = zif_ado_cts_constants=>gc_import_status-failed.
      save_mapping( ls_map ).
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |STMS import of { ls_map-trkorr } into { lv_target_sys } failed (RC={ lv_rc }): { lv_tms_msg }|
        iv_http_status = 500
        iv_error_code  = 'STMS_IMPORT_FAILED'
        iv_trkorr      = ls_map-trkorr ).
    ENDIF.
  ENDMETHOD.

  METHOD get_promotion_status.
    DATA(ls_map) = load_mapping( VALUE zts_ado_promotion_req(
      trkorr          = iv_trkorr
      repository_id   = iv_repo_id
      pull_request_id = iv_pr_id ) ).

    rs_result = map_to_result( ls_map ).
  ENDMETHOD.

  METHOD list_promotions.
    DATA lt_maps              TYPE STANDARD TABLE OF zado_cr_pr_map WITH EMPTY KEY.
    DATA lt_sap_project_rng   TYPE RANGE OF trkorr_p.
    DATA lt_import_status_rng TYPE RANGE OF zde_ado_import_status.

    IF iv_sap_project IS NOT INITIAL.
      lt_sap_project_rng = VALUE #( ( sign = 'I' option = 'EQ' low = iv_sap_project ) ).
    ENDIF.

    IF iv_import_status IS NOT INITIAL.
      lt_import_status_rng = VALUE #( ( sign = 'I' option = 'EQ' low = iv_import_status ) ).
    ENDIF.

    SELECT *
      FROM zado_cr_pr_map
      WHERE sap_project   IN @lt_sap_project_rng
        AND import_status IN @lt_import_status_rng
      ORDER BY updated_at DESCENDING
      INTO TABLE @lt_maps.

    rt_results = VALUE ztt_ado_promotion_res(
      FOR ls_map IN lt_maps ( map_to_result( ls_map ) ) ).
  ENDMETHOD.

  METHOD check_is_code_workbench_cr.
    rv_is_code_wb = mo_diff_utils->is_code_workbench_cr( iv_trkorr ).
  ENDMETHOD.

  METHOD load_mapping.
    IF is_request-repository_id IS NOT INITIAL AND is_request-pull_request_id > 0.
      rs_map = mo_diff_utils->find_cr_by_pr(
        iv_repo_id = is_request-repository_id
        iv_pr_id   = is_request-pull_request_id ).
      RETURN.
    ENDIF.

    IF is_request-trkorr IS NOT INITIAL.
      SELECT SINGLE *
        FROM zado_cr_pr_map
        WHERE trkorr = @is_request-trkorr
        INTO @rs_map.
      IF sy-subrc = 0.
        RETURN.
      ENDIF.
    ENDIF.

    zcx_ado_cts_error=>raise_with_text(
      iv_message     = |Provide either (RepositoryId + PullRequestId) or a mapped Trkorr.|
      iv_http_status = 404
      iv_error_code  = 'CR_MAPPING_NOT_FOUND'
      iv_trkorr      = is_request-trkorr ).
  ENDMETHOD.

  METHOD load_project_config.
    rs_config = mo_diff_utils->get_project_config( iv_sap_project ).
  ENDMETHOD.

  METHOD save_mapping.
    mo_diff_utils->save_cr_pr_link(
      is_map           = is_map
      iv_write_tr_attr = abap_false ).
  ENDMETHOD.

  METHOD execute_tms_import.
    DATA ls_fwd_exc TYPE stmscalert.
    DATA ls_imp_exc TYPE stmscalert.
    DATA lv_tp_rc   TYPE stpa-retcode.

    CLEAR: ev_return_code, ev_message.

    CALL FUNCTION 'TMS_MGR_FORWARD_TR_REQUEST'
      EXPORTING
        iv_request                 = iv_trkorr
        iv_target                  = iv_target_sys
        iv_tardom                  = iv_target_domain
        iv_tarcli                  = iv_target_client
        iv_import_again            = iv_import_again
        iv_monitor                 = abap_false
        iv_verbose                 = abap_false
      IMPORTING
        es_exception               = ls_fwd_exc
      EXCEPTIONS
        read_config_failed         = 1
        table_of_requests_is_empty = 2
        OTHERS                     = 3.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |TMS_MGR_FORWARD_TR_REQUEST failed for { iv_trkorr } -> { iv_target_sys } (subrc={ sy-subrc }).|
        iv_http_status = 500
        iv_error_code  = 'STMS_FORWARD_FAILED'
        iv_trkorr      = iv_trkorr ).
    ENDIF.

    CALL FUNCTION 'TMS_MGR_IMPORT_TR_REQUEST'
      EXPORTING
        iv_system                  = iv_target_sys
        iv_domain                  = iv_target_domain
        iv_request                 = iv_trkorr
        iv_client                  = iv_target_client
        iv_import_again            = iv_import_again
        iv_ignore_originality      = abap_true
        iv_ignore_repairs          = abap_true
        iv_ignore_transtype        = abap_false
        iv_ignore_tabletype        = abap_false
        iv_ignore_qaflag           = abap_false
        iv_ignore_predec           = abap_false
        iv_ignore_cvers            = abap_true
        iv_subset                  = abap_true
        iv_offline                 = abap_false
        iv_feedback                = abap_true
        iv_monitor                 = abap_false
        iv_force                   = abap_false
        iv_verbose                 = abap_false
      IMPORTING
        ev_tp_ret_code             = lv_tp_rc
        es_exception               = ls_imp_exc
      EXCEPTIONS
        read_config_failed         = 1
        table_of_requests_is_empty = 2
        OTHERS                     = 3.

    IF sy-subrc <> 0.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |TMS_MGR_IMPORT_TR_REQUEST call failed (subrc={ sy-subrc }, msg={ ls_imp_exc-text }).|
        iv_http_status = 500
        iv_error_code  = 'STMS_CALL_FAILED'
        iv_trkorr      = iv_trkorr ).
    ENDIF.

    ev_return_code = CONV zde_ado_import_rc( lv_tp_rc ).
    ev_message     = COND string(
      WHEN ls_imp_exc-text IS NOT INITIAL
        THEN |{ ls_imp_exc-text } (tp RC={ ev_return_code })|
      WHEN ev_return_code = 0
        THEN |Imported CR { iv_trkorr } into { iv_target_sys } client { iv_target_client } with RC=0.|
      WHEN ev_return_code <= 4
        THEN |Imported CR { iv_trkorr } into { iv_target_sys } client { iv_target_client } with warnings (RC={ ev_return_code }).|
      ELSE |Import of CR { iv_trkorr } into { iv_target_sys } ended with errors (RC={ ev_return_code }).| ).
  ENDMETHOD.

  METHOD resolve_git_client.
    ro_client = COND #(
      WHEN mo_git_client IS BOUND THEN mo_git_client
      ELSE NEW zcl_ado_git_client( iv_rfc_destination = iv_rfc_dest ) ).
  ENDMETHOD.

  METHOD map_to_result.
    rs_result = VALUE zts_ado_promotion_res(
      trkorr          = is_map-trkorr
      sap_project     = is_map-sap_project
      pull_request_id = is_map-ado_pr_id
      repository_id   = is_map-ado_repo_id
      repository_name = is_map-ado_repo_name
      pr_status       = is_map-pr_status
      target_system   = is_map-target_sys
      target_client   = is_map-target_client
      import_status   = is_map-import_status
      return_code     = is_map-import_rc
      message         = is_map-last_message
      imported_at     = is_map-imported_at ).
  ENDMETHOD.

ENDCLASS.
