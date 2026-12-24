"* use this source file for any type of declarations (class
"* definitions, interfaces or type declarations) you need for
"* components in the private section
CLASS lcl_git_client_double DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_ado_git_client.

    DATA mv_repo_created    TYPE zde_ado_flag.
    DATA mv_pr_create_count TYPE i.
    DATA mv_pr_status       TYPE zde_ado_pr_status VALUE zif_ado_cts_constants=>gc_pr_status-completed.
    DATA mv_pr_target_ref   TYPE string            VALUE 'refs/heads/main'.
    DATA mv_cr_branch_oid   TYPE zde_ado_commit_id.
    DATA mt_reviewers       TYPE ztt_ado_pr_reviewer.
    DATA ms_last_push       TYPE zts_ado_push_req.
    DATA ms_last_pr_req     TYPE zts_ado_pr_req.
    DATA mt_existing_paths  TYPE string_table.
ENDCLASS.

CLASS lcl_release_badi_double DEFINITION
  INHERITING FROM zcl_im_ado_cts_release
  FINAL.

  PUBLIC SECTION.
    DATA ms_existing_map TYPE zado_cr_pr_map.

  PROTECTED SECTION.
    METHODS load_existing_cr_mapping REDEFINITION.
ENDCLASS.

CLASS lcl_promoter_double DEFINITION
  INHERITING FROM zcl_ado_cts_promoter
  FINAL.

  PUBLIC SECTION.
    DATA mv_is_code_wb TYPE zde_ado_flag VALUE abap_true.
    DATA ms_stored_map TYPE zado_cr_pr_map.
    DATA ms_stored_cfg TYPE zado_proj_cfg.
    DATA mv_tms_called TYPE zde_ado_flag.
    DATA mv_tms_rc     TYPE zde_ado_import_rc VALUE 0.

  PROTECTED SECTION.
    METHODS check_is_code_workbench_cr REDEFINITION.
    METHODS load_mapping               REDEFINITION.
    METHODS load_project_config        REDEFINITION.
    METHODS save_mapping               REDEFINITION.
    METHODS execute_tms_import         REDEFINITION.
ENDCLASS.

CLASS lcl_pr_guard_double DEFINITION
  INHERITING FROM zcl_im_ado_pr_guard
  FINAL.

  PUBLIC SECTION.
    DATA mv_is_code_wb TYPE zde_ado_flag VALUE abap_true.
    DATA ms_stored_map TYPE zado_cr_pr_map.
    DATA ms_stored_cfg TYPE zado_proj_cfg.

  PROTECTED SECTION.
    METHODS check_is_code_workbench_cr REDEFINITION.
    METHODS load_cr_mapping            REDEFINITION.
    METHODS load_project_config        REDEFINITION.
ENDCLASS.
