#!/usr/bin/env python3
"""
Builds the interactive SAP GUI SE24 / SE11 / SEGW viewer that fetches and parses
all ABAP OO (.clas/.intf) and SE11 DDIC (.doma/.dtel/.tabl/.ttyp/.asdbtab/.asstruc)
files LIVE from GitHub (plagur2/abap-ado-transport-sync), with an automatic gzipped
offline fallback snapshot when offline or inside CSP-restricted environments.

Outputs:
  viewer/se24-viewer.html
"""
import base64
import gzip
import json
import sys
from importlib.util import spec_from_file_location, module_from_spec
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

REPO = Path(__file__).resolve().parent.parent
PARSER_PATH = REPO / "scripts" / "build-se24-viewer.py"


def build_html(fallback_b64: str, mode: str = "offline") -> str:
    if mode == "artifact":
        head_assets = """
  <script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>
  <style>
    .abap-kw { color: var(--primary); font-weight: 600; }
    .abap-str { color: var(--success); }
    .abap-cmt { color: var(--muted-foreground); font-style: italic; }
    .abap-num { color: var(--warning); }
    .abap-link { color: var(--link); text-decoration: underline; text-underline-offset: 2px; cursor: pointer; }
    .code-line:hover { background: color-mix(in srgb, var(--primary) 10%, transparent); }
    .status-error { background: color-mix(in srgb, var(--error) 14%, var(--card)); color: var(--error); }
    .status-success { background: color-mix(in srgb, var(--success) 14%, var(--card)); color: var(--success); }
    .status-info { background: var(--sidebar); color: var(--muted-foreground); }
    .tcode-exec { background: var(--success); color: #ffffff; border: 1px solid var(--success); }
    table { border-collapse: collapse; width: 100%; }
    th, td { border-bottom: 1px solid var(--border); padding: 6px 10px; vertical-align: top; }
    th { background: var(--sidebar); font-weight: 600; text-align: left; white-space: nowrap; }
    tr.row-click:hover { background: var(--secondary); }
  </style>"""
        body_cls = "bg-[var(--background)] text-[var(--foreground)] antialiased m-0 p-0 text-xs"
        theme_btn = ""
    else:
        head_assets = """
  <style>
    /* Authentic SAP GUI Blue Crystal Theme */
    :root {
      --background: #e6f0f8;
      --content: #ffffff;
      --card: #ffffff;
      --sidebar: #dceaf6;
      --border: #9cbcd8;
      --grid-line: #c8dced;
      --foreground: #1b2a38;
      --muted-foreground: #4c647a;
      --primary: #007cc0;
      --primary-dark: #005a92;
      --primary-foreground: #ffffff;
      --secondary: #cce4f7;
      --secondary-foreground: #004775;
      --link: #005a9e;
      --success: #1f7a38;
      --warning: #b86e00;
      --error: #cc1919;
      --error-bg: #fdeaea;
      --success-bg: #e7f6ec;
      --shell-bg: linear-gradient(180deg, #eff6fc 0%, #d3e5f5 52%, #bdd7ee 100%);
      --toolbar-bg: linear-gradient(180deg, #f5f9fd 0%, #dfecf8 100%);
      --tabbar-bg: linear-gradient(180deg, #e7f1fa 0%, #d1e3f3 100%);
      --status-bg: linear-gradient(180deg, #edf4fb 0%, #d5e5f3 100%);
      --gutter-bg: #eef4fa;
      --zebra-bg: #f6fafd;
      --abap-kw: #0000cc;
      --abap-str: #008000;
      --abap-cmt: #6c7f91;
      --abap-num: #a31515;
    }
    html.dark {
      --background: #0f1722;
      --content: #15202e;
      --card: #15202e;
      --sidebar: #111b27;
      --border: #2c4159;
      --grid-line: #223447;
      --foreground: #e5eff8;
      --muted-foreground: #8ea7bf;
      --primary: #39a0ed;
      --primary-dark: #1f7bc2;
      --primary-foreground: #07121c;
      --secondary: #1d3247;
      --secondary-foreground: #a7d5fa;
      --link: #5cb8ff;
      --success: #3fb950;
      --warning: #e0a82e;
      --error: #f85149;
      --error-bg: #3b1719;
      --success-bg: #132e1e;
      --shell-bg: linear-gradient(180deg, #1a293b 0%, #132030 100%);
      --toolbar-bg: linear-gradient(180deg, #182636 0%, #121d2b 100%);
      --tabbar-bg: linear-gradient(180deg, #162332 0%, #101a26 100%);
      --status-bg: linear-gradient(180deg, #162332 0%, #0f1824 100%);
      --gutter-bg: #111b27;
      --zebra-bg: #192636;
      --abap-kw: #66b8ff;
      --abap-str: #6fd67e;
      --abap-cmt: #7e94aa;
      --abap-num: #f2a65a;
    }
    * { box-sizing: border-box; }
    body { margin: 0; font-family: "72", "Segoe UI", Tahoma, Arial, sans-serif; background: linear-gradient(180deg, var(--background) 0%, #d4e6f5 100%); color: var(--foreground); font-size: 13px; }
    html.dark body { background: var(--background); }
    button, select, input { font: inherit; color: inherit; }
    .sap-shell { background: var(--shell-bg); border-bottom: 1px solid var(--border); box-shadow: inset 0 2px 0 var(--primary); }
    .sap-toolbar { background: var(--toolbar-bg); border-bottom: 1px solid var(--border); }
    .sap-tabbar { background: var(--tabbar-bg); border-bottom: 1px solid var(--border); }
    .sap-status { background: var(--status-bg); border-top: 1px solid var(--border); }
    .sap-panel { background: var(--card); border: 1px solid var(--border); box-shadow: 0 1px 2px rgba(0, 60, 110, 0.08); }
    .sap-btn { background: linear-gradient(180deg, #ffffff 0%, #e7f1fa 100%); border: 1px solid var(--border); border-radius: 3px; transition: background 0.12s; }
    .sap-btn:hover:not(:disabled) { background: linear-gradient(180deg, #ffffff 0%, #cce4f7 100%); border-color: var(--primary); }
    html.dark .sap-btn { background: linear-gradient(180deg, #1e2f42 0%, #162434 100%); }
    .sap-btn-primary { background: linear-gradient(180deg, #148ed1 0%, #0070b0 100%); color: #ffffff; border: 1px solid #005a92; border-radius: 3px; }
    .sap-btn-back { background: linear-gradient(180deg, #42a842 0%, #247824 100%); color: #ffffff; border: 1px solid #1d611d; border-radius: 3px; }
    .sap-btn-exit { background: linear-gradient(180deg, #f2b438 0%, #c98600 100%); color: #ffffff; border: 1px solid #a86f00; border-radius: 3px; }
    .sap-btn-cancel { background: linear-gradient(180deg, #e04646 0%, #b81818 100%); color: #ffffff; border: 1px solid #961010; border-radius: 3px; }
    .tcode-exec { background: linear-gradient(180deg, #42a842 0%, #247824 100%); color: #ffffff; border: 1px solid #1d611d; border-radius: 9999px; width: 24px; height: 24px; display: inline-flex; align-items: center; justify-content: center; }
    .tcode-box { background: var(--card); border: 1px solid #7ca4c7; border-radius: 3px; box-shadow: inset 0 1px 2px rgba(0, 50, 95, 0.1); }
    .tcode-box:focus { outline: 2px solid var(--primary); outline-offset: -1px; }
    .sap-tab-active { background: var(--card); color: var(--primary-dark); border: 1px solid var(--border); border-top: 3px solid var(--primary); border-bottom-color: var(--card); margin-bottom: -1px; font-weight: 700; }
    html.dark .sap-tab-active { color: var(--primary); }
    .sap-tab-idle { background: transparent; color: var(--muted-foreground); border: 1px solid transparent; border-top: 3px solid transparent; }
    .sap-tab-idle:hover { background: rgba(255,255,255,0.45); color: var(--foreground); }
    .flex { display: flex; } .flex-col { flex-direction: column; } .flex-wrap { flex-wrap: wrap; } .flex-1 { flex: 1 1 0%; }
    .items-center { align-items: center; } .justify-between { justify-content: space-between; }
    .gap-1 { gap: 4px; } .gap-1\\.5 { gap: 6px; } .gap-2 { gap: 8px; } .gap-3 { gap: 12px; } .gap-4 { gap: 16px; }
    .p-1 { padding: 4px; } .p-2 { padding: 8px; } .p-3 { padding: 12px; } .p-4 { padding: 16px; }
    .px-2 { padding-left: 8px; padding-right: 8px; } .px-2\\.5 { padding-left: 10px; padding-right: 10px; } .px-3 { padding-left: 12px; padding-right: 12px; }
    .py-0\\.5 { padding-top: 2px; padding-bottom: 2px; } .py-1 { padding-top: 4px; padding-bottom: 4px; } .py-1\\.5 { padding-top: 6px; padding-bottom: 6px; } .py-2 { padding-top: 8px; padding-bottom: 8px; }
    .m-0 { margin: 0; } .mt-1 { margin-top: 4px; } .mb-1 { margin-bottom: 4px; } .mb-2 { margin-bottom: 8px; } .mx-1 { margin-left: 4px; margin-right: 4px; }
    .w-full { width: 100%; } .w-36 { width: 148px; } .w-64 { width: 260px; } .min-w-0 { min-width: 0; }
    .min-h-screen { min-height: 100vh; } .shrink-0 { flex-shrink: 0; }
    .overflow-x-auto { overflow-x: auto; } .whitespace-nowrap { white-space: nowrap; } .whitespace-pre { white-space: pre; }
    .truncate { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .text-left { text-align: left; } .text-right { text-align: right; } .text-center { text-align: center; }
    .font-mono { font-family: "Consolas", "Courier New", ui-monospace, SFMono-Regular, Menlo, monospace; }
    .font-semibold { font-weight: 600; } .font-bold { font-weight: 700; } .font-medium { font-weight: 500; }
    .text-xs { font-size: 12px; line-height: 1.4; } .text-sm { font-size: 13px; line-height: 1.45; } .text-base { font-size: 15px; }
    .rounded { border-radius: 3px; } .rounded-md { border-radius: 4px; } .rounded-lg { border-radius: 4px; } .rounded-full { border-radius: 9999px; }
    .border { border: 1px solid var(--border); } .border-b { border-bottom: 1px solid var(--border); } .border-t { border-top: 1px solid var(--border); } .border-r { border-right: 1px solid var(--border); } .border-b-2 { border-bottom: 2px solid transparent; }
    .cursor-pointer { cursor: pointer; } .select-none { user-select: none; } .uppercase { text-transform: uppercase; }
    .grid { display: grid; } .grid-cols-1 { grid-template-columns: repeat(1, minmax(0, 1fr)); }
    @media (min-width: 768px) { .md\\:grid-cols-2 { grid-template-columns: repeat(2, minmax(0, 1fr)); } .md\\:flex-row { flex-direction: row; } .md\\:w-64 { width: 260px; } }
    .space-y-1 > * + * { margin-top: 4px; } .space-y-1\\.5 > * + * { margin-top: 6px; } .space-y-2 > * + * { margin-top: 8px; } .space-y-3 > * + * { margin-top: 12px; }
    .bg-\\[var\\(--background\\)\\] { background: var(--background); }
    .bg-\\[var\\(--card\\)\\] { background: var(--card); }
    .bg-\\[var\\(--sidebar\\)\\] { background: var(--sidebar); }
    .bg-\\[var\\(--primary\\)\\] { background: var(--primary); }
    .bg-\\[var\\(--secondary\\)\\] { background: var(--secondary); }
    .text-\\[var\\(--foreground\\)\\] { color: var(--foreground); }
    .text-\\[var\\(--muted-foreground\\)\\] { color: var(--muted-foreground); }
    .text-\\[var\\(--primary\\)\\] { color: var(--primary); }
    .text-\\[var\\(--primary-foreground\\)\\] { color: var(--primary-foreground); }
    .text-\\[var\\(--secondary-foreground\\)\\] { color: var(--secondary-foreground); }
    .text-\\[var\\(--link\\)\\] { color: var(--link); }
    .text-\\[var\\(--success\\)\\] { color: var(--success); }
    .text-\\[var\\(--warning\\)\\] { color: var(--warning); }
    .text-\\[var\\(--error\\)\\] { color: var(--error); }
    .border-\\[var\\(--border\\)\\] { border-color: var(--border); }
    .border-\\[var\\(--primary\\)\\] { border-color: var(--primary); }
    table { border-collapse: collapse; width: 100%; border: 1px solid var(--grid-line); }
    th, td { border-bottom: 1px solid var(--grid-line); border-right: 1px solid var(--grid-line); padding: 5px 9px; vertical-align: top; }
    th { background: linear-gradient(180deg, #eaf3fb 0%, #d4e6f5 100%); color: #1b3650; font-weight: 700; text-align: left; white-space: nowrap; }
    html.dark th { background: #1a2a3b; color: #c7def3; }
    tbody tr:nth-child(even) { background: var(--zebra-bg); }
    tr.row-click:hover { background: var(--secondary) !important; }
    .abap-kw { color: var(--abap-kw); font-weight: 700; }
    .abap-str { color: var(--abap-str); }
    .abap-cmt { color: var(--abap-cmt); font-style: italic; }
    .abap-num { color: var(--abap-num); }
    .abap-link { color: var(--link); text-decoration: underline; text-underline-offset: 2px; cursor: pointer; }
    .code-gutter { background: var(--gutter-bg); border-right: 1px solid var(--grid-line); color: var(--muted-foreground); }
    .code-line:hover { background: var(--secondary); }
    .status-error { background: var(--error-bg); color: var(--error); }
    .status-success { background: var(--success-bg); color: var(--success); }
    .status-info { background: var(--status-bg); color: var(--foreground); }
    button:disabled { opacity: 0.45; cursor: default; }
  </style>"""
        body_cls = "text-[var(--foreground)] m-0 p-0 text-xs"
        theme_btn = '<button id="btn-theme" title="Toggle Blue Crystal / Dark" class="sap-btn px-2 py-1 text-xs cursor-pointer">Blue Crystal / Dark</button>'

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>SAP GUI Viewer — SE24 / SE11 / SEGW (Live GitHub)</title>{head_assets}
</head>
<body class="{body_cls}">
<div class="min-h-screen flex flex-col bg-[var(--background)]">

  <!-- Authentic SAP GUI Blue Crystal Standard Toolbar & OK-Code Field -->
  <header class="sap-shell px-3 py-2 flex flex-wrap items-center justify-between gap-2">
    <div class="flex flex-wrap items-center gap-2 min-w-0">
      <form id="tcode-form" class="flex items-center gap-1.5" autocomplete="off">
        <button type="submit" class="tcode-exec font-bold text-xs cursor-pointer" title="Enter (Execute Transaction Code)">&#10003;</button>
        <input id="tcode-input" type="text" placeholder="/nSE11 or /oSE11" aria-label="SAP Transaction Code (OK-Code)"
          class="tcode-box w-36 px-2 py-1 font-mono font-semibold text-xs" />
      </form>
      <div class="flex items-center gap-1">
        <button id="btn-back" disabled
          class="sap-btn-back px-2.5 py-1 text-xs font-semibold cursor-pointer"
          title="Back (F3)">&#8592; Back (F3)</button>
        <button id="btn-exit-home"
          class="sap-btn-exit px-2 py-1 text-xs font-semibold cursor-pointer"
          title="Exit to SAP Easy Access (/n)">&#8593; Exit (/n)</button>
        <button id="btn-cancel-sess"
          class="sap-btn-cancel px-2 py-1 text-xs font-semibold cursor-pointer"
          title="Close Session (/i)">&#10005; /i</button>
      </div>
      <span class="text-xs text-[var(--muted-foreground)] font-mono">
        <strong>/nSE11</strong> · <strong>/oSE11</strong> · <strong>/nSE24</strong> · <strong>/nSEGW</strong> · <strong>/n</strong>
      </span>
    </div>
    <div class="flex flex-wrap items-center gap-1.5">
      <span id="live-badge" class="px-2 py-0.5 rounded-full border border-[var(--border)] bg-[var(--card)] text-xs font-mono">Connecting GitHub...</span>
      <button id="btn-sync-gh" title="Fetch latest ABAP & SE11 files live from GitHub"
        class="sap-btn px-2 py-1 text-xs font-medium cursor-pointer">&#8635; Sync GitHub</button>
      {theme_btn}
    </div>
  </header>

  <!-- Multi-Session Bar (for /o sessions) -->
  <div id="session-bar" class="sap-toolbar px-3 py-1 flex flex-wrap items-center gap-1.5 text-xs"></div>

  <!-- Breadcrumb & Quick Object Selector Bar -->
  <div class="bg-[var(--card)] border-b border-[var(--border)] px-3 py-1.5 flex flex-wrap items-center justify-between gap-2 text-xs">
    <div id="breadcrumbs" class="flex flex-wrap items-center gap-1 text-[var(--muted-foreground)] min-w-0"></div>
    <div class="flex items-center gap-2">
      <label class="text-[var(--muted-foreground)] whitespace-nowrap" for="quick-jump">Object:</label>
      <select id="quick-jump" class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--background)] font-mono text-xs"></select>
    </div>
  </div>

  <!-- Main Workspace -->
  <div class="flex-1 flex flex-col md:flex-row min-w-0">
    <aside id="sidebar" class="w-full md:w-64 shrink-0 bg-[var(--sidebar)] border-b md:border-b-0 md:border-r border-[var(--border)] p-3 space-y-3">
      <div>
        <input id="sidebar-filter" type="text" placeholder="Filter classes, methods, DDIC..."
          class="w-full px-2.5 py-1.5 rounded border border-[var(--border)] bg-[var(--card)] text-xs" />
      </div>
      <div id="sidebar-tree" class="space-y-3 text-xs"></div>
    </aside>

    <main id="main-pane" class="flex-1 min-w-0 p-3 overflow-x-auto"></main>
  </div>

  <!-- Authentic SAP GUI Bottom Status Bar -->
  <footer id="status-bar" class="border-t border-[var(--border)] px-3 py-1.5 flex flex-wrap items-center justify-between gap-2 text-xs status-info">
    <div id="status-msg" class="font-medium">Loading live ABAP &amp; SE11 sources from GitHub...</div>
    <div id="status-meta" class="font-mono text-xs flex items-center gap-3"></div>
  </footer>

