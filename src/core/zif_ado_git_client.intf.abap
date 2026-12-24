INTERFACE zif_ado_git_client PUBLIC.

  METHODS ensure_repository
    IMPORTING
      iv_ado_project    TYPE zde_ado_project
      iv_repo_name      TYPE zde_ado_repo_name
      iv_sap_project    TYPE trkorr_p
      iv_default_branch TYPE zde_ado_branch DEFAULT zif_ado_cts_constants=>gc_default_branch
      iv_auto_create    TYPE zde_ado_flag   DEFAULT abap_true
    RETURNING
      VALUE(rs_repo)    TYPE zts_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS get_repository
    IMPORTING
      iv_ado_project TYPE zde_ado_project
      iv_repo_name   TYPE zde_ado_repo_name
    RETURNING
      VALUE(rs_repo) TYPE zts_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS create_repository
    IMPORTING
      iv_ado_project TYPE zde_ado_project
      iv_repo_name   TYPE zde_ado_repo_name
    RETURNING
      VALUE(rs_repo) TYPE zts_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS initialize_repository
    IMPORTING
      iv_ado_project      TYPE zde_ado_project
      iv_repo_id          TYPE zde_ado_repo_id
      iv_sap_project      TYPE trkorr_p
      iv_default_branch   TYPE zde_ado_branch DEFAULT zif_ado_cts_constants=>gc_default_branch
    RETURNING
      VALUE(rv_commit_id) TYPE zde_ado_commit_id
    RAISING
      zcx_ado_cts_error.

  METHODS get_branch_object_id
    IMPORTING
      iv_ado_project      TYPE zde_ado_project
      iv_repo_id          TYPE zde_ado_repo_id
      iv_branch_name      TYPE zde_ado_branch DEFAULT zif_ado_cts_constants=>gc_default_branch
      iv_allow_not_found  TYPE zde_ado_flag   DEFAULT abap_false
    RETURNING
      VALUE(rv_object_id) TYPE zde_ado_commit_id
    RAISING
      zcx_ado_cts_error.

  METHODS list_repo_paths
    IMPORTING
      iv_ado_project  TYPE zde_ado_project
      iv_repo_id      TYPE zde_ado_repo_id
      iv_branch_name  TYPE zde_ado_branch DEFAULT zif_ado_cts_constants=>gc_default_branch
    RETURNING
      VALUE(rt_paths) TYPE string_table
    RAISING
      zcx_ado_cts_error.

  METHODS push_changes
    IMPORTING
      iv_ado_project      TYPE zde_ado_project
      iv_repo_id          TYPE zde_ado_repo_id
      is_push_req         TYPE zts_ado_push_req
    RETURNING
      VALUE(rs_push_resp) TYPE zts_ado_push_resp
    RAISING
      zcx_ado_cts_error.

  METHODS create_pull_request
    IMPORTING
      iv_ado_project    TYPE zde_ado_project
      iv_repo_id        TYPE zde_ado_repo_id
      is_pr_req         TYPE zts_ado_pr_req
    RETURNING
      VALUE(rs_pr_resp) TYPE zts_ado_pr_resp
    RAISING
      zcx_ado_cts_error.

  METHODS get_pull_request
    IMPORTING
      iv_ado_project    TYPE zde_ado_project
      iv_repo_id        TYPE zde_ado_repo_id
      iv_pr_id          TYPE zde_ado_pr_id
    RETURNING
      VALUE(rs_pr_resp) TYPE zts_ado_pr_resp
    RAISING
      zcx_ado_cts_error.

ENDINTERFACE.
