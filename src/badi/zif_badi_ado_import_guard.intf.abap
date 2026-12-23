"! Kernel BAdI Interface (Enhancement Spot: ZES_ADO_TMS_IMPORT_GUARD / BAdI: ZBADI_ADO_IMPORT_GUARD)
"! Blocks STMS uploads/imports of code-related Workbench CRs ('K') unless their
"! linked Azure DevOps Pull Request is approved.
INTERFACE zif_badi_ado_import_guard PUBLIC.

  INTERFACES if_badi_interface.

  METHODS check_before_import
    IMPORTING
      iv_trkorr          TYPE trkorr
      iv_target_sys      TYPE tmssysnam OPTIONAL
    RETURNING
      VALUE(rs_approval) TYPE zts_ado_pr_approval
    RAISING
      zcx_ado_cts_error.

ENDINTERFACE.