</div>

<script>
const GH_CFG = (() => {{
  const p = new URLSearchParams(typeof location !== 'undefined' ? location.search : '');
  const repoParam = p.get('repo') || 'plagur2/abap-ado-transport-sync';
  const [owner, repo] = repoParam.split('/');
  return {{
    owner: owner || 'plagur2',
    repo: repo || 'abap-ado-transport-sync',
    branch: p.get('branch') || 'main',
  }};
}})();

// Embedded gzipped fallback snapshot (used automatically if offline or CSP blocks api.github.com)
const FALLBACK_B64 = "{fallback_b64}";

let MODEL = {{ oo: {{}}, ddic: {{}}, segw: null }};
const VALID_TCODES = new Set(['SE24', 'SE11', 'SEGW']);
const MAX_SESSIONS = 6;

const DEFAULT_SEGW = {{
  project: 'ZADO_CTS_PROMOTE_SRV',
  description: 'SAP Gateway OData V2 Service for Automated DEV -> TEST Transport Promotion',
  mpcExt: 'ZCL_ZADO_CTS_MPC_EXT',
  dpcExt: 'ZCL_ZADO_CTS_DPC_EXT',
  entityType: {{
    name: 'TransportPromotion',
    abapStructure: 'ZTS_ADO_PROMOTION_RES',
    entitySet: 'TransportPromotionSet',
    properties: [
      {{ name: 'Trkorr', abap: 'TRKORR', edm: 'Edm.String(20)', key: true, filterable: false }},
      {{ name: 'SapProject', abap: 'SAP_PROJECT', edm: 'Edm.String(20)', key: false, filterable: true }},
      {{ name: 'PullRequestId', abap: 'PULL_REQUEST_ID', edm: 'Edm.Int32', key: false, filterable: true }},
      {{ name: 'RepositoryId', abap: 'REPOSITORY_ID', edm: 'Edm.String(64)', key: false, filterable: true }},
      {{ name: 'RepositoryName', abap: 'REPOSITORY_NAME', edm: 'Edm.String(128)', key: false, filterable: false }},
      {{ name: 'PrStatus', abap: 'PR_STATUS', edm: 'Edm.String(20)', key: false, filterable: false }},
      {{ name: 'TargetSystem', abap: 'TARGET_SYSTEM', edm: 'Edm.String(10)', key: false, filterable: false }},
      {{ name: 'TargetClient', abap: 'TARGET_CLIENT', edm: 'Edm.String(3)', key: false, filterable: false }},
      {{ name: 'ImportStatus', abap: 'IMPORT_STATUS', edm: 'Edm.String(20)', key: false, filterable: true }},
      {{ name: 'ReturnCode', abap: 'RETURN_CODE', edm: 'Edm.Int32', key: false, filterable: false }},
      {{ name: 'Message', abap: 'MESSAGE', edm: 'Edm.String(255)', key: false, filterable: false }},
      {{ name: 'ImportedAt', abap: 'IMPORTED_AT', edm: 'Edm.DateTime', key: false, filterable: false }},
    ],
  }},
  functionImport: {{
    name: 'PromoteByPullRequest',
    httpMethod: 'POST',
    returnType: 'TransportPromotion (1..1)',
    dpcMethod: '/IWBEP/IF_MGW_APPL_SRV_RUNTIME~EXECUTE_ACTION',
    parameters: [
      {{ name: 'PullRequestId', edm: 'Edm.Int32', required: true }},
      {{ name: 'RepositoryId', edm: 'Edm.String(64)', required: true }},
      {{ name: 'Trkorr', edm: 'Edm.String(20)', required: false }},
      {{ name: 'TargetSystem', edm: 'Edm.String(10)', required: false }},
      {{ name: 'TargetClient', edm: 'Edm.String(3)', required: false }},
      {{ name: 'DryRun', edm: 'Edm.Boolean', required: false }},
      {{ name: 'ForceImport', edm: 'Edm.Boolean', required: false }},
    ],
  }},
  operations: [
    {{ op: 'Execute Action (POST /PromoteByPullRequest)', dpc: 'ZCL_ZADO_CTS_DPC_EXT', method: '/IWBEP/IF_MGW_APPL_SRV_RUNTIME~EXECUTE_ACTION' }},
    {{ op: 'Create (POST /TransportPromotionSet)', dpc: 'ZCL_ZADO_CTS_DPC_EXT', method: '/IWBEP/IF_MGW_APPL_SRV_RUNTIME~CREATE_ENTITY' }},
    {{ op: 'GetEntity (GET /TransportPromotionSet(\\'TRKORR\\'))', dpc: 'ZCL_ZADO_CTS_DPC_EXT', method: '/IWBEP/IF_MGW_APPL_SRV_RUNTIME~GET_ENTITY' }},
    {{ op: 'GetEntitySet (GET /TransportPromotionSet)', dpc: 'ZCL_ZADO_CTS_DPC_EXT', method: '/IWBEP/IF_MGW_APPL_SRV_RUNTIME~GET_ENTITYSET' }},
  ],
}};

