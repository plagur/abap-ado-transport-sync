"! Global Constants for SAP CTS <-> Azure DevOps Git Integration
"! All structured types live in SE11 DDIC (ZTS_*, ZTT_*, ZDE_*, ZD_*).
INTERFACE zif_ado_cts_constants PUBLIC.

  CONSTANTS:
    gc_api_version      TYPE string            VALUE '7.1',
    gc_zero_oid         TYPE zde_ado_commit_id VALUE '0000000000000000000000000000000000000000',
    gc_default_branch   TYPE zde_ado_branch    VALUE 'main',
    gc_attr_cts_project TYPE trattr            VALUE 'SAP_CTS_PROJECT',
    gc_attr_ado_pr_id   TYPE trattr            VALUE 'ZADO_PR_ID',
    gc_attr_ado_pr_url  TYPE trattr            VALUE 'ZADO_PR_URL',
    gc_wildcard_project TYPE trkorr_p          VALUE '*',
    gc_max_lcs_lines    TYPE i                 VALUE 1500.

  CONSTANTS:
    BEGIN OF gc_change_type,
      add    TYPE zde_ado_change_type VALUE 'add',
      edit   TYPE zde_ado_change_type VALUE 'edit',
      delete TYPE zde_ado_change_type VALUE 'delete',
    END OF gc_change_type,

    BEGIN OF gc_pr_status,
      active    TYPE zde_ado_pr_status VALUE 'active',
      completed TYPE zde_ado_pr_status VALUE 'completed',
      abandoned TYPE zde_ado_pr_status VALUE 'abandoned',
    END OF gc_pr_status,

    BEGIN OF gc_import_status,
      pending  TYPE zde_ado_import_status VALUE 'PENDING',
      verified TYPE zde_ado_import_status VALUE 'VERIFIED',
      imported TYPE zde_ado_import_status VALUE 'IMPORTED',
      failed   TYPE zde_ado_import_status VALUE 'FAILED',
      skipped  TYPE zde_ado_import_status VALUE 'SKIPPED',
    END OF gc_import_status.

ENDINTERFACE.
