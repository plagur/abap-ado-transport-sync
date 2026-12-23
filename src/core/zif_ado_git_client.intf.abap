INTERFACE zif_ado_git_client PUBLIC.

  METHODS ensure_repository
    IMPORTING
      iv_ado_project    TYPE string
      iv_repo_name      TYPE string
      iv_sap_project    TYPE trkorr_p
      iv_default_branch TYPE string    DEFAULT zif_ado_cts_types=>gc_default_branch
      iv_auto_create    TYPE abap_bool DEFAULT abap_true
    RETURNING
      VALUE(rs_repo)    TYPE zif_ado_cts_types=>ty_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS get_repository
    IMPORTING
      iv_ado_project TYPE string
      iv_repo_name   TYPE string
    RETURNING
      VALUE(rs_repo) TYPE zif_ado_cts_types=>ty_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS create_repository
    IMPORTING
      iv_ado_project TYPE string
      iv_repo_name   TYPE string
    RETURNING
      VALUE(rs_repo) TYPE zif_ado_cts_types=>ty_ado_repo
    RAISING
      zcx_ado_cts_error.

  METHODS initialize_repository
    IMPORTING
      iv_ado_project      TYPE string
      iv_repo_id          TYPE string
      iv_sap_project      TYPE trkorr_p
      iv_default_branch   TYPE string DEFAULT zif_ado_cts_types=>gc_default_branch
    RETURNING
      VALUE(rv_commit_id) TYPE string
    RAISING
      zcx_ado_cts_error.

  METHODS get_branch_object_id
    IMPORTING
      iv_ado_project      TYPE string
      iv_repo_id          TYPE string
      iv_branch_name      TYPE string DEFAULT zif_ado_cts_types=>gc_default_branch
    RETURNING
      VALUE(rv_object_id) TYPE string
    RAISING
      zcx_ado_cts_error.

  METHODS list_repo_paths
    IMPORTING
      iv_ado_project  TYPE string
      iv_repo_id      TYPE string
      iv_branch_name  TYPE string DEFAULT zif_ado_cts_types=>gc_default_branch
    RETURNING
      VALUE(rt_paths) TYPE zif_ado_cts_types=>ty_string_tab
    RAISING
      zcx_ado_cts_error.

  METHODS push_changes
    IMPORTING
      iv_ado_project      TYPE string
      iv_repo_id          TYPE string
      is_push_req         TYPE zif_ado_cts_types=>ty_ado_push_req
    RETURNING
      VALUE(rs_push_resp) TYPE zif_ado_cts_types=>ty_ado_push_resp
    RAISING
      zcx_ado_cts_error.

  METHODS create_pull_request
    IMPORTING
      iv_ado_project    TYPE string
      iv_repo_id        TYPE string
      is_pr_req         TYPE zif_ado_cts_types=>ty_ado_pr_req
    RETURNING
      VALUE(rs_pr_resp) TYPE zif_ado_cts_types=>ty_ado_pr_resp
    RAISING
      zcx_ado_cts_error.

  METHODS get_pull_request
    IMPORTING
      iv_ado_project    TYPE string
      iv_repo_id        TYPE string
      iv_pr_id          TYPE i
    RETURNING
      VALUE(rs_pr_resp) TYPE zif_ado_cts_types=>ty_ado_pr_resp
    RAISING
      zcx_ado_cts_error.

ENDINTERFACE.
