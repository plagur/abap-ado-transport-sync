CLASS zcx_ado_cts_error DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    DATA mv_message     TYPE string READ-ONLY.
    DATA mv_http_status TYPE i      READ-ONLY.
    DATA mv_error_code  TYPE string READ-ONLY.
    DATA mv_trkorr      TYPE trkorr READ-ONLY.

    METHODS constructor
      IMPORTING
        iv_message     TYPE string          OPTIONAL
        iv_http_status TYPE i               DEFAULT 0
        iv_error_code  TYPE string          OPTIONAL
        iv_trkorr      TYPE trkorr          OPTIONAL
        previous       LIKE previous        OPTIONAL.

    CLASS-METHODS raise_with_text
      IMPORTING
        iv_message     TYPE string
        iv_http_status TYPE i               DEFAULT 0
        iv_error_code  TYPE string          OPTIONAL
        iv_trkorr      TYPE trkorr          OPTIONAL
        io_previous    TYPE REF TO cx_root  OPTIONAL
      RAISING
        zcx_ado_cts_error.

    METHODS if_message~get_text REDEFINITION.
    METHODS if_message~get_longtext REDEFINITION.

ENDCLASS.

CLASS zcx_ado_cts_error IMPLEMENTATION.

  METHOD constructor.
    super->constructor( previous = previous ).
    mv_message     = iv_message.
    mv_http_status = iv_http_status.
    mv_error_code  = iv_error_code.
    mv_trkorr      = iv_trkorr.
  ENDMETHOD.

  METHOD raise_with_text.
    RAISE EXCEPTION TYPE zcx_ado_cts_error
      EXPORTING
        iv_message     = iv_message
        iv_http_status = iv_http_status
        iv_error_code  = iv_error_code
        iv_trkorr      = iv_trkorr
        previous       = io_previous.
  ENDMETHOD.

  METHOD if_message~get_text.
    result = COND #(
      WHEN mv_message IS NOT INITIAL
      THEN mv_message
      WHEN previous IS BOUND
      THEN previous->get_text( )
      ELSE 'Unexpected error in SAP CTS <-> Azure DevOps integration.' ).

    IF mv_http_status > 0.
      result = |[HTTP { mv_http_status }] { result }|.
    ENDIF.

    IF mv_trkorr IS NOT INITIAL.
      result = |[{ mv_trkorr }] { result }|.
    ENDIF.
  ENDMETHOD.

  METHOD if_message~get_longtext.
    result = get_text( ).
  ENDMETHOD.

ENDCLASS.
