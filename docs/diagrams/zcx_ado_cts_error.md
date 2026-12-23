# SE24 Exception Class View: `ZCX_ADO_CTS_ERROR`

Source: [zcx_ado_cts_error.clas.abap](../../src/core/zcx_ado_cts_error.clas.abap)

## SE24 Class Builder Diagram

```mermaid
classDiagram
    class cx_static_check {
        <<SAP Standard Exception>>
        +previous : REF TO cx_root
        +if_message~get_text() string
        +if_message~get_longtext() string
    }

    class zcx_ado_cts_error {
        <<exception, final>>
        +mv_message : string [READ-ONLY]
        +mv_http_status : i [READ-ONLY]
        +mv_error_code : string [READ-ONLY]
        +mv_trkorr : trkorr [READ-ONLY]
        +constructor(iv_message, iv_http_status, iv_error_code, iv_trkorr, previous)
        +raise_with_text(iv_message, iv_http_status, iv_error_code, iv_trkorr, io_previous)$
        +if_message~get_text() string
        +if_message~get_longtext() string
    }

    cx_static_check <|-- zcx_ado_cts_error : inherits
```

## SE24 Attributes & Methods Tab

| SE24 Tab | Name | Level | Visibility | Type / Signature | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Properties** | Superclass | — | — | `CX_STATIC_CHECK` (`FINAL`) | Checked exception propagated across layers |
| **Attributes** | `MV_MESSAGE` | Instance | Public Read-Only | `STRING` | Human-readable error message |
| **Attributes** | `MV_HTTP_STATUS` | Instance | Public Read-Only | `I` | HTTP status mapped in Gateway DPC (`400`/`403`/`404`/`409`/`412`/`500`) |
| **Attributes** | `MV_ERROR_CODE` | Instance | Public Read-Only | `STRING` | Machine-readable error code (e.g. `PR_NOT_COMPLETED`) |
| **Attributes** | `MV_TRKORR` | Instance | Public Read-Only | `TRKORR` | Associated SAP Change Request number |
| **Methods** | `CONSTRUCTOR` | Instance | Public | Importing optional fields | Initializes exception payload & `previous` chain |
| **Methods** | `RAISE_WITH_TEXT` | Static | Public | Raising `ZCX_ADO_CTS_ERROR` | Convenience factory to raise with structured metadata |
| **Methods** | `IF_MESSAGE~GET_TEXT` | Instance | Public (Redef) | Returning `STRING` | Formats `[TRKORR] [HTTP NNN] message` |
| **Methods** | `IF_MESSAGE~GET_LONGTEXT` | Instance | Public (Redef) | Returning `STRING` | Delegates to `GET_TEXT` |
