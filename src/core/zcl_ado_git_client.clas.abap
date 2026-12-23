CLASS zcl_ado_git_client DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_ado_git_client.

    METHODS constructor
      IMPORTING
        iv_rfc_destination TYPE rfcdest
        iv_api_version     TYPE string DEFAULT zif_ado_cts_types=>gc_api_version.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_http_response,
        status_code TYPE i,
        reason      TYPE string,
        body        TYPE string,
      END OF ty_http_response.

    DATA mv_rfc_dest    TYPE rfcdest.
    DATA mv_api_version TYPE string.

    METHODS send_request
      IMPORTING
        iv_method          TYPE string
        iv_uri             TYPE string
        iv_body            TYPE string    OPTIONAL
        iv_allow_not_found TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(rs_resp)     TYPE ty_http_response
      RAISING
        zcx_ado_cts_error.

    METHODS escape_segment
      IMPORTING
        iv_segment        TYPE string
      RETURNING
        VALUE(rv_escaped) TYPE string.

ENDCLASS.

CLASS zcl_ado_git_client IMPLEMENTATION.

  METHOD constructor.
    mv_rfc_dest    = iv_rfc_destination.
    mv_api_version = iv_api_version.
  ENDMETHOD.

  METHOD zif_ado_git_client~ensure_repository.
    DATA(lv_branch) = COND string(
      WHEN iv_default_branch IS NOT INITIAL
        THEN iv_default_branch
      ELSE zif_ado_cts_types=>gc_default_branch ).

    rs_repo = zif_ado_git_client~get_repository(
      iv_ado_project = iv_ado_project
      iv_repo_name   = iv_repo_name ).

    IF rs_repo-id IS INITIAL.
      IF iv_auto_create = abap_false.
        zcx_ado_cts_error=>raise_with_text(
          iv_message     = |Azure DevOps repository '{ iv_repo_name }' not found and auto-creation is disabled.|
          iv_http_status = 404
          iv_error_code  = 'REPO_NOT_FOUND' ).
      ENDIF.

      rs_repo = zif_ado_git_client~create_repository(
        iv_ado_project = iv_ado_project
        iv_repo_name   = iv_repo_name ).

      zif_ado_git_client~initialize_repository(
        iv_ado_project    = iv_ado_project
        iv_repo_id        = rs_repo-id
        iv_sap_project    = iv_sap_project
        iv_default_branch = lv_branch ).

      rs_repo-default_branch = |refs/heads/{ lv_branch }|.
      RETURN.
    ENDIF.

    " If the repo exists but has no commits yet, bootstrap the default branch
    IF rs_repo-size = 0 OR rs_repo-default_branch IS INITIAL.
      zif_ado_git_client~initialize_repository(
        iv_ado_project    = iv_ado_project
        iv_repo_id        = rs_repo-id
        iv_sap_project    = iv_sap_project
        iv_default_branch = lv_branch ).
      rs_repo-default_branch = |refs/heads/{ lv_branch }|.
    ENDIF.
  ENDMETHOD.

  METHOD zif_ado_git_client~get_repository.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_name ) }?api-version={ mv_api_version }|.

    DATA(ls_http) = send_request(
      iv_method          = 'GET'
      iv_uri             = lv_uri
      iv_allow_not_found = abap_true ).

    IF ls_http-status_code = 404.
      CLEAR rs_repo.
      RETURN.
    ENDIF.

    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = rs_repo ).
  ENDMETHOD.

  METHOD zif_ado_git_client~create_repository.
    DATA(ls_req) = VALUE zif_ado_cts_types=>ty_ado_create_repo_req(
      name    = iv_repo_name
      project = VALUE #( name = iv_ado_project ) ).

    DATA(lv_uri)  = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories?api-version={ mv_api_version }|.
    DATA(lv_json) = zcl_ado_cts_diff_utils=>serialize_to_json( i_data = ls_req ).

    DATA(ls_http) = send_request(
      iv_method = 'POST'
      iv_uri    = lv_uri
      iv_body   = lv_json ).

    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = rs_repo ).
  ENDMETHOD.

  METHOD zif_ado_git_client~initialize_repository.
    TYPES:
      BEGIN OF ty_sap_proj_meta,
        sap_project   TYPE trkorr_p,
        source_system TYPE tmssysnam,
        initialized_by TYPE uname,
        initialized_at TYPE string,
      END OF ty_sap_proj_meta.

    DATA(ls_meta) = VALUE ty_sap_proj_meta(
      sap_project    = iv_sap_project
      source_system  = sy-sysid
      initialized_by = sy-uname
      initialized_at = |{ sy-datum DATE = ISO }T{ sy-uzeit TIME = ISO }Z| ).

    DATA(lv_readme) = |# SAP Project { iv_sap_project }\n\n|
                   && |Repository automatically provisioned by SAP CTS <-> Azure DevOps integration from system `{ sy-sysid }`.\n|.

    DATA(ls_push) = VALUE zif_ado_cts_types=>ty_ado_push_req(
      ref_updates = VALUE #( (
        name          = |refs/heads/{ iv_default_branch }|
        old_object_id = zif_ado_cts_types=>gc_zero_oid ) )
      commits     = VALUE #( (
        comment = |chore: initialize repository for SAP project { iv_sap_project }|
        changes = VALUE #(
          ( change_type = zif_ado_cts_types=>gc_change_type-add
            item        = VALUE #( path = '/README.md' )
            new_content = VALUE #( content = lv_readme content_type = 'rawtext' ) )
          ( change_type = zif_ado_cts_types=>gc_change_type-add
            item        = VALUE #( path = '/.sapproject.json' )
            new_content = VALUE #(
              content      = zcl_ado_cts_diff_utils=>serialize_to_json( i_data = ls_meta )
              content_type = 'rawtext' ) ) ) ) ) ).

    DATA(ls_resp) = zif_ado_git_client~push_changes(
      iv_ado_project = iv_ado_project
      iv_repo_id     = iv_repo_id
      is_push_req    = ls_push ).

    rv_commit_id = VALUE #( ls_resp-commits[ 1 ]-commit_id OPTIONAL ).
  ENDMETHOD.

  METHOD zif_ado_git_client~get_branch_object_id.
    DATA(lv_filter) = |heads/{ iv_branch_name }|.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_id ) }/refs?filter={ escape_segment( lv_filter ) }|
                && |&api-version={ mv_api_version }|.

    DATA(ls_http) = send_request(
      iv_method = 'GET'
      iv_uri    = lv_uri ).

    DATA ls_refs TYPE zif_ado_cts_types=>ty_ado_refs_resp.
    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = ls_refs ).

    DATA(lv_expected_ref) = |refs/heads/{ iv_branch_name }|.
    rv_object_id = VALUE #( ls_refs-value[ name = lv_expected_ref ]-object_id OPTIONAL ).

    IF rv_object_id IS INITIAL.
      zcx_ado_cts_error=>raise_with_text(
        iv_message     = |Branch '{ lv_expected_ref }' was not found in repository '{ iv_repo_id }'.|
        iv_http_status = 404
        iv_error_code  = 'BRANCH_NOT_FOUND' ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_ado_git_client~list_repo_paths.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_id ) }/items?recursionLevel=Full|
                && |&versionDescriptor.version={ escape_segment( iv_branch_name ) }|
                && |&versionDescriptor.versionType=branch&api-version={ mv_api_version }|.

    DATA(ls_http) = send_request(
      iv_method          = 'GET'
      iv_uri             = lv_uri
      iv_allow_not_found = abap_true ).

    IF ls_http-status_code = 404.
      RETURN.
    ENDIF.

    DATA ls_items TYPE zif_ado_cts_types=>ty_ado_items_resp.
    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = ls_items ).

    rt_paths = VALUE #( FOR ls_it IN ls_items-value ( ls_it-path ) ).
  ENDMETHOD.

  METHOD zif_ado_git_client~push_changes.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_id ) }/pushes?api-version={ mv_api_version }|.

    DATA(lv_json) = zcl_ado_cts_diff_utils=>serialize_to_json( i_data = is_push_req ).

    DATA(ls_http) = send_request(
      iv_method = 'POST'
      iv_uri    = lv_uri
      iv_body   = lv_json ).

    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = rs_push_resp ).
  ENDMETHOD.

  METHOD zif_ado_git_client~create_pull_request.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_id ) }/pullrequests?api-version={ mv_api_version }|.

    DATA(lv_json) = zcl_ado_cts_diff_utils=>serialize_to_json( i_data = is_pr_req ).

    DATA(ls_http) = send_request(
      iv_method = 'POST'
      iv_uri    = lv_uri
      iv_body   = lv_json ).

    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = rs_pr_resp ).
  ENDMETHOD.

  METHOD zif_ado_git_client~get_pull_request.
    DATA(lv_uri) = |/{ escape_segment( iv_ado_project ) }/_apis/git/repositories/|
                && |{ escape_segment( iv_repo_id ) }/pullrequests/{ iv_pr_id }?api-version={ mv_api_version }|.

    DATA(ls_http) = send_request(
      iv_method = 'GET'
      iv_uri    = lv_uri ).

    zcl_ado_cts_diff_utils=>deserialize_from_json(
      EXPORTING iv_json = ls_http-body
      CHANGING  c_data  = rs_pr_resp ).
  ENDMETHOD.

  METHOD send_request.
    DATA lo_client TYPE REF TO if_http_client.

    cl_http_client=>create_by_destination(
      EXPORTING
        destination              = mv_rfc_dest
      IMPORTING
        client                   = lo_client
      EXCEPTIONS
        argument_not_found       = 1
        destination_not_found    = 2
        destination_no_authority = 3
        plugin_not_active        = 4
        internal_error           = 5
        OTHERS                   = 6 ).

    IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
      zcx_ado_cts_error=>raise_with_text(
        iv_message    = |Failed to instantiate HTTP client for SM59 destination '{ mv_rfc_dest }' (sy-subrc={ sy-subrc }).|
        iv_error_code = 'HTTP_CLIENT_INIT_FAILED' ).
    ENDIF.

    TRY.
        lo_client->propertytype_logon_popup = if_http_client=>co_disabled.
        cl_http_utility=>set_request_uri(
          request = lo_client->request
          uri     = iv_uri ).

        lo_client->request->set_method( iv_method ).
        lo_client->request->set_header_field( name = 'Accept' value = 'application/json' ).

        IF iv_body IS NOT INITIAL.
          lo_client->request->set_content_type( 'application/json; charset=utf-8' ).
          lo_client->request->set_cdata( iv_body ).
        ENDIF.

        lo_client->send(
          EXCEPTIONS
            http_communication_failure = 1
            http_invalid_state         = 2
            http_processing_failed     = 3
            OTHERS                     = 4 ).

        IF sy-subrc <> 0.
          lo_client->get_last_error( IMPORTING message = DATA(lv_send_err) ).
          zcx_ado_cts_error=>raise_with_text(
            iv_message    = |HTTP send failed for { iv_method } { iv_uri }: { lv_send_err }|
            iv_error_code = 'HTTP_SEND_FAILED' ).
        ENDIF.

        lo_client->receive(
          EXCEPTIONS
            http_communication_failure = 1
            http_invalid_state         = 2
            http_processing_failed     = 3
            OTHERS                     = 4 ).

        IF sy-subrc <> 0.
          lo_client->get_last_error( IMPORTING message = DATA(lv_recv_err) ).
          zcx_ado_cts_error=>raise_with_text(
            iv_message    = |HTTP receive failed for { iv_method } { iv_uri }: { lv_recv_err }|
            iv_error_code = 'HTTP_RECEIVE_FAILED' ).
        ENDIF.

        lo_client->response->get_status(
          IMPORTING
            code   = rs_resp-status_code
            reason = rs_resp-reason ).
        rs_resp-body = lo_client->response->get_cdata( ).

        lo_client->close( ).

      CLEANUP.
        IF lo_client IS BOUND.
          lo_client->close( ).
        ENDIF.
    ENDTRY.

    IF rs_resp-status_code = 404 AND iv_allow_not_found = abap_true.
      RETURN.
    ENDIF.

    IF rs_resp-status_code < 200 OR rs_resp-status_code >= 300.
      DATA ls_ado_err TYPE zif_ado_cts_types=>ty_ado_error_resp.
      TRY.
          zcl_ado_cts_diff_utils=>deserialize_from_json(
            EXPORTING iv_json = rs_resp-body
            CHANGING  c_data  = ls_ado_err ).
        CATCH zcx_ado_cts_error.
          CLEAR ls_ado_err.
      ENDTRY.

      DATA(lv_err_msg) = COND string(
        WHEN ls_ado_err-message IS NOT INITIAL
          THEN ls_ado_err-message
        ELSE |Azure DevOps API error ({ rs_resp-reason }) on { iv_method } { iv_uri }| ).

      zcx_ado_cts_error=>raise_with_text(
        iv_message     = lv_err_msg
        iv_http_status = rs_resp-status_code
        iv_error_code  = COND #( WHEN ls_ado_err-type_key IS NOT INITIAL THEN ls_ado_err-type_key ELSE 'ADO_API_ERROR' ) ).
    ENDIF.
  ENDMETHOD.

  METHOD escape_segment.
    rv_escaped = cl_http_utility=>escape_url( unescaped = iv_segment ).
  ENDMETHOD.

ENDCLASS.