/* =====================================================================
   PURE-JS ABAP & SE11 XML PARSER (FOR LIVE GITHUB FETCHING)
   ===================================================================== */
function xmlTag(xmlStr, tag) {{
  const m = xmlStr.match(new RegExp('<' + tag + '>([\\\\s\\\\S]*?)</' + tag + '>', 'i'));
  return m ? m[1].replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&amp;/g,'&').replace(/&quot;/g,'"').trim() : '';
}}

function xmlBlocks(xmlStr, tag) {{
  const out = [];
  const rx = new RegExp('<' + tag + '>([\\\\s\\\\S]*?)</' + tag + '>', 'gi');
  let m;
  while ((m = rx.exec(xmlStr)) !== null) out.push(m[1]);
  return out;
}}

function splitAbapStatements(code) {{
  const stmts = [];
  let pending = [], buf = [];
  for (const raw of code.split(/\\r?\\n/)) {{
    const s = raw.trim();
    if (!s) {{ if (!buf.length) pending = []; continue; }}
    if (s.startsWith('"') || s.startsWith('*')) {{
      if (!buf.length) {{
        const c = s.replace(/^["*!\\s]+/, '').trim();
        if (c) pending.push(c);
      }}
      continue;
    }}
    let inSq = false, inPipe = false, part = '';
    for (let i = 0; i < raw.length; i++) {{
      const ch = raw[i];
      if (ch === "'" && !inPipe) inSq = !inSq;
      else if (ch === '|' && !inSq && (i === 0 || raw[i - 1] !== '\\\\')) inPipe = !inPipe;
      else if (ch === '"' && !inSq && !inPipe) break;
      part += ch;
    }}
    part = part.trimEnd();
    if (!part.trim()) continue;
    buf.push(part);
    if (part.trimEnd().endsWith('.')) {{
      stmts.push([pending.join(' '), buf.join('\\n').trim()]);
      buf = []; pending = [];
    }}
  }}
  return stmts;
}}

function parseMethodSigJs(stmt, level, visibility, doc) {{
  const body = stmt.replace(/^(CLASS-METHODS|METHODS)\\s+/i, '').replace(/\\.$/, '').trim();
  const nm = body.match(/^([^\\s]+)\\s*([\\s\\S]*)$/);
  if (!nm) return null;
  const name = nm[1].toUpperCase(), rest = nm[2].trim();
  const isRedef = /\\bREDEFINITION\\b/i.test(rest);
  const isTest = /\\bFOR\\s+TESTING\\b/i.test(rest);
  const params = [], exceptions = [];

  if (!isRedef) {{
    const clauseRx = /\\b(IMPORTING|EXPORTING|CHANGING|RETURNING|RAISING)\\b/gi;
    const matches = [];
    let m;
    while ((m = clauseRx.exec(rest)) !== null) matches.push({{ kind: m[1].toUpperCase(), end: m.index + m[0].length, start: m.index }});
    for (let i = 0; i < matches.length; i++) {{
      const kind = matches[i].kind;
      const chunk = rest.slice(matches[i].end, i + 1 < matches.length ? matches[i + 1].start : rest.length).trim();
      if (kind === 'RAISING') {{
        chunk.split(/\\s+/).forEach(t => {{
          const u = t.trim().toUpperCase();
          if (u && u !== 'RESUMABLE') exceptions.push(u);
        }});
      }} else {{
        for (const pl of chunk.split('\\n')) {{
          const line = pl.trim();
          if (!line) continue;
          const pm = line.match(/^(?:(VALUE|REFERENCE)\\(\\s*([^)]+)\\s*\\)|(\\S+))\\s+(TYPE\\s+REF\\s+TO|TYPE|LIKE)\\s+([^\\s]+)(.*)$/i);
          if (pm) {{
            const tail = (pm[6] || '').trim();
            const dm = tail.match(/\\bDEFAULT\\s+(.+)$/i);
            params.push({{
              name: (pm[2] || pm[3]).toUpperCase(),
              kind,
              passBy: (pm[1] || 'REFERENCE').toUpperCase(),
              typing: pm[4].toUpperCase().replace(/\\s+/g, ' '),
              type: pm[5].toUpperCase(),
              optional: /\\bOPTIONAL\\b/i.test(tail) || Boolean(dm),
              default: dm ? dm[1].trim() : '',
            }});
          }}
        }}
      }}
    }}
  }}
  return {{ name, level, visibility, redefinition: isRedef, forTesting: isTest, description: doc, parameters: params, exceptions, code: '' }};
}}

function parseOoFromFiles(path, raw, xmlStr, localsDef, localsImp) {{
  const isIntf = path.endsWith('.intf.abap');
  const fname = path.split('/').pop();
  const name = fname.split('.')[0].toUpperCase();
  const folder = path.split('/')[1] || 'core';
  const desc = xmlStr ? xmlTag(xmlStr, 'DESCRIPT') : '';
  const category = xmlStr ? (xmlTag(xmlStr, 'CATEGORY') || '00') : '00';

  let defCode = raw, implCode = '';
  if (!isIntf) {{
    const mImpl = raw.match(/^\\s*CLASS\\s+\\S+\\s+IMPLEMENTATION\\s*\\./im);
    if (mImpl) {{
      defCode = raw.slice(0, mImpl.index).trim();
      implCode = raw.slice(mImpl.index).trim();
    }}
  }}

  const supM = defCode.match(/\\bINHERITING\\s+FROM\\s+(\\S+)/i);
  const headPart = defCode.split(/PUBLIC\\s+SECTION/i)[0] || '';
  const isFinal = !isIntf && /\\bFINAL\\b/i.test(headPart);
  const isTesting = !isIntf && /\\bFOR\\s+TESTING\\b/i.test(headPart);
  const classType = isIntf ? 'Interface'
    : category === '40' ? 'Exception Class'
    : (isTesting || category === '05') ? 'Test Class (ABAP Unit)'
    : 'Usual ABAP Class';

  const interfaces = [], attributes = [], methods = [];
  let visibility = 'Public';

  for (const [doc, stmt] of splitAbapStatements(defCode)) {{
    const up = stmt.toUpperCase();
    if (/^PUBLIC\\s+SECTION\\./.test(up)) visibility = 'Public';
    else if (/^PROTECTED\\s+SECTION\\./.test(up)) visibility = 'Protected';
    else if (/^PRIVATE\\s+SECTION\\./.test(up)) visibility = 'Private';
    else if (/^INTERFACES\\s+/.test(up)) {{
      interfaces.push({{ name: stmt.replace(/^INTERFACES\\s+/i, '').replace(/\\.$/, '').trim().toUpperCase(), description: doc }});
    }} else if (/^CONSTANTS\\b/.test(up)) {{
      const body = stmt.replace(/^CONSTANTS\\s*:?\\s*/i, '').replace(/\\.$/, '').trim();
      let prefix = '';
      for (const rawIt of body.split(',')) {{
        const it = rawIt.trim();
        if (!it) continue;
        const mb = it.match(/^BEGIN\\s+OF\\s+(\\S+)$/i);
        if (mb) {{ prefix = mb[1].toUpperCase() + '-'; continue; }}
        if (/^END\\s+OF\\s+/i.test(it)) {{ prefix = ''; continue; }}
        const cm = it.match(/^(\\S+)\\s+(TYPE\\s+REF\\s+TO|TYPE|LIKE)\\s+([^\\s]+)\\s+VALUE\\s+([\\s\\S]+)$/i);
        if (cm) attributes.push({{
          name: prefix + cm[1].toUpperCase(), level: 'Constant', visibility, readOnly: true,
          typing: cm[2].toUpperCase().replace(/\\s+/g, ' '), type: cm[3].toUpperCase(),
          initialValue: cm[4].trim(), description: doc,
        }});
      }}
    }} else if (/^(CLASS-DATA|DATA)\\s+/.test(up)) {{
      const lvl = up.startsWith('CLASS-DATA') ? 'Static Attribute' : 'Instance Attribute';
      const body = stmt.replace(/^(CLASS-DATA|DATA)\\s+/i, '').replace(/\\.$/, '').trim();
      const dm = body.match(/^(\\S+)\\s+(TYPE\\s+REF\\s+TO|TYPE|LIKE)\\s+([^\\s]+)(.*)$/i);
      if (dm) {{
        const tail = dm[4] || '';
        const vm = tail.match(/\\bVALUE\\s+(.+)$/i);
        attributes.push({{
          name: dm[1].toUpperCase(), level: lvl, visibility, readOnly: /\\bREAD-ONLY\\b/i.test(tail),
          typing: dm[2].toUpperCase().replace(/\\s+/g, ' '), type: dm[3].toUpperCase(),
          initialValue: vm ? vm[1].trim() : '', description: doc,
        }});
      }}
    }} else if (/^(CLASS-METHODS|METHODS)\\s+/.test(up)) {{
      const lvl = up.startsWith('CLASS-METHODS') ? 'Static Method' : 'Instance Method';
      const parsed = parseMethodSigJs(stmt, lvl, visibility, doc);
      if (parsed) methods.push(parsed);
    }}
  }}

  // Extract METHOD ... ENDMETHOD implementations
  const implMap = {{}};
  let curM = null, curLines = [];
  for (const ln of implCode.split(/\\r?\\n/)) {{
    const mm = ln.match(/^\\s*METHOD\\s+([^\\s.]+)\\s*\\.\\s*$/i);
    if (mm) {{ curM = mm[1].toUpperCase(); curLines = [ln]; }}
    else if (curM) {{
      curLines.push(ln);
      if (/^\\s*ENDMETHOD\\s*\\.\\s*$/i.test(ln)) {{ implMap[curM] = curLines.join('\\n'); curM = null; curLines = []; }}
    }}
  }}
  const byName = Object.fromEntries(methods.map(m => [m.name, m]));
  for (const [mname, mcode] of Object.entries(implMap)) {{
    if (byName[mname]) byName[mname].code = mcode;
    else methods.push({{
      name: mname, level: 'Instance Method', visibility: 'Public', redefinition: false, forTesting: false,
      description: `Implements ${{mname}}`, parameters: [], exceptions: [], code: mcode,
    }});
  }}

  const sections = {{ PUBLIC: '', PROTECTED: '', PRIVATE: '' }};
  if (isIntf) sections.PUBLIC = defCode;
  else {{
    const srx = /^\\s*(PUBLIC|PROTECTED|PRIVATE)\\s+SECTION\\s*\\./gim;
    const sm = [];
    let x;
    while ((x = srx.exec(defCode)) !== null) sm.push({{ sec: x[1].toUpperCase(), idx: x.index }});
    for (let i = 0; i < sm.length; i++) {{
      sections[sm[i].sec] = defCode.slice(sm[i].idx, i + 1 < sm.length ? sm[i + 1].idx : defCode.length).trim();
    }}
  }}

  const files = [path];
  if (xmlStr) files.push(path.replace(/\\.abap$/, '.xml'));
  if (localsDef) files.push(path.replace(/\\.clas\\.abap$/, '.clas.locals_def.abap'));
  if (localsImp) files.push(path.replace(/\\.clas\\.abap$/, '.clas.locals_imp.abap'));

  return {{
    name, kind: isIntf ? 'INTF' : 'CLAS', classType, folder, description: desc,
    superclass: supM ? supM[1].toUpperCase() : '', final: isFinal, forTesting: isTesting,
    instantiation: 'Public', status: 'Active', interfaces, attributes, methods,
    sections, fullSource: raw, localsDef: localsDef || '', localsImp: localsImp || '', files,
  }};
}}

function parseDdicFromFiles(fileMap) {{
  const ddic = {{}};
  for (const [path, text] of Object.entries(fileMap)) {{
    if (path.endsWith('.doma.xml')) {{
      const name = xmlTag(text, 'DOMNAME');
      const fixedValues = xmlBlocks(text, 'DD07V').map(b => ({{ value: xmlTag(b, 'DOMVALUE_L'), description: xmlTag(b, 'DDTEXT') }}));
      ddic[name] = {{
        name, kind: 'DOMA', description: xmlTag(text, 'DDTEXT'), datatype: xmlTag(text, 'DATATYPE'),
        length: Number(xmlTag(text, 'LENG') || 0), lowercase: xmlTag(text, 'LOWERCASE') === 'X', fixedValues, file: path,
      }};
    }} else if (path.endsWith('.dtel.xml')) {{
      const name = xmlTag(text, 'ROLLNAME');
      ddic[name] = {{
        name, kind: 'DTEL', description: xmlTag(text, 'DDTEXT'), domain: xmlTag(text, 'DOMNAME'),
        shortLabel: xmlTag(text, 'SCRTEXT_S'), mediumLabel: xmlTag(text, 'SCRTEXT_M'), longLabel: xmlTag(text, 'SCRTEXT_L'), file: path,
      }};
    }} else if (path.endsWith('.tabl.xml')) {{
      const name = xmlTag(text, 'TABNAME');
      const isStru = xmlTag(text, 'TABCLASS') === 'INTTAB';
      const fields = xmlBlocks(text, 'DD03P').map(b => ({{
        name: xmlTag(b, 'FIELDNAME'), key: xmlTag(b, 'KEYFLAG') === 'X',
        rollname: xmlTag(b, 'ROLLNAME'), datatype: xmlTag(b, 'DATATYPE'),
        comptype: xmlTag(b, 'COMPTYPE'), length: Number(xmlTag(b, 'LENG') || 0),
      }}));
      const ddlPath = path.replace(/\\.tabl\\.xml$/, isStru ? '.stru.asstruc' : '.tabl.asdbtab');
      ddic[name] = {{
        name, kind: isStru ? 'STRU' : 'TABL', description: xmlTag(text, 'DDTEXT'),
        deliveryClass: xmlTag(text, 'CONTFLAG'), fields, ddl: fileMap[ddlPath] || '',
        file: fileMap[ddlPath] ? ddlPath : path,
      }};
    }} else if (path.endsWith('.ttyp.xml')) {{
      const name = xmlTag(text, 'TYPENAME');
      const keys = xmlBlocks(text, 'DD42V').map(b => xmlTag(b, 'KEYFIELD')).filter(Boolean);
      ddic[name] = {{
        name, kind: 'TTYP', description: xmlTag(text, 'DDTEXT'), rowType: xmlTag(text, 'ROWTYPE'),
        accessMode: xmlTag(text, 'ACCESSMODE') === 'S' ? 'Sorted' : 'Standard', keys, file: path,
      }};
    }}
  }}
  return ddic;
}}

async function decodeFallbackSnapshot() {{
  const bin = atob(FALLBACK_B64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  const ds = new DecompressionStream('gzip');
  const stream = new Blob([bytes]).stream().pipeThrough(ds);
  const jsonText = await new Response(stream).text();
  const parsed = JSON.parse(jsonText);
  // Synthesize fullSource/sections when omitted from compact snapshot
  for (const obj of Object.values(parsed.oo)) {{
    if (!obj.fullSource) {{
      const parts = [
        `* Synthesized full source view for ${{obj.name}}`,
        ...(obj.methods || []).filter(m => m.code).map(m => m.code),
      ];
      obj.fullSource = parts.join('\\n\\n');
    }}
    if (!obj.sections) {{
      const secText = (vis) => [
        `${{vis}} SECTION.`,
        ...(obj.attributes || []).filter(a => a.visibility.toUpperCase() === vis).map(a => `  DATA ${{a.name}} ${{a.typing}} ${{a.type}}.`),
        ...(obj.methods || []).filter(m => m.visibility.toUpperCase() === vis).map(m => `  METHODS ${{m.name}}.`),
      ].join('\\n');
      obj.sections = {{ PUBLIC: secText('PUBLIC'), PROTECTED: secText('PROTECTED'), PRIVATE: secText('PRIVATE') }};
    }}
  }}
  return parsed;
}}

async function fetchLiveFromGitHub() {{
  const badge = document.getElementById('live-badge');
  const syncBtn = document.getElementById('btn-sync-gh');
  badge.textContent = 'Syncing GitHub...';
  syncBtn.disabled = true;

  try {{
    const treeUrl = `https://api.github.com/repos/${{GH_CFG.owner}}/${{GH_CFG.repo}}/git/trees/${{GH_CFG.branch}}?recursive=1`;
    const treeRes = await fetch(treeUrl, {{ cache: 'no-store' }});
    if (!treeRes.ok) throw new Error(`GitHub API HTTP ${{treeRes.status}}`);
    const treeData = await treeRes.json();
    const shortSha = (treeData.sha || '').slice(0, 7);

    const wanted = (treeData.tree || []).filter(item =>
      item.type === 'blob' && item.path.startsWith('src/') &&
      /\\.(clas\\.abap|clas\\.xml|clas\\.locals_def\\.abap|clas\\.locals_imp\\.abap|intf\\.abap|intf\\.xml|doma\\.xml|dtel\\.xml|tabl\\.xml|ttyp\\.xml|tabl\\.asdbtab|stru\\.asstruc)$/i.test(item.path)
    );

    const fileMap = {{}};
    const BATCH = 14;
    const bust = Date.now();
    for (let i = 0; i < wanted.length; i += BATCH) {{
      const slice = wanted.slice(i, i + BATCH);
      await Promise.all(slice.map(async (item) => {{
        const rawUrl = `https://raw.githubusercontent.com/${{GH_CFG.owner}}/${{GH_CFG.repo}}/${{GH_CFG.branch}}/${{item.path}}?t=${{bust}}`;
        const r = await fetch(rawUrl, {{ cache: 'no-store' }});
        if (r.ok) fileMap[item.path] = await r.text();
      }}));
    }}

    const oo = {{}};
    for (const [path, text] of Object.entries(fileMap)) {{
      if (path.endsWith('.clas.abap') || path.endsWith('.intf.abap')) {{
        const xmlStr = fileMap[path.replace(/\\.abap$/, '.xml')] || '';
        const lDef = fileMap[path.replace(/\\.clas\\.abap$/, '.clas.locals_def.abap')] || '';
        const lImp = fileMap[path.replace(/\\.clas\\.abap$/, '.clas.locals_imp.abap')] || '';
        const obj = parseOoFromFiles(path, text, xmlStr, lDef, lImp);
        oo[obj.name] = obj;
      }}
    }}
    // Propagate interface method signatures onto implementing classes
    for (const obj of Object.values(oo)) {{
      if (obj.kind !== 'CLAS') continue;
      for (const m of obj.methods) {{
        if (m.name.includes('~') && !m.parameters.length) {{
          const [iname, mshort] = m.name.split('~');
          const im = oo[iname]?.methods?.find(x => x.name === mshort);
          if (im) {{
            m.parameters = im.parameters;
            m.exceptions = im.exceptions;
            if (im.description) m.description = im.description;
          }}
        }}
      }}
    }}

    const ddic = parseDdicFromFiles(fileMap);
    MODEL = {{ oo, ddic, segw: DEFAULT_SEGW }};
    badge.innerHTML = `<span class="text-[var(--success)]">&#9679;</span> Live GitHub (${{GH_CFG.branch}}@${{shortSha}})`;
    setStatus('success', `Loaded ${{Object.keys(oo).length}} OO objects & ${{Object.keys(ddic).length}} SE11 DDIC objects live from GitHub (${{GH_CFG.owner}}/${{GH_CFG.repo}}@${{GH_CFG.branch}}).`);
    render();
  }} catch (err) {{
    if (!Object.keys(MODEL.oo).length) {{
      MODEL = await decodeFallbackSnapshot();
    }}
    badge.innerHTML = `<span class="text-[var(--warning)]">&#9679;</span> Embedded Snapshot (Live blocked/offline)`;
    setStatus('info', `Using embedded snapshot (${{err.message}}). Open viewer/se24-viewer.html directly in a browser for live GitHub sync.`);
    render();
  }} finally {{
    syncBtn.disabled = false;
  }}
}}

/* =====================================================================
   SAP GUI STATE, /n & /o COMMAND FIELD, AND SE24 / SE11 / SEGW UI
   ===================================================================== */
function createSession(tcode = 'SE24', overrides = {{}}) {{
  return {{
    id: Math.random().toString(36).slice(2, 8),
    tcode,
    objectName: 'ZCL_ADO_CTS_DIFF_UTILS',
    tab: 'Methods',
    viewMode: 'form',
    sectionName: 'PUBLIC',
    activeMethod: null,
    showSignature: true,
    methodFilter: '',
    attrFilter: '',
    ddicName: 'ZTS_ADO_TRANSPORT_DIFF',
    ddicTab: 'Fields',
    sidebarFilter: '',
    history: [],
    ...overrides,
  }};
}}

const app = {{
  sessions: [createSession('SE24')],
  activeIdx: 0,
  status: {{ type: 'info', text: 'Connecting to GitHub...' }},
}};

function cur() {{ return app.sessions[app.activeIdx]; }}
function setStatus(type, text) {{ app.status = {{ type, text }}; }}

const ABAP_KEYWORDS = new Set([
  'CLASS','ENDCLASS','INTERFACE','ENDINTERFACE','DEFINITION','IMPLEMENTATION','PUBLIC','PROTECTED','PRIVATE',
  'SECTION','FINAL','CREATE','INHERITING','FROM','INTERFACES','METHODS','CLASS-METHODS','METHOD','ENDMETHOD',
  'DATA','CLASS-DATA','CONSTANTS','IMPORTING','EXPORTING','CHANGING','RETURNING','RAISING','VALUE','REFERENCE',
  'TYPE','REF','TO','LIKE','OPTIONAL','DEFAULT','READ-ONLY','REDEFINITION','FOR','TESTING','DURATION','SHORT',
  'RISK','LEVEL','HARMLESS','IF','ELSEIF','ELSE','ENDIF','CASE','WHEN','OTHERS','ENDCASE','LOOP','AT','INTO',
  'ENDLOOP','WHILE','ENDWHILE','DO','TIMES','ENDDO','TRY','CATCH','CLEANUP','ENDTRY','RAISE','EXCEPTION','NEW',
  'RETURN','CONTINUE','EXIT','CLEAR','APPEND','INSERT','TABLE','MODIFY','SELECT','SINGLE','WHERE','AND','OR','NOT',
  'IN','IS','INITIAL','BOUND','SUPPLIED','ORDER','BY','DESCENDING','ASCENDING','APPENDING','ALL','ENTRIES',
  'CALL','FUNCTION','BADI','GET','TIME','STAMP','FIELD','MESSAGE','AUTHORITY-CHECK','OBJECT','ID','DUMMY','SPLIT',
  'READ','REPORT','SORT','COND','SWITCH','CONV','CORRESPONDING','REDUCE','INIT','NEXT','BASE','LINES','OF','WITH',
  'EMPTY','KEY','HASHED','SORTED','STANDARD','UNIQUE','RANGE','SUPER','ME','SY-SUBRC','SY-UNAME','SY-SYSID',
  'SY-DATUM','SY-UZEIT','SY-LANGU','ABAP_TRUE','ABAP_FALSE','XSDBOOL','LINE_EXISTS','NMAX','NMIN','STRLEN',
  'TO_LOWER','TO_UPPER','CONDENSE','SUBSTRING','REPLACE','CONCAT_LINES_OF','EXCEPTIONS','TABLES','MAX'
]);

function esc(s) {{ return String(s ?? '').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;'); }}
function isKnownSymbol(tok) {{ const u = tok.toUpperCase(); return Boolean(MODEL.oo[u] || MODEL.ddic[u]); }}

function highlightAbapLine(line) {{
  const trimmed = line.trimStart();
  if (trimmed.startsWith('*') || trimmed.startsWith('"')) return `<span class="abap-cmt">${{esc(line)}}</span>`;
  let codePart = line, cmtPart = '', inSq = false, inPipe = false;
  for (let i = 0; i < line.length; i++) {{
    const ch = line[i];
    if (ch === "'" && !inPipe) inSq = !inSq;
    else if (ch === '|' && !inSq && (i === 0 || line[i - 1] !== '\\\\')) inPipe = !inPipe;
    else if (ch === '"' && !inSq && !inPipe) {{ codePart = line.slice(0, i); cmtPart = line.slice(i); break; }}
  }}
  const tokenRx = /('(?:''|[^'])*'|\\|(?:\\\\.|[^|])*\\||\\b[A-Za-z_\\/][A-Za-z0-9_\\/-]*\\b|\\b\\d+\\b)/g;
  const html = esc(codePart).replace(tokenRx, (tok) => {{
    if (tok.startsWith("'") || tok.startsWith('|')) return `<span class="abap-str">${{tok}}</span>`;
    if (/^\\d+$/.test(tok)) return `<span class="abap-num">${{tok}}</span>`;
    const up = tok.toUpperCase();
    if (isKnownSymbol(up)) return `<span class="abap-link" data-nav-sym="${{up}}" title="Forward-navigate to ${{up}}">${{tok}}</span>`;
    if (ABAP_KEYWORDS.has(up)) return `<span class="abap-kw">${{tok}}</span>`;
    return tok;
  }});
  return html + (cmtPart ? `<span class="abap-cmt">${{esc(cmtPart)}}</span>` : '');
}}

function renderCodeBlock(code) {{
  const lines = (code || '').split('\\n');
  return `<div class="font-mono text-xs overflow-x-auto bg-[var(--card)] border border-[var(--border)] rounded-md">` +
    lines.map((ln, idx) =>
      `<div class="code-line flex">` +
        `<span class="code-gutter select-none text-right px-2 py-0.5 shrink-0" style="min-width:42px">${{idx + 1}}</span>` +
        `<span class="whitespace-pre px-2 py-0.5">${{highlightAbapLine(ln)}}</span>` +
      `</div>`
    ).join('') + `</div>`;
}}

function typeLink(typeName) {{
  if (!typeName) return '';
  const u = typeName.toUpperCase();
  if (MODEL.oo[u] || MODEL.ddic[u]) return `<button class="abap-link font-mono bg-transparent border-0 p-0 text-left" data-nav-sym="${{u}}">${{esc(u)}}</button>`;
  return `<span class="font-mono">${{esc(u)}}</span>`;
}}

function pushHistory() {{
  const s = cur();
  s.history.push({{
    tcode: s.tcode, objectName: s.objectName, tab: s.tab, viewMode: s.viewMode,
    sectionName: s.sectionName, activeMethod: s.activeMethod, ddicName: s.ddicName, ddicTab: s.ddicTab,
  }});
  if (s.history.length > 40) s.history.shift();
}}

function goBack() {{
  const s = cur();
  if (!s.history.length) return;
  Object.assign(s, s.history.pop());
  setStatus('info', `Returned to ${{s.tcode}}${{s.tcode === 'SE24' ? ' (' + s.objectName + ')' : ''}}.`);
  render();
}}

function executeCommand(rawInput) {{
  const cmd = String(rawInput || '').trim().toUpperCase();
  if (!cmd) return;
  const s = cur();
  const isInsideTx = s.tcode !== 'SESSION_MANAGER';

  if (cmd === '/I') {{
    if (app.sessions.length > 1) {{
      app.sessions.splice(app.activeIdx, 1);
      app.activeIdx = Math.max(0, app.activeIdx - 1);
      setStatus('success', `Closed session. Active session: ${{app.activeIdx + 1}} (${{cur().tcode}}).`);
    }} else {{
      s.tcode = 'SESSION_MANAGER'; s.activeMethod = null; s.history = [];
      setStatus('info', 'Last session returned to SAP Easy Access (SESSION_MANAGER).');
    }}
    render(); return;
  }}

  if (cmd === '/N') {{
    s.tcode = 'SESSION_MANAGER'; s.activeMethod = null; s.history = [];
    setStatus('success', 'Exited to SAP Easy Access. You may now enter SE11, SE24, or SEGW directly without /n.');
    render(); return;
  }}

  if (cmd === '/O') {{
    if (app.sessions.length >= MAX_SESSIONS) {{
      setStatus('error', `Maximum number of SAP GUI sessions (${{MAX_SESSIONS}}) reached.`);
      render(); return;
    }}
    app.sessions.push(createSession('SESSION_MANAGER'));
    app.activeIdx = app.sessions.length - 1;
    setStatus('success', `Opened Session ${{app.activeIdx + 1}} (SAP Easy Access).`);
    render(); return;
  }}

  let prefix = '', target = cmd;
  if (cmd.startsWith('/N')) {{ prefix = '/N'; target = cmd.slice(2).trim(); }}
  else if (cmd.startsWith('/O')) {{ prefix = '/O'; target = cmd.slice(2).trim(); }}
  else if (cmd.startsWith('/')) {{
    setStatus('error', `Invalid command "${{cmd}}". Supported prefixes: /n, /o, /i.`);
    render(); return;
  }}

  if (!VALID_TCODES.has(target)) {{
    setStatus('error', `Transaction ${{target || cmd}} does not exist. Available transactions: SE24, SE11, SEGW.`);
    render(); return;
  }}

  if (isInsideTx && !prefix) {{
    setStatus('error', `Already inside transaction ${{s.tcode}}. Prefix with /n${{target}} (replace current session) or /o${{target}} (open in new session).`);
    render(); return;
  }}

  if (prefix === '/O') {{
    if (app.sessions.length >= MAX_SESSIONS) {{
      setStatus('error', `Maximum number of SAP GUI sessions (${{MAX_SESSIONS}}) reached. Close a session with /i first.`);
      render(); return;
    }}
    app.sessions.push(createSession(target));
    app.activeIdx = app.sessions.length - 1;
    setStatus('success', `Opened transaction ${{target}} in new Session ${{app.activeIdx + 1}}.`);
    render(); return;
  }}

  s.tcode = target; s.activeMethod = null; s.viewMode = 'form'; s.history = [];
  setStatus('success', `Switched to transaction ${{target}}${{prefix ? ' via ' + prefix + target : ''}}.`);
  render();
}}

function navigateSymbol(sym) {{
  const u = sym.toUpperCase();
  const s = cur();
  if (MODEL.oo[u]) {{
    pushHistory();
    s.tcode = 'SE24'; s.objectName = u;
    s.tab = MODEL.oo[u].kind === 'INTF' && !MODEL.oo[u].methods.length ? 'Attributes' : 'Methods';
    s.viewMode = 'form'; s.activeMethod = null;
    setStatus('info', `Forward-navigated to ${{u}} in SE24.`);
    render();
  }} else if (MODEL.ddic[u]) {{
    pushHistory();
    s.tcode = 'SE11'; s.ddicName = u; s.ddicTab = 'Fields';
    setStatus('info', `Forward-navigated to ${{u}} in SE11.`);
    render();
  }}
}}

function openMethod(className, methodName) {{
  const s = cur();
  pushHistory();
  s.tcode = 'SE24'; s.objectName = className; s.tab = 'Methods'; s.viewMode = 'form'; s.activeMethod = methodName;
  setStatus('info', `Displaying method ${{className}}=>${{methodName}}. Press F3 to return.`);
  render();
}}

function renderSessionBar() {{
  document.getElementById('session-bar').innerHTML = app.sessions.map((sess, idx) => {{
    const active = idx === app.activeIdx;
    const label = sess.tcode === 'SESSION_MANAGER' ? 'Easy Access'
                : sess.tcode === 'SE24' ? `SE24: ${{sess.objectName}}`
                : sess.tcode === 'SE11' ? `SE11: ${{sess.ddicName}}`
                : `SEGW: ${{MODEL.segw?.project || 'ZADO_CTS_PROMOTE_SRV'}}`;
    return `<div class="flex items-center rounded border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
      <button data-switch-sess="${{idx}}" class="px-2 py-0.5 bg-transparent border-0 cursor-pointer font-mono text-xs">[${{idx + 1}}] ${{esc(label)}}</button>
      ${{app.sessions.length > 1 ? `<button data-close-sess="${{idx}}" title="Close Session (/i)" class="px-1.5 py-0.5 bg-transparent border-0 cursor-pointer text-xs">&times;</button>` : ''}}
    </div>`;
  }}).join('');
}}

function renderSidebar() {{
  const s = cur();
  const q = s.sidebarFilter.trim().toUpperCase();
  const ooList = Object.values(MODEL.oo);
  const groups = [
    {{ title: 'Core Classes & Interfaces', items: ooList.filter(o => o.folder === 'core') }},
    {{ title: 'BAdI Implementations', items: ooList.filter(o => o.folder === 'badi') }},
    {{ title: 'Gateway & STMS Promoter', items: ooList.filter(o => o.folder === 'gateway') }},
    {{ title: 'ABAP Unit Tests', items: ooList.filter(o => o.folder === 'tests') }},
  ];
  let html = '';
  for (const g of groups) {{
    const matched = g.items.filter(o => !q || o.name.includes(q) || o.description.toUpperCase().includes(q) || o.methods.some(m => m.name.includes(q)));
    if (!matched.length) continue;
    html += `<div><div class="font-semibold text-[var(--muted-foreground)] uppercase mb-1 text-xs">${{esc(g.title)}}</div><div class="space-y-1">`;
    for (const o of matched) {{
      const active = s.tcode === 'SE24' && s.objectName === o.name;
      const badge = o.kind === 'INTF' ? 'INTF' : (o.classType.startsWith('Exception') ? 'CX' : 'CLAS');
      html += `<button data-open-oo="${{o.name}}" class="w-full text-left px-2 py-1 rounded flex items-center justify-between gap-1 cursor-pointer border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
        <span class="font-mono truncate">${{esc(o.name)}}</span><span class="shrink-0 font-mono text-xs">${{badge}}</span></button>`;
    }}
    html += `</div></div>`;
  }}
  const ddicItems = Object.values(MODEL.ddic).filter(d => !q || d.name.includes(q) || d.description.toUpperCase().includes(q));
  const tables = ddicItems.filter(d => d.kind === 'TABL');
  const structs = ddicItems.filter(d => d.kind === 'STRU');
  if (tables.length || (q && ddicItems.length)) {{
    const shown = q ? ddicItems.slice(0, 14) : [...tables, ...structs.slice(0, 6)];
    html += `<div><div class="font-semibold text-[var(--muted-foreground)] uppercase mb-1 text-xs">SE11 DDIC (${{Object.keys(MODEL.ddic).length}})</div><div class="space-y-1">`;
    for (const d of shown) {{
      const active = s.tcode === 'SE11' && s.ddicName === d.name;
      html += `<button data-nav-sym="${{d.name}}" class="w-full text-left px-2 py-1 rounded flex items-center justify-between gap-1 cursor-pointer border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
        <span class="font-mono truncate">${{esc(d.name)}}</span><span class="shrink-0 font-mono text-xs">${{d.kind}}</span></button>`;
    }}
    html += `</div></div>`;
  }}
  document.getElementById('sidebar-tree').innerHTML = html || `<div class="text-[var(--muted-foreground)]">Loading repository...</div>`;
}}

function renderQuickJump() {{
  const s = cur();
  const sel = document.getElementById('quick-jump');
  let opts = '<optgroup label="SE24 Classes & Interfaces">';
  for (const name of Object.keys(MODEL.oo).sort()) opts += `<option value="${{name}}" ${{s.tcode === 'SE24' && s.objectName === name ? 'selected' : ''}}>${{name}}</option>`;
  opts += '</optgroup><optgroup label="SE11 DDIC Objects">';
  for (const name of Object.keys(MODEL.ddic).sort()) opts += `<option value="${{name}}" ${{s.tcode === 'SE11' && s.ddicName === name ? 'selected' : ''}}>${{name}} (${{MODEL.ddic[name].kind}})</option>`;
  opts += '</optgroup>';
  sel.innerHTML = opts;
}}

function renderBreadcrumbs() {{
  const s = cur();
  const parts = [`<span class="font-mono font-semibold text-[var(--foreground)]">${{s.tcode}}</span>`];
  if (s.tcode === 'SE24') {{
    parts.push(`<button class="abap-link bg-transparent border-0 p-0 font-mono" data-open-oo="${{s.objectName}}">${{s.objectName}}</button>`);
    if (s.activeMethod) {{
      parts.push(`<button class="abap-link bg-transparent border-0 p-0" data-se24-tab="Methods">Methods</button>`);
      parts.push(`<span class="font-mono font-semibold text-[var(--foreground)]">${{esc(s.activeMethod)}}</span>`);
    }} else if (s.viewMode === 'source') parts.push(`<span>Source Code-Based</span>`);
    else if (s.viewMode === 'section') parts.push(`<span>${{s.sectionName}} SECTION</span>`);
    else if (s.viewMode === 'locals_def') parts.push(`<span>Local Definitions (CCDEF)</span>`);
    else if (s.viewMode === 'locals_imp') parts.push(`<span>Local Implementations (CCIMP)</span>`);
    else parts.push(`<span>${{s.tab}}</span>`);
  }} else if (s.tcode === 'SE11') {{
    parts.push(`<span class="font-mono font-semibold text-[var(--foreground)]">${{s.ddicName}}</span>`);
    parts.push(`<span>${{MODEL.ddic[s.ddicName]?.kind || ''}}</span>`);
  }} else if (s.tcode === 'SEGW') parts.push(`<span class="font-mono font-semibold text-[var(--foreground)]">${{MODEL.segw?.project || 'ZADO_CTS_PROMOTE_SRV'}}</span>`);
  else parts.push(`<span>SAP Easy Access</span>`);
  document.getElementById('breadcrumbs').innerHTML = parts.join('<span class="mx-1">&#8250;</span>');
}}

function renderEasyAccess() {{
  return `<div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-4 space-y-3">
    <div class="font-bold text-base">SAP Easy Access — Display Workspace</div>
    <div class="text-xs text-[var(--muted-foreground)]">
      You are at <code>SESSION_MANAGER</code>. Enter <strong>SE24</strong>, <strong>SE11</strong>, or <strong>SEGW</strong> directly in the top-left command field (without <code>/n</code>), or click below. Once inside a transaction, you must use <code>/n&lt;tcode&gt;</code> or <code>/o&lt;tcode&gt;</code>.
    </div>
    <div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <button data-exec-cmd="SE24" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SE24 — Class Builder</div>
        <div class="text-[var(--muted-foreground)]">Browse all ABAP classes &amp; interfaces, tabs, signatures, and method implementations.</div>
      </button>
      <button data-exec-cmd="SE11" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SE11 — ABAP Dictionary</div>
        <div class="text-[var(--muted-foreground)]">Inspect tables, ZTS_* structures, ZTT_* table types, ZDE_* data elements &amp; ZD_* domains.</div>
      </button>
      <button data-exec-cmd="SEGW" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SEGW — Gateway Service Builder</div>
        <div class="text-[var(--muted-foreground)]">Explore ZADO_CTS_PROMOTE_SRV Entity Types, Function Imports, and DPC_EXT code.</div>
      </button>
    </div>
  </div>`;
}}

function renderSignatureTable(method) {{
  if (!method.parameters.length && !method.exceptions.length) {{
    return `<div class="p-2.5 text-xs text-[var(--muted-foreground)] bg-[var(--sidebar)] border border-[var(--border)] rounded-md">
      ${{method.redefinition ? 'Redefined method — signature inherited from superclass/interface.' : 'No explicit parameters or exceptions declared.'}}
    </div>`;
  }}
  let html = `<div class="border border-[var(--border)] rounded-md overflow-x-auto bg-[var(--card)]">
    <div class="px-3 py-1.5 bg-[var(--secondary)] text-[var(--secondary-foreground)] font-semibold text-xs border-b border-[var(--border)]">Method Signature — ${{esc(method.name)}}</div>`;
  if (method.parameters.length) {{
    html += `<table class="text-xs w-full"><thead><tr><th>Parameter</th><th>Type</th><th>Pass By</th><th>Typing</th><th>Associated Type</th><th>Optional</th><th>Default</th></tr></thead><tbody>`;
    for (const p of method.parameters) {{
      html += `<tr><td class="font-mono font-semibold">${{esc(p.name)}}</td>
        <td><span class="px-1.5 py-0.5 rounded bg-[var(--sidebar)] font-mono">${{esc(p.kind)}}</span></td>
        <td class="font-mono">${{esc(p.passBy)}}</td><td class="font-mono">${{esc(p.typing)}}</td>
        <td>${{typeLink(p.type)}}</td><td class="text-center">${{p.optional ? '&#10003;' : ''}}</td>
        <td class="font-mono text-[var(--muted-foreground)]">${{esc(p.default)}}</td></tr>`;
    }}
    html += `</tbody></table>`;
  }}
  if (method.exceptions.length) {{
    html += `<div class="px-3 py-1.5 border-t border-[var(--border)] bg-[var(--sidebar)] text-xs flex flex-wrap items-center gap-2">
      <span class="font-semibold">Raising:</span> ${{method.exceptions.map(e => typeLink(e)).join(', ')}}</div>`;
  }}
  return html + `</div>`;
}}

function renderMethodView(obj, methodName) {{
  const s = cur();
  const idx = obj.methods.findIndex(m => m.name === methodName);
  const method = obj.methods[idx];
  if (!method) {{ s.activeMethod = null; return renderSe24(); }}
  const prevM = idx > 0 ? obj.methods[idx - 1].name : null;
  const nextM = idx < obj.methods.length - 1 ? obj.methods[idx + 1].name : null;

  return `<div class="space-y-3">
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex flex-wrap items-center gap-2 min-w-0">
          <button data-close-method="1" class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--sidebar)] text-xs font-medium cursor-pointer">&#8592; Methods (F3)</button>
          <span class="font-mono font-bold text-sm">${{esc(obj.name)}} &#8658; ${{esc(method.name)}}</span>
          <span class="px-2 py-0.5 rounded bg-[var(--secondary)] text-[var(--secondary-foreground)] text-xs">${{esc(method.visibility)}} &middot; ${{esc(method.level)}}</span>
        </div>
        <div class="flex flex-wrap items-center gap-1.5">
          <button id="btn-toggle-sig" class="px-2.5 py-1 rounded border border-[var(--border)] ${{s.showSignature ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}} text-xs font-medium cursor-pointer">Signature</button>
          <button ${{prevM ? `data-open-method="${{esc(prevM)}}"` : 'disabled'}} class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--sidebar)] text-xs cursor-pointer">&lsaquo; Prev</button>
          <button ${{nextM ? `data-open-method="${{esc(nextM)}}"` : 'disabled'}} class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--sidebar)] text-xs cursor-pointer">Next &rsaquo;</button>
          <button id="btn-copy-code" class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--sidebar)] text-xs cursor-pointer">Copy ABAP</button>
        </div>
      </div>
      ${{method.description ? `<div class="text-xs text-[var(--muted-foreground)]">${{esc(method.description)}}</div>` : ''}}
    </div>
    ${{s.showSignature ? renderSignatureTable(method) : ''}}
    <div>
      <div class="flex items-center justify-between mb-1 text-xs text-[var(--muted-foreground)]">
        <span>ABAP Editor — Display Method Implementation</span>
        <span class="font-mono">${{method.code ? method.code.split('\\n').length + ' lines' : 'Interface declaration'}}</span>
      </div>
      ${{method.code ? renderCodeBlock(method.code) : `<div class="p-4 bg-[var(--card)] border border-[var(--border)] rounded-md text-xs text-[var(--muted-foreground)]">Interface declaration — see implementing class for method code.</div>`}}
    </div>
  </div>`;
}}

function renderSe24() {{
  const s = cur();
  const obj = MODEL.oo[s.objectName] || Object.values(MODEL.oo)[0];
  if (!obj) return `<div class="p-4 text-xs text-[var(--muted-foreground)]">Loading ABAP classes from GitHub...</div>`;
  s.objectName = obj.name;
  if (s.activeMethod) return renderMethodView(obj, s.activeMethod);

  const tabs = ['Properties','Interfaces','Friends','Attributes','Methods','Events','Types','Aliases'];
  let html = `<div class="space-y-3">
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex flex-wrap items-center gap-2 min-w-0">
          <span class="text-xs font-semibold text-[var(--muted-foreground)] uppercase">${{obj.kind === 'INTF' ? 'Interface' : 'Class'}}</span>
          <span class="font-mono font-bold text-base">${{esc(obj.name)}}</span>
          <span class="px-2 py-0.5 rounded-full border border-[var(--border)] text-[var(--success)] font-semibold text-xs">&#9679; Active</span>
          <span class="px-2 py-0.5 rounded bg-[var(--sidebar)] text-xs">${{esc(obj.classType)}}</span>
        </div>
        <div class="flex flex-wrap items-center gap-1.5 text-xs">
          <button data-view-mode="form" class="px-2.5 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'form' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">Form-Based</button>
          <button data-view-mode="source" class="px-2.5 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'source' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">Source Code-Based</button>
          ${{obj.kind === 'CLAS' ? `
            <button data-section="PUBLIC" class="px-2 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'section' && s.sectionName === 'PUBLIC' ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}}">Public Sec.</button>
            <button data-section="PROTECTED" class="px-2 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'section' && s.sectionName === 'PROTECTED' ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}}">Protected</button>
            <button data-section="PRIVATE" class="px-2 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'section' && s.sectionName === 'PRIVATE' ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}}">Private</button>
          ` : ''}}
          ${{obj.localsDef ? `<button data-view-mode="locals_def" class="px-2 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'locals_def' ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}}">Local Defs</button>` : ''}}
          ${{obj.localsImp ? `<button data-view-mode="locals_imp" class="px-2 py-1 rounded border border-[var(--border)] cursor-pointer ${{s.viewMode === 'locals_imp' ? 'bg-[var(--primary)] text-[var(--primary-foreground)]' : 'bg-[var(--sidebar)]'}}">Local Imps</button>` : ''}}
        </div>
      </div>
      <div class="flex flex-wrap items-center gap-4 text-xs text-[var(--muted-foreground)]">
        <span><strong>Description:</strong> ${{esc(obj.description || '—')}}</span>
        ${{obj.superclass ? `<span><strong>Superclass:</strong> ${{typeLink(obj.superclass)}}</span>` : ''}}
        <span><strong>Folder:</strong> <span class="font-mono">src/${{esc(obj.folder)}}/</span></span>
      </div>
    </div>`;

  if (s.viewMode === 'source') return html + renderCodeBlock(obj.fullSource) + `</div>`;
  if (s.viewMode === 'section') return html + renderCodeBlock(obj.sections[s.sectionName] || `* No ${{s.sectionName}} SECTION declared.`) + `</div>`;
  if (s.viewMode === 'locals_def') return html + renderCodeBlock(obj.localsDef) + `</div>`;
  if (s.viewMode === 'locals_imp') return html + renderCodeBlock(obj.localsImp) + `</div>`;

  html += `<div class="sap-panel rounded-lg">
    <div class="sap-tabbar flex overflow-x-auto px-2 pt-1.5 gap-1">`;
  for (const t of tabs) {{
    const cnt = t === 'Methods' ? obj.methods.length : t === 'Attributes' ? obj.attributes.length : t === 'Interfaces' ? obj.interfaces.length : null;
    const isAct = s.tab === t;
    html += `<button data-se24-tab="${{t}}" class="px-3 py-1.5 text-xs whitespace-nowrap cursor-pointer rounded-t ${{isAct ? 'sap-tab-active' : 'sap-tab-idle'}}">${{t}}${{cnt !== null ? ` (${{cnt}})` : ''}}</button>`;
  }}
  html += `</div><div class="p-3">`;

  if (s.tab === 'Properties') {{
    html += `<div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <div class="space-y-2 border border-[var(--border)] rounded-md p-3 bg-[var(--background)]">
        <div class="font-semibold border-b border-[var(--border)] pb-1">General Data</div>
        <div><strong>Object:</strong> <span class="font-mono">${{esc(obj.name)}}</span> (${{esc(obj.classType)}})</div>
        <div><strong>Description:</strong> ${{esc(obj.description)}}</div>
        <div><strong>Superclass:</strong> ${{obj.superclass ? typeLink(obj.superclass) : '—'}}</div>
        <div class="flex items-center gap-4 pt-1">
          <label class="flex items-center gap-1"><input type="checkbox" disabled ${{obj.final ? 'checked' : ''}} /> Final</label>
          <label class="flex items-center gap-1"><input type="checkbox" disabled checked /> Unicode Checks</label>
        </div>
      </div>
      <div class="space-y-2 border border-[var(--border)] rounded-md p-3 bg-[var(--background)]">
        <div class="font-semibold border-b border-[var(--border)] pb-1">GitHub Source Files</div>
        <div class="space-y-1 font-mono">${{obj.files.map(f => `<div class="px-2 py-1 rounded bg-[var(--card)] border border-[var(--border)]">${{esc(f)}}</div>`).join('')}}</div>
      </div>
    </div>`;
  }} else if (s.tab === 'Interfaces') {{
    html += !obj.interfaces.length
      ? `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No interfaces implemented.</div>`
      : `<div class="overflow-x-auto"><table class="text-xs w-full"><thead><tr><th>Interface</th><th>Description</th></tr></thead><tbody>` +
        obj.interfaces.map(inf => `<tr class="row-click"><td>${{typeLink(inf.name)}}</td><td class="text-[var(--muted-foreground)]">${{esc(MODEL.oo[inf.name]?.description || inf.description || 'SAP Standard Interface')}}</td></tr>`).join('') +
        `</tbody></table></div>`;
  }} else if (s.tab === 'Attributes') {{
    const q = s.attrFilter.trim().toUpperCase();
    const list = obj.attributes.filter(a => !q || a.name.includes(q) || a.type.includes(q));
    html += `<div class="mb-2 flex items-center justify-between gap-2">
      <input id="attr-filter" type="text" value="${{esc(s.attrFilter)}}" placeholder="Filter attributes..." class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs w-64" />
      <span class="text-xs text-[var(--muted-foreground)]">${{list.length}} attribute(s)</span></div>` +
      (!list.length ? `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No attributes defined.</div>` :
      `<div class="overflow-x-auto"><table class="text-xs w-full"><thead><tr><th>Attribute</th><th>Level</th><th>Visibility</th><th>RO</th><th>Typing</th><th>Associated Type</th><th>Initial Value</th></tr></thead><tbody>` +
      list.map(a => `<tr class="row-click"><td class="font-mono font-semibold">${{esc(a.name)}}</td><td>${{esc(a.level)}}</td><td>${{esc(a.visibility)}}</td><td class="text-center">${{a.readOnly ? '&#10003;' : ''}}</td><td class="font-mono">${{esc(a.typing)}}</td><td>${{typeLink(a.type)}}</td><td class="font-mono text-[var(--muted-foreground)]">${{esc(a.initialValue)}}</td></tr>`).join('') +
      `</tbody></table></div>`);
  }} else if (s.tab === 'Methods') {{
    const q = s.methodFilter.trim().toUpperCase();
    const list = obj.methods.filter(m => !q || m.name.includes(q) || (m.description || '').toUpperCase().includes(q));
    html += `<div class="mb-2 flex flex-wrap items-center justify-between gap-2">
      <input id="method-filter" type="text" value="${{esc(s.methodFilter)}}" placeholder="Filter methods..." class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs w-64" />
      <span class="text-xs text-[var(--muted-foreground)]">Click any method row to view ABAP code &amp; signature</span></div>` +
      (!list.length ? `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No methods declared.</div>` :
      `<div class="overflow-x-auto"><table class="text-xs w-full"><thead><tr><th>Method</th><th>Level</th><th>Visibility</th><th>Signature</th><th>Lines</th><th>Description</th></tr></thead><tbody>` +
      list.map(m => {{
        const lc = m.code ? m.code.split('\\n').length : 0;
        const b = [m.redefinition ? 'Redef' : '', m.forTesting ? 'Test' : '', m.parameters.length ? `${{m.parameters.length}} param` : '', m.exceptions.length ? `${{m.exceptions.length}} exc` : ''].filter(Boolean).join(' · ');
        return `<tr class="row-click cursor-pointer" data-open-method="${{esc(m.name)}}"><td class="font-mono font-semibold text-[var(--link)]">${{esc(m.name)}}</td><td class="whitespace-nowrap">${{esc(m.level)}}</td><td>${{esc(m.visibility)}}</td><td class="whitespace-nowrap text-[var(--muted-foreground)]">${{esc(b || '—')}}</td><td class="font-mono text-right">${{lc || '—'}}</td><td class="text-[var(--muted-foreground)]">${{esc(m.description || '—')}}</td></tr>`;
      }}).join('') + `</tbody></table></div>`);
  }} else if (s.tab === 'Types') {{
    html += `<div class="p-4 text-xs bg-[var(--background)] border border-[var(--border)] rounded-md">
      <strong>0 Local Types</strong> — All ${{Object.keys(MODEL.ddic).length}} dictionary types live in SE11 (<code>ZTS_*</code>, <code>ZTT_*</code>, <code>ZDE_*</code>, <code>ZD_*</code>). Type <code>/nSE11</code> or <code>/oSE11</code> in the top-left command field to inspect them.</div>`;
  }} else {{
    html += `<div class="text-xs text-[var(--muted-foreground)] py-6 text-center">No ${{esc(s.tab)}} defined in ${{esc(obj.name)}}.</div>`;
  }}
  return html + `</div></div></div>`;
}}

function renderSe11() {{
  const s = cur();
  const d = MODEL.ddic[s.ddicName] || Object.values(MODEL.ddic)[0];
  if (!d) return `<div class="p-4 text-xs text-[var(--muted-foreground)]">Loading SE11 Dictionary from GitHub...</div>`;
  s.ddicName = d.name;

  const kinds = [
    {{ k: 'TABL', label: 'Tables' }}, {{ k: 'STRU', label: 'Structures (ZTS_*)' }},
    {{ k: 'TTYP', label: 'Table Types (ZTT_*)' }}, {{ k: 'DTEL', label: 'Data Elements (ZDE_*)' }}, {{ k: 'DOMA', label: 'Domains (ZD_*)' }},
  ];
  let html = `<div class="space-y-3">
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex flex-wrap items-center gap-2">
          <span class="text-xs font-semibold text-[var(--muted-foreground)] uppercase">SE11 ${{d.kind}}</span>
          <span class="font-mono font-bold text-base">${{esc(d.name)}}</span>
          <span class="px-2 py-0.5 rounded-full border border-[var(--border)] text-[var(--success)] font-semibold text-xs">&#9679; Active</span>
        </div>
        <span class="font-mono text-xs text-[var(--muted-foreground)]">${{esc(d.file)}}</span>
      </div>
      <div class="text-xs text-[var(--muted-foreground)]">${{esc(d.description)}}</div>
      <div class="flex flex-wrap gap-1.5 pt-1">` +
      kinds.map(g => {{
        const items = Object.values(MODEL.ddic).filter(x => x.kind === g.k).sort((a,b) => a.name.localeCompare(b.name));
        return `<select data-ddic-pick="${{g.k}}" class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs font-mono">
          <option value="">${{g.label}} (${{items.length}})</option>
          ${{items.map(x => `<option value="${{x.name}}" ${{x.name === d.name ? 'selected' : ''}}>${{x.name}}</option>`).join('')}}</select>`;
      }}).join('') + `</div></div>`;

  html += `<div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-3">`;
  if (d.kind === 'TABL' || d.kind === 'STRU') {{
    html += `<div class="flex gap-2 border-b border-[var(--border)] pb-2 text-xs">
      <button data-ddic-tab="Fields" class="px-2.5 py-1 rounded cursor-pointer border border-[var(--border)] ${{s.ddicTab === 'Fields' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">Components (${{d.fields.length}})</button>
      <button data-ddic-tab="DDL" class="px-2.5 py-1 rounded cursor-pointer border border-[var(--border)] ${{s.ddicTab === 'DDL' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">ADT DDL Source</button>
    </div>` + (s.ddicTab === 'DDL' ? renderCodeBlock(d.ddl || '// DDL unavailable') :
      `<div class="overflow-x-auto"><table class="text-xs w-full"><thead><tr><th>Component</th><th>Key</th><th>Component Type</th><th>Data Type</th><th>Length</th></tr></thead><tbody>` +
      d.fields.map(f => `<tr class="row-click"><td class="font-mono font-semibold">${{esc(f.name)}}</td><td class="text-center">${{f.key ? '&#128273;' : ''}}</td><td>${{f.rollname ? typeLink(f.rollname) : '—'}}</td><td class="font-mono">${{esc(f.datatype || (f.comptype === 'E' ? 'DTEL' : f.comptype))}}</td><td class="font-mono">${{f.length || '—'}}</td></tr>`).join('') +
      `</tbody></table></div>`);
  }} else if (d.kind === 'DTEL') {{
    html += `<div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <div class="space-y-1.5"><div><strong>Domain:</strong> ${{typeLink(d.domain)}}</div><div><strong>Description:</strong> ${{esc(d.description)}}</div></div>
      <div class="space-y-1.5"><div><strong>Short:</strong> ${{esc(d.shortLabel)}}</div><div><strong>Medium:</strong> ${{esc(d.mediumLabel)}}</div><div><strong>Long:</strong> ${{esc(d.longLabel)}}</div></div></div>`;
  }} else if (d.kind === 'DOMA') {{
    html += `<div class="flex flex-wrap gap-4 text-xs pb-2 border-b border-[var(--border)]">
      <span><strong>Data Type:</strong> <span class="font-mono">${{esc(d.datatype)}}</span></span>
      <span><strong>Length:</strong> <span class="font-mono">${{d.length}}</span></span>
      <span><strong>Lowercase:</strong> ${{d.lowercase ? 'Yes' : 'No'}}</span></div>` +
      (d.fixedValues.length
        ? `<table class="text-xs w-full"><thead><tr><th>Fixed Value</th><th>Description</th></tr></thead><tbody>` +
          d.fixedValues.map(v => `<tr><td class="font-mono font-semibold">${{esc(v.value || '(blank)')}}</td><td>${{esc(v.description)}}</td></tr>`).join('') + `</tbody></table>`
        : `<div class="text-xs text-[var(--muted-foreground)]">No fixed values.</div>`);
  }} else if (d.kind === 'TTYP') {{
    html += `<div class="space-y-1.5 text-xs"><div><strong>Line Type:</strong> ${{typeLink(d.rowType)}}</div><div><strong>Access:</strong> ${{esc(d.accessMode)}}</div><div><strong>Keys:</strong> <span class="font-mono">${{d.keys.length ? d.keys.join(', ') : '(Empty / Default Key)'}}</span></div></div>`;
  }}
  return html + `</div></div>`;
}}

function renderSegw() {{
  const s = MODEL.segw || DEFAULT_SEGW;
  return `<div class="space-y-3">
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex items-center gap-2"><span class="text-xs font-semibold text-[var(--muted-foreground)] uppercase">SEGW Project</span><span class="font-mono font-bold text-base">${{esc(s.project)}}</span></div>
        <div class="flex items-center gap-2 text-xs"><span>MPC_EXT: ${{typeLink(s.mpcExt)}}</span><span>DPC_EXT: ${{typeLink(s.dpcExt)}}</span></div>
      </div>
      <div class="text-xs text-[var(--muted-foreground)] mt-1">${{esc(s.description)}}</div>
    </div>
    <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
      <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
        <div class="flex items-center justify-between text-xs"><span class="font-semibold">Entity: <span class="font-mono">${{esc(s.entityType.name)}}</span></span><span>ABAP: ${{typeLink(s.entityType.abapStructure)}}</span></div>
        <div class="overflow-x-auto"><table class="text-xs w-full"><thead><tr><th>Property</th><th>Key</th><th>EDM Type</th><th>Filter</th><th>ABAP</th></tr></thead><tbody>
          ${{s.entityType.properties.map(p => `<tr><td class="font-mono font-semibold">${{esc(p.name)}}</td><td class="text-center">${{p.key ? '&#128273;' : ''}}</td><td class="font-mono">${{esc(p.edm)}}</td><td class="text-center">${{p.filterable ? '&#10003;' : ''}}</td><td class="font-mono text-[var(--muted-foreground)]">${{esc(p.abap)}}</td></tr>`).join('')}}
        </tbody></table></div>
      </div>
      <div class="space-y-3">
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
          <div class="flex items-center justify-between text-xs"><span class="font-semibold">Function Import: <span class="font-mono">${{esc(s.functionImport.name)}}</span></span><span class="px-2 py-0.5 rounded bg-[var(--primary)] text-[var(--primary-foreground)] font-mono">${{s.functionImport.httpMethod}}</span></div>
          <table class="text-xs w-full"><thead><tr><th>Parameter</th><th>EDM Type</th><th>Required</th></tr></thead><tbody>
            ${{s.functionImport.parameters.map(p => `<tr><td class="font-mono font-semibold">${{esc(p.name)}}</td><td class="font-mono">${{esc(p.edm)}}</td><td>${{p.required ? 'Required' : 'Optional'}}</td></tr>`).join('')}}
          </tbody></table>
        </div>
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
          <div class="font-semibold text-xs">Service Implementation (click to open ABAP code in SE24)</div>
          <div class="space-y-1.5 text-xs">${{s.operations.map(o => `<button data-segw-jump="${{o.dpc}}|${{o.method}}" class="w-full text-left px-2.5 py-2 rounded border border-[var(--border)] bg-[var(--background)] cursor-pointer flex flex-col"><span class="font-semibold">${{esc(o.op)}}</span><span class="font-mono text-[var(--link)]">${{esc(o.dpc)}} &#8658; ${{esc(o.method)}}</span></button>`).join('')}}</div>
        </div>
      </div>
    </div>
  </div>`;
}}

function renderStatusBar() {{
  const s = cur();
  const bar = document.getElementById('status-bar');
  const icon = app.status.type === 'error' ? '&#10006; ' : (app.status.type === 'success' ? '&#10004; ' : '&#9432; ');
  bar.className = `border-t border-[var(--border)] px-3 py-1.5 flex flex-wrap items-center justify-between gap-2 text-xs status-${{app.status.type}}`;
  document.getElementById('status-msg').innerHTML = icon + esc(app.status.text);
  document.getElementById('status-meta').innerHTML = `<span>T-Code: <strong>${{s.tcode}}</strong></span><span>Session: <strong>${{app.activeIdx + 1}}/${{app.sessions.length}}</strong></span><span>${{GH_CFG.owner}}/${{GH_CFG.repo}}</span>`;
}}

function render() {{
  const s = cur();
  document.getElementById('tcode-input').placeholder = s.tcode === 'SESSION_MANAGER' ? 'SE11, SE24, SEGW' : '/nSE11 or /oSE11';
  document.getElementById('btn-back').disabled = s.history.length === 0;
  renderSessionBar();
  renderSidebar();
  renderQuickJump();
  renderBreadcrumbs();
  renderStatusBar();

  const main = document.getElementById('main-pane');
  if (s.tcode === 'SESSION_MANAGER') main.innerHTML = renderEasyAccess();
  else if (s.tcode === 'SE24') main.innerHTML = renderSe24();
  else if (s.tcode === 'SE11') main.innerHTML = renderSe11();
  else main.innerHTML = renderSegw();

  const mf = document.getElementById('method-filter');
  if (mf) mf.oninput = (e) => {{ s.methodFilter = e.target.value; render(); document.getElementById('method-filter')?.focus(); }};
  const af = document.getElementById('attr-filter');
  if (af) af.oninput = (e) => {{ s.attrFilter = e.target.value; render(); document.getElementById('attr-filter')?.focus(); }};
  const copyBtn = document.getElementById('btn-copy-code');
  if (copyBtn) copyBtn.onclick = () => {{
    const m = MODEL.oo[s.objectName]?.methods.find(x => x.name === s.activeMethod);
    if (m?.code && navigator.clipboard) {{ navigator.clipboard.writeText(m.code); copyBtn.textContent = 'Copied!'; setTimeout(() => copyBtn.textContent = 'Copy ABAP', 1400); }}
  }};
  const sigBtn = document.getElementById('btn-toggle-sig');
  if (sigBtn) sigBtn.onclick = () => {{ s.showSignature = !s.showSignature; render(); }};
  document.querySelectorAll('[data-ddic-pick]').forEach(sel => {{ sel.onchange = (e) => {{ if (e.target.value) navigateSymbol(e.target.value); }}; }});
}}

document.addEventListener('click', (e) => {{
  const execEl = e.target.closest('[data-exec-cmd]'); if (execEl) {{ executeCommand(execEl.dataset.execCmd); return; }}
  const swSess = e.target.closest('[data-switch-sess]'); if (swSess) {{ app.activeIdx = Number(swSess.dataset.switchSess); setStatus('info', `Switched to Session ${{app.activeIdx + 1}} (${{cur().tcode}}).`); render(); return; }}
  const clSess = e.target.closest('[data-close-sess]'); if (clSess) {{ const idx = Number(clSess.dataset.closeSess); if (app.sessions.length > 1) {{ app.sessions.splice(idx, 1); app.activeIdx = Math.min(app.activeIdx, app.sessions.length - 1); render(); }} return; }}
  const ooEl = e.target.closest('[data-open-oo]'); if (ooEl) {{ navigateSymbol(ooEl.dataset.openOo); return; }}
  const symEl = e.target.closest('[data-nav-sym]'); if (symEl) {{ navigateSymbol(symEl.dataset.navSym); return; }}
  const methEl = e.target.closest('[data-open-method]'); if (methEl && !methEl.disabled) {{ openMethod(cur().objectName, methEl.dataset.openMethod); return; }}
  const closeM = e.target.closest('[data-close-method]'); if (closeM) {{ cur().activeMethod = null; render(); return; }}
  const tabEl = e.target.closest('[data-se24-tab]'); if (tabEl) {{ cur().tab = tabEl.dataset.se24Tab; cur().viewMode = 'form'; cur().activeMethod = null; render(); return; }}
  const vmEl = e.target.closest('[data-view-mode]'); if (vmEl) {{ cur().viewMode = vmEl.dataset.viewMode; cur().activeMethod = null; render(); return; }}
  const secEl = e.target.closest('[data-section]'); if (secEl) {{ cur().viewMode = 'section'; cur().sectionName = secEl.dataset.section; cur().activeMethod = null; render(); return; }}
  const ddicTabEl = e.target.closest('[data-ddic-tab]'); if (ddicTabEl) {{ cur().ddicTab = ddicTabEl.dataset.ddicTab; render(); return; }}
  const segwJump = e.target.closest('[data-segw-jump]'); if (segwJump) {{ const [cls, meth] = segwJump.dataset.segwJump.split('|'); openMethod(cls, meth); return; }}
}});

document.getElementById('btn-back').onclick = goBack;
document.getElementById('btn-exit-home').onclick = () => executeCommand('/n');
document.getElementById('btn-cancel-sess').onclick = () => executeCommand('/i');
document.getElementById('btn-sync-gh').onclick = fetchLiveFromGitHub;
document.getElementById('sidebar-filter').oninput = (e) => {{ cur().sidebarFilter = e.target.value; renderSidebar(); }};
document.getElementById('quick-jump').onchange = (e) => navigateSymbol(e.target.value);
document.getElementById('tcode-form').onsubmit = (e) => {{
  e.preventDefault();
  const inp = document.getElementById('tcode-input');
  executeCommand(inp.value);
  if (app.status.type !== 'error') inp.value = '';
}};
document.addEventListener('keydown', (e) => {{
  if (e.key === 'F3' || (e.key === 'Escape' && cur().activeMethod)) {{
    e.preventDefault();
    if (cur().activeMethod) {{ cur().activeMethod = null; render(); }} else goBack();
  }}
}});
const themeBtn = document.getElementById('btn-theme');
if (themeBtn) themeBtn.onclick = () => document.documentElement.classList.toggle('dark');

render();
fetchLiveFromGitHub();
</script>
</body>
</html>
"""


def main():
    spec = spec_from_file_location("se24_parser", PARSER_PATH)
    mod = module_from_spec(spec)
    spec.loader.exec_module(mod)
    model = mod.build_model()
    for obj in model["oo"].values():
        obj.pop("fullSource", None)
        obj.pop("sections", None)
    gz = gzip.compress(json.dumps(model, separators=(",", ":"), ensure_ascii=False).encode("utf-8"), compresslevel=9)
    b64 = base64.b64encode(gz).decode("ascii")

    viewer_dir = REPO / "viewer"
    viewer_dir.mkdir(exist_ok=True)
    out_offline = viewer_dir / "se24-viewer.html"
    out_offline.write_text(build_html(b64, mode="offline"), encoding="utf-8")

    # Also emit artifact template into scratch for native write_file creation
    scratch_art = Path("/Users/user/.gemini/antigravity/brain/4b91300f-5e52-4d6d-9312-cfa75d80368b/scratch/se24_live_artifact.html")
    scratch_art.write_text(build_html(b64, mode="artifact"), encoding="utf-8")

    print(f"Generated {out_offline} ({out_offline.stat().st_size:,} bytes, down from 434 KB!)")
    print(f"Generated {scratch_art} ({scratch_art.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
