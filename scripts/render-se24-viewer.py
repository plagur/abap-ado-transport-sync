#!/usr/bin/env python3
"""
Builds the self-contained interactive read-only SAP SE24 / SE11 / SEGW viewer
directly from the ABAP and SE11 DDIC files in src/.

Outputs:
  viewer/se24-viewer.html  (offline standalone browser viewer in the repository)
"""
import json
import sys
from importlib.util import spec_from_file_location, module_from_spec
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

REPO = Path(__file__).resolve().parent.parent
PARSER_PATH = REPO / "scripts" / "build-se24-viewer.py"


def render_html(model_json: str) -> str:
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>SAP GUI Viewer — SE24 / SE11 / SEGW (Display Only)</title>
  <style>
    :root {{
      --background: #f5f7fa;
      --content: #ffffff;
      --card: #ffffff;
      --sidebar: #edf2f7;
      --border: #d0d7de;
      --foreground: #1c2430;
      --muted-foreground: #576574;
      --primary: #0a6ed1;
      --primary-foreground: #ffffff;
      --secondary: #e5eef8;
      --secondary-foreground: #0a4d94;
      --link: #0a6ed1;
      --success: #107e3e;
      --warning: #b45309;
      --error: #bb0000;
      --error-bg: #fdecec;
      --success-bg: #e8f5ee;
    }}
    html.dark {{
      --background: #0f141c;
      --content: #161d27;
      --card: #161d27;
      --sidebar: #111720;
      --border: #2a3444;
      --foreground: #e6edf3;
      --muted-foreground: #8b9bb0;
      --primary: #4da3ff;
      --primary-foreground: #0b1118;
      --secondary: #1e2a3a;
      --secondary-foreground: #9bc8ff;
      --link: #58a6ff;
      --success: #3fb950;
      --warning: #d29922;
      --error: #f85149;
      --error-bg: #3b1719;
      --success-bg: #132e1e;
    }}
    * {{ box-sizing: border-box; }}
    body {{ margin: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: var(--background); color: var(--foreground); font-size: 13px; }}
    button, select, input {{ font: inherit; color: inherit; }}
    .flex {{ display: flex; }}
    .flex-col {{ flex-direction: column; }}
    .flex-wrap {{ flex-wrap: wrap; }}
    .flex-1 {{ flex: 1 1 0%; }}
    .items-center {{ align-items: center; }}
    .justify-between {{ justify-content: space-between; }}
    .gap-1 {{ gap: 4px; }} .gap-1\\.5 {{ gap: 6px; }} .gap-2 {{ gap: 8px; }} .gap-3 {{ gap: 12px; }} .gap-4 {{ gap: 16px; }}
    .p-1 {{ padding: 4px; }} .p-2 {{ padding: 8px; }} .p-3 {{ padding: 12px; }} .p-4 {{ padding: 16px; }}
    .px-2 {{ padding-left: 8px; padding-right: 8px; }} .px-2\\.5 {{ padding-left: 10px; padding-right: 10px; }} .px-3 {{ padding-left: 12px; padding-right: 12px; }}
    .py-0\\.5 {{ padding-top: 2px; padding-bottom: 2px; }} .py-1 {{ padding-top: 4px; padding-bottom: 4px; }} .py-1\\.5 {{ padding-top: 6px; padding-bottom: 6px; }} .py-2 {{ padding-top: 8px; padding-bottom: 8px; }}
    .m-0 {{ margin: 0; }} .mt-1 {{ margin-top: 4px; }} .mt-2 {{ margin-top: 8px; }} .mb-1 {{ margin-bottom: 4px; }} .mb-2 {{ margin-bottom: 8px; }} .mx-1 {{ margin-left: 4px; margin-right: 4px; }}
    .w-full {{ width: 100%; }} .w-36 {{ width: 148px; }} .w-64 {{ width: 260px; }} .min-w-0 {{ min-width: 0; }}
    .min-h-screen {{ min-height: 100vh; }}
    .shrink-0 {{ flex-shrink: 0; }}
    .overflow-x-auto {{ overflow-x: auto; }}
    .whitespace-nowrap {{ white-space: nowrap; }} .whitespace-pre {{ white-space: pre; }}
    .truncate {{ overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }}
    .text-left {{ text-align: left; }} .text-right {{ text-align: right; }} .text-center {{ text-align: center; }}
    .font-mono {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; }}
    .font-semibold {{ font-weight: 600; }} .font-bold {{ font-weight: 700; }} .font-medium {{ font-weight: 500; }}
    .text-xs {{ font-size: 12px; line-height: 1.4; }} .text-sm {{ font-size: 13px; line-height: 1.45; }} .text-base {{ font-size: 15px; }}
    .rounded {{ border-radius: 4px; }} .rounded-md {{ border-radius: 6px; }} .rounded-lg {{ border-radius: 8px; }} .rounded-full {{ border-radius: 9999px; }}
    .border {{ border: 1px solid var(--border); }} .border-b {{ border-bottom: 1px solid var(--border); }} .border-t {{ border-top: 1px solid var(--border); }} .border-r {{ border-right: 1px solid var(--border); }} .border-b-2 {{ border-bottom: 2px solid transparent; }}
    .cursor-pointer {{ cursor: pointer; }} .select-none {{ user-select: none; }} .uppercase {{ text-transform: uppercase; }}
    .grid {{ display: grid; }} .grid-cols-1 {{ grid-template-columns: repeat(1, minmax(0, 1fr)); }}
    @media (min-width: 768px) {{ .md\\:grid-cols-2 {{ grid-template-columns: repeat(2, minmax(0, 1fr)); }} .md\\:flex-row {{ flex-direction: row; }} .md\\:w-64 {{ width: 260px; }} }}
    .space-y-1 > * + * {{ margin-top: 4px; }} .space-y-1\\.5 > * + * {{ margin-top: 6px; }} .space-y-2 > * + * {{ margin-top: 8px; }} .space-y-3 > * + * {{ margin-top: 12px; }}
    .bg-\\[var\\(--background\\)\\] {{ background: var(--background); }}
    .bg-\\[var\\(--card\\)\\] {{ background: var(--card); }}
    .bg-\\[var\\(--sidebar\\)\\] {{ background: var(--sidebar); }}
    .bg-\\[var\\(--primary\\)\\] {{ background: var(--primary); }}
    .bg-\\[var\\(--secondary\\)\\] {{ background: var(--secondary); }}
    .text-\\[var\\(--foreground\\)\\] {{ color: var(--foreground); }}
    .text-\\[var\\(--muted-foreground\\)\\] {{ color: var(--muted-foreground); }}
    .text-\\[var\\(--primary\\)\\] {{ color: var(--primary); }}
    .text-\\[var\\(--primary-foreground\\)\\] {{ color: var(--primary-foreground); }}
    .text-\\[var\\(--secondary-foreground\\)\\] {{ color: var(--secondary-foreground); }}
    .text-\\[var\\(--link\\)\\] {{ color: var(--link); }}
    .text-\\[var\\(--success\\)\\] {{ color: var(--success); }}
    .text-\\[var\\(--warning\\)\\] {{ color: var(--warning); }}
    .text-\\[var\\(--error\\)\\] {{ color: var(--error); }}
    .border-\\[var\\(--border\\)\\] {{ border-color: var(--border); }}
    .border-\\[var\\(--primary\\)\\] {{ border-color: var(--primary); }}
    table {{ border-collapse: collapse; width: 100%; }}
    th, td {{ border-bottom: 1px solid var(--border); padding: 6px 10px; vertical-align: top; }}
    th {{ background: var(--sidebar); font-weight: 600; text-align: left; white-space: nowrap; }}
    tr.row-click:hover {{ background: var(--secondary); }}
    .abap-kw {{ color: var(--primary); font-weight: 600; }}
    .abap-str {{ color: var(--success); }}
    .abap-cmt {{ color: var(--muted-foreground); font-style: italic; }}
    .abap-num {{ color: var(--warning); }}
    .abap-link {{ color: var(--link); text-decoration: underline; text-underline-offset: 2px; cursor: pointer; }}
    .code-line:hover {{ background: var(--secondary); }}
    .status-error {{ background: var(--error-bg); color: var(--error); }}
    .status-success {{ background: var(--success-bg); color: var(--success); }}
    .status-info {{ background: var(--sidebar); color: var(--muted-foreground); }}
    button:disabled {{ opacity: 0.4; cursor: default; }}
    .tcode-exec {{ background: var(--success); color: #ffffff; border: 1px solid var(--success); }}
  </style>
</head>
<body class="bg-[var(--background)] text-[var(--foreground)] m-0 p-0 text-xs">
<div class="min-h-screen flex flex-col bg-[var(--background)]">

  <!-- Authentic SAP GUI Top Command Field (OK-Code) Bar -->
  <header class="bg-[var(--sidebar)] border-b border-[var(--border)] px-3 py-2 flex flex-wrap items-center justify-between gap-2">
    <div class="flex flex-wrap items-center gap-2 min-w-0">
      <form id="tcode-form" class="flex items-center gap-1" autocomplete="off">
        <button type="submit" class="tcode-exec px-2 py-1 rounded font-bold text-xs cursor-pointer" title="Enter (Execute Transaction Code)">&#10003;</button>
        <input id="tcode-input" type="text" placeholder="/nSE11 or /oSE11" aria-label="SAP Transaction Code (OK-Code)"
          class="w-36 px-2 py-1 rounded border border-[var(--border)] bg-[var(--card)] font-mono font-semibold text-xs" />
      </form>
      <div class="flex items-center gap-1">
        <button id="btn-back" disabled
          class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--card)] text-xs font-medium cursor-pointer"
          title="Back (F3)">&#8592; Back (F3)</button>
        <button id="btn-exit-home"
          class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--card)] text-xs font-medium cursor-pointer"
          title="Exit to SAP Easy Access (/n)">/n Home</button>
      </div>
      <span class="text-xs text-[var(--muted-foreground)] font-mono">
        Cmd: <strong>/nSE11</strong> · <strong>/oSE11</strong> · <strong>/nSE24</strong> · <strong>/nSEGW</strong> · <strong>/n</strong> · <strong>/i</strong>
      </span>
    </div>
    <div class="flex items-center gap-2">
      <span class="px-2 py-0.5 rounded-full bg-[var(--secondary)] text-[var(--secondary-foreground)] text-xs font-medium">Display Only</span>
      <button id="btn-theme" title="Toggle Light/Dark Theme"
        class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--card)] text-xs cursor-pointer">Theme</button>
    </div>
  </header>

  <!-- Multi-Session Bar (shown when /o opens additional SAP GUI sessions) -->
  <div id="session-bar" class="bg-[var(--sidebar)] border-b border-[var(--border)] px-3 py-1 flex flex-wrap items-center gap-1.5 text-xs"></div>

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
    <div id="status-msg" class="font-medium">Ready — Inside SE24. Use /nSE11 or /oSE11 in the top-left command field to switch to SE11.</div>
    <div id="status-meta" class="font-mono text-xs flex items-center gap-3"></div>
  </footer>

</div>

<script>
const MODEL = {model_json};
const VALID_TCODES = new Set(['SE24', 'SE11', 'SEGW']);
const MAX_SESSIONS = 6;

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
  status: {{
    type: 'info', // 'info' | 'success' | 'error'
    text: 'Inside SE24. Type /nSE11 (same session) or /oSE11 (new session) in the top-left T-Code box to switch to SE11.',
  }},
}};

function cur() {{
  return app.sessions[app.activeIdx];
}}

function setStatus(type, text) {{
  app.status = {{ type, text }};
}}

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

function esc(s) {{
  return String(s ?? '').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}}

function isKnownSymbol(tok) {{
  const u = tok.toUpperCase();
  return Boolean(MODEL.oo[u] || MODEL.ddic[u]);
}}

function highlightAbapLine(line) {{
  const trimmed = line.trimStart();
  if (trimmed.startsWith('*') || trimmed.startsWith('"')) {{
    return `<span class="abap-cmt">${{esc(line)}}</span>`;
  }}

  let codePart = line, cmtPart = '';
  let inSq = false, inPipe = false;
  for (let i = 0; i < line.length; i++) {{
    const ch = line[i];
    if (ch === "'" && !inPipe) inSq = !inSq;
    else if (ch === '|' && !inSq && (i === 0 || line[i - 1] !== '\\\\')) inPipe = !inPipe;
    else if (ch === '"' && !inSq && !inPipe) {{
      codePart = line.slice(0, i);
      cmtPart = line.slice(i);
      break;
    }}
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
      `<div class="code-line flex px-2 py-0.5">` +
        `<span class="select-none text-right pr-3 text-[var(--muted-foreground)] shrink-0" style="min-width:36px">${{idx + 1}}</span>` +
        `<span class="whitespace-pre">${{highlightAbapLine(ln)}}</span>` +
      `</div>`
    ).join('') +
  `</div>`;
}}

function typeLink(typeName) {{
  if (!typeName) return '';
  const u = typeName.toUpperCase();
  if (MODEL.oo[u] || MODEL.ddic[u]) {{
    return `<button class="abap-link font-mono bg-transparent border-0 p-0 text-left" data-nav-sym="${{u}}">${{esc(u)}}</button>`;
  }}
  return `<span class="font-mono">${{esc(u)}}</span>`;
}}

function pushHistory() {{
  const s = cur();
  s.history.push({{
    tcode: s.tcode,
    objectName: s.objectName,
    tab: s.tab,
    viewMode: s.viewMode,
    sectionName: s.sectionName,
    activeMethod: s.activeMethod,
    ddicName: s.ddicName,
    ddicTab: s.ddicTab,
  }});
  if (s.history.length > 40) s.history.shift();
}}

function goBack() {{
  const s = cur();
  if (!s.history.length) return;
  const prev = s.history.pop();
  Object.assign(s, prev);
  setStatus('info', `Returned to ${{s.tcode}}${{s.tcode === 'SE24' ? ' (' + s.objectName + ')' : ''}}.`);
  render();
}}

/**
 * Authentic SAP GUI Command Field (OK-Code) Handler:
 *  - Inside a transaction (SE24 / SE11 / SEGW): MUST prefix with /n or /o!
 *    Typing 'SE11' without /n or /o is rejected with a SAP error message.
 *  - On SAP Easy Access (SESSION_MANAGER): bare 'SE11', 'SE24', 'SEGW' works directly!
 *  - /n       -> Exit current transaction to SAP Easy Access (SESSION_MANAGER)
 *  - /n<TC>   -> End current transaction and open <TC> in current session
 *  - /o       -> Open a new SAP GUI session on SAP Easy Access
 *  - /o<TC>   -> Open <TC> in a new SAP GUI session (up to 6 sessions)
 *  - /i       -> Close current session (or return to Easy Access if only 1 session)
 */
function executeCommand(rawInput) {{
  const cmd = String(rawInput || '').trim().toUpperCase();
  if (!cmd) return;

  const s = cur();
  const isInsideTx = s.tcode !== 'SESSION_MANAGER';

  // /I -> Close current session
  if (cmd === '/I') {{
    if (app.sessions.length > 1) {{
      app.sessions.splice(app.activeIdx, 1);
      app.activeIdx = Math.max(0, app.activeIdx - 1);
      setStatus('success', `Closed session. Active session: ${{app.activeIdx + 1}} (${{cur().tcode}}).`);
    }} else {{
      s.tcode = 'SESSION_MANAGER';
      s.activeMethod = null;
      s.history = [];
      setStatus('info', 'Last session returned to SAP Easy Access (SESSION_MANAGER).');
    }}
    render();
    return;
  }}

  // /N alone -> Return to SAP Easy Access
  if (cmd === '/N') {{
    s.tcode = 'SESSION_MANAGER';
    s.activeMethod = null;
    s.history = [];
    setStatus('success', 'Exited to SAP Easy Access. You may now enter SE11, SE24, or SEGW directly without /n.');
    render();
    return;
  }}

  // /O alone -> Open new session on SAP Easy Access
  if (cmd === '/O') {{
    if (app.sessions.length >= MAX_SESSIONS) {{
      setStatus('error', `Maximum number of SAP GUI sessions (${{MAX_SESSIONS}}) reached.`);
      render();
      return;
    }}
    app.sessions.push(createSession('SESSION_MANAGER'));
    app.activeIdx = app.sessions.length - 1;
    setStatus('success', `Opened Session ${{app.activeIdx + 1}} (SAP Easy Access).`);
    render();
    return;
  }}

  let prefix = '';
  let target = cmd;
  if (cmd.startsWith('/N')) {{
    prefix = '/N';
    target = cmd.slice(2).trim();
  }} else if (cmd.startsWith('/O')) {{
    prefix = '/O';
    target = cmd.slice(2).trim();
  }} else if (cmd.startsWith('/')) {{
    setStatus('error', `Invalid command "${{cmd}}". Supported prefixes: /n, /o, /i.`);
    render();
    return;
  }}

  if (!VALID_TCODES.has(target)) {{
    setStatus('error', `Transaction ${{target || cmd}} does not exist. Available transactions: SE24, SE11, SEGW.`);
    render();
    return;
  }}

  // Core SAP GUI rule: when already inside a transaction, bare t-code without /n or /o is blocked!
  if (isInsideTx && !prefix) {{
    setStatus(
      'error',
      `Already inside transaction ${{s.tcode}}. Prefix with /n${{target}} (replace current session) or /o${{target}} (open in new session).`
    );
    render();
    return;
  }}

  if (prefix === '/O') {{
    if (app.sessions.length >= MAX_SESSIONS) {{
      setStatus('error', `Maximum number of SAP GUI sessions (${{MAX_SESSIONS}}) reached. Close a session with /i first.`);
      render();
      return;
    }}
    app.sessions.push(createSession(target));
    app.activeIdx = app.sessions.length - 1;
    setStatus('success', `Opened transaction ${{target}} in new Session ${{app.activeIdx + 1}}.`);
    render();
    return;
  }}

  // /n<TC> or bare <TC> from SESSION_MANAGER
  s.tcode = target;
  s.activeMethod = null;
  s.viewMode = 'form';
  s.history = [];
  setStatus('success', `Switched to transaction ${{target}}${{prefix ? ' via ' + prefix + target : ''}}.`);
  render();
}}

function navigateSymbol(sym) {{
  const u = sym.toUpperCase();
  const s = cur();
  if (MODEL.oo[u]) {{
    pushHistory();
    s.tcode = 'SE24';
    s.objectName = u;
    s.tab = MODEL.oo[u].kind === 'INTF' && !MODEL.oo[u].methods.length ? 'Attributes' : 'Methods';
    s.viewMode = 'form';
    s.activeMethod = null;
    setStatus('info', `Forward-navigated to ${{u}} in SE24.`);
    render();
  }} else if (MODEL.ddic[u]) {{
    pushHistory();
    s.tcode = 'SE11';
    s.ddicName = u;
    s.ddicTab = 'Fields';
    setStatus('info', `Forward-navigated to ${{u}} in SE11.`);
    render();
  }}
}}

function openMethod(className, methodName) {{
  const s = cur();
  pushHistory();
  s.tcode = 'SE24';
  s.objectName = className;
  s.tab = 'Methods';
  s.viewMode = 'form';
  s.activeMethod = methodName;
  setStatus('info', `Displaying method ${{className}}=>${{methodName}}. Press F3 to return.`);
  render();
}}

function renderSessionBar() {{
  const bar = document.getElementById('session-bar');
  bar.innerHTML = app.sessions.map((sess, idx) => {{
    const active = idx === app.activeIdx;
    const label = sess.tcode === 'SESSION_MANAGER' ? 'Easy Access'
                : sess.tcode === 'SE24' ? `SE24: ${{sess.objectName}}`
                : sess.tcode === 'SE11' ? `SE11: ${{sess.ddicName}}`
                : `SEGW: ${{MODEL.segw.project}}`;
    return `<div class="flex items-center rounded border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
      <button data-switch-sess="${{idx}}" class="px-2 py-0.5 bg-transparent border-0 cursor-pointer font-mono text-xs">
        [${{idx + 1}}] ${{esc(label)}}
      </button>
      ${{app.sessions.length > 1 ? `<button data-close-sess="${{idx}}" title="Close Session (/i)" class="px-1.5 py-0.5 bg-transparent border-0 cursor-pointer text-xs">&times;</button>` : ''}}
    </div>`;
  }}).join('');
}}

function renderSidebar() {{
  const s = cur();
  const q = s.sidebarFilter.trim().toUpperCase();
  const container = document.getElementById('sidebar-tree');

  const ooList = Object.values(MODEL.oo);
  const groups = [
    {{ title: 'Core Classes & Interfaces', items: ooList.filter(o => o.folder === 'core') }},
    {{ title: 'BAdI Implementations', items: ooList.filter(o => o.folder === 'badi') }},
    {{ title: 'Gateway & STMS Promoter', items: ooList.filter(o => o.folder === 'gateway') }},
    {{ title: 'ABAP Unit Tests', items: ooList.filter(o => o.folder === 'tests') }},
  ];

  let html = '';
  for (const g of groups) {{
    const matched = g.items.filter(o =>
      !q || o.name.includes(q) || o.description.toUpperCase().includes(q) ||
      o.methods.some(m => m.name.includes(q))
    );
    if (!matched.length) continue;
    html += `<div>
      <div class="font-semibold text-[var(--muted-foreground)] uppercase mb-1 text-xs">${{esc(g.title)}}</div>
      <div class="space-y-1">`;
    for (const o of matched) {{
      const active = s.tcode === 'SE24' && s.objectName === o.name;
      const badge = o.kind === 'INTF' ? 'INTF' : (o.classType.startsWith('Exception') ? 'CX' : 'CLAS');
      html += `<button data-open-oo="${{o.name}}"
        class="w-full text-left px-2 py-1 rounded flex items-center justify-between gap-1 cursor-pointer border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
        <span class="font-mono truncate">${{esc(o.name)}}</span>
        <span class="shrink-0 font-mono text-xs">${{badge}}</span>
      </button>`;
    }}
    html += `</div></div>`;
  }}

  const ddicItems = Object.values(MODEL.ddic).filter(d => !q || d.name.includes(q) || d.description.toUpperCase().includes(q));
  const tables = ddicItems.filter(d => d.kind === 'TABL');
  const structs = ddicItems.filter(d => d.kind === 'STRU');
  if (tables.length || (q && ddicItems.length)) {{
    const shown = q ? ddicItems.slice(0, 14) : [...tables, ...structs.slice(0, 6)];
    html += `<div>
      <div class="font-semibold text-[var(--muted-foreground)] uppercase mb-1 text-xs">SE11 DDIC (${{Object.keys(MODEL.ddic).length}})</div>
      <div class="space-y-1">`;
    for (const d of shown) {{
      const active = s.tcode === 'SE11' && s.ddicName === d.name;
      html += `<button data-nav-sym="${{d.name}}"
        class="w-full text-left px-2 py-1 rounded flex items-center justify-between gap-1 cursor-pointer border ${{active ? 'bg-[var(--primary)] text-[var(--primary-foreground)] border-[var(--primary)] font-semibold' : 'bg-[var(--card)] border-[var(--border)]'}}">
        <span class="font-mono truncate">${{esc(d.name)}}</span>
        <span class="shrink-0 font-mono text-xs">${{d.kind}}</span>
      </button>`;
    }}
    html += `</div></div>`;
  }}

  container.innerHTML = html || `<div class="text-[var(--muted-foreground)]">No objects match "${{esc(s.sidebarFilter)}}".</div>`;
}}

function renderQuickJump() {{
  const s = cur();
  const sel = document.getElementById('quick-jump');
  let opts = '<optgroup label="SE24 Classes & Interfaces">';
  for (const name of Object.keys(MODEL.oo).sort()) {{
    opts += `<option value="${{name}}" ${{s.tcode === 'SE24' && s.objectName === name ? 'selected' : ''}}>${{name}}</option>`;
  }}
  opts += '</optgroup><optgroup label="SE11 DDIC Objects">';
  for (const name of Object.keys(MODEL.ddic).sort()) {{
    opts += `<option value="${{name}}" ${{s.tcode === 'SE11' && s.ddicName === name ? 'selected' : ''}}>${{name}} (${{MODEL.ddic[name].kind}})</option>`;
  }}
  opts += '</optgroup>';
  sel.innerHTML = opts;
}}

function renderBreadcrumbs() {{
  const s = cur();
  const bc = document.getElementById('breadcrumbs');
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
  }} else if (s.tcode === 'SEGW') {{
    parts.push(`<span class="font-mono font-semibold text-[var(--foreground)]">${{MODEL.segw.project}}</span>`);
  }} else {{
    parts.push(`<span>SAP Easy Access</span>`);
  }}
  bc.innerHTML = parts.join('<span class="mx-1">&#8250;</span>');
}}

function renderEasyAccess() {{
  return `<div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-4 space-y-3">
    <div class="font-bold text-base">SAP Easy Access — Display Workspace</div>
    <div class="text-xs text-[var(--muted-foreground)]">
      You are at the home screen (<code>SESSION_MANAGER</code>). You can type <strong>SE24</strong>, <strong>SE11</strong>, or <strong>SEGW</strong> directly in the top-left command field (without <code>/n</code>), or click a transaction below. Once inside a transaction, you must use <code>/n&lt;tcode&gt;</code> or <code>/o&lt;tcode&gt;</code>.
    </div>
    <div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <button data-exec-cmd="SE24" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SE24 — Class Builder</div>
        <div class="text-[var(--muted-foreground)]">Browse all 12 ABAP classes &amp; interfaces, tabs, signatures, and 89 method implementations.</div>
      </button>
      <button data-exec-cmd="SE11" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SE11 — ABAP Dictionary</div>
        <div class="text-[var(--muted-foreground)]">Inspect all 77 SE11 objects: tables, ZTS_* structures, ZTT_* table types, ZDE_* data elements &amp; ZD_* domains.</div>
      </button>
      <button data-exec-cmd="SEGW" class="text-left p-3 rounded-md border border-[var(--border)] bg-[var(--background)] cursor-pointer space-y-1">
        <div class="font-mono font-bold text-[var(--primary)]">SEGW — Gateway Service Builder</div>
        <div class="text-[var(--muted-foreground)]">Explore ZADO_CTS_PROMOTE_SRV Entity Types, Function Imports, and jump into DPC_EXT code.</div>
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
    <div class="px-3 py-1.5 bg-[var(--secondary)] text-[var(--secondary-foreground)] font-semibold text-xs border-b border-[var(--border)]">
      Method Signature — ${{esc(method.name)}}
    </div>`;
  if (method.parameters.length) {{
    html += `<table class="text-xs w-full">
      <thead><tr>
        <th>Parameter</th><th>Type</th><th>Pass By</th><th>Typing</th><th>Associated Type</th><th>Optional</th><th>Default</th>
      </tr></thead><tbody>`;
    for (const p of method.parameters) {{
      html += `<tr>
        <td class="font-mono font-semibold">${{esc(p.name)}}</td>
        <td><span class="px-1.5 py-0.5 rounded bg-[var(--sidebar)] font-mono">${{esc(p.kind)}}</span></td>
        <td class="font-mono">${{esc(p.passBy)}}</td>
        <td class="font-mono">${{esc(p.typing)}}</td>
        <td>${{typeLink(p.type)}}</td>
        <td class="text-center">${{p.optional ? '&#10003;' : ''}}</td>
        <td class="font-mono text-[var(--muted-foreground)]">${{esc(p.default)}}</td>
      </tr>`;
    }}
    html += `</tbody></table>`;
  }}
  if (method.exceptions.length) {{
    html += `<div class="px-3 py-1.5 border-t border-[var(--border)] bg-[var(--sidebar)] text-xs flex flex-wrap items-center gap-2">
      <span class="font-semibold">Raising (Class-Based Exceptions):</span>
      ${{method.exceptions.map(e => typeLink(e)).join(', ')}}
    </div>`;
  }}
  html += `</div>`;
  return html;
}}

function renderMethodView(obj, methodName) {{
  const s = cur();
  const idx = obj.methods.findIndex(m => m.name === methodName);
  const method = obj.methods[idx];
  if (!method) {{
    s.activeMethod = null;
    return renderSe24();
  }}
  const prevM = idx > 0 ? obj.methods[idx - 1].name : null;
  const nextM = idx < obj.methods.length - 1 ? obj.methods[idx + 1].name : null;

  return `
    <div class="space-y-3">
      <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <div class="flex flex-wrap items-center gap-2 min-w-0">
            <button data-close-method="1" class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--sidebar)] text-xs font-medium cursor-pointer">&#8592; Methods (F3)</button>
            <span class="font-mono font-bold text-sm">${{esc(obj.name)}} &#8658; ${{esc(method.name)}}</span>
            <span class="px-2 py-0.5 rounded bg-[var(--secondary)] text-[var(--secondary-foreground)] text-xs">${{esc(method.visibility)}} &middot; ${{esc(method.level)}}</span>
            ${{method.forTesting ? '<span class="px-2 py-0.5 rounded border border-[var(--border)] text-xs font-medium">FOR TESTING</span>' : ''}}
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
          <span>ABAP Editor — Display Method Implementation (click highlighted Z* types to forward-navigate)</span>
          <span class="font-mono">${{method.code ? method.code.split('\\n').length + ' lines' : 'Interface declaration (no body)'}}</span>
        </div>
        ${{method.code
          ? renderCodeBlock(method.code)
          : `<div class="p-4 bg-[var(--card)] border border-[var(--border)] rounded-md text-xs text-[var(--muted-foreground)]">
              Interface method declaration — implementations live in implementing classes.
            </div>`}}
      </div>
    </div>`;
}}

function renderSe24() {{
  const s = cur();
  const obj = MODEL.oo[s.objectName];
  if (!obj) return '';

  if (s.activeMethod) return renderMethodView(obj, s.activeMethod);

  const tabs = ['Properties','Interfaces','Friends','Attributes','Methods','Events','Types','Aliases'];

  let html = `
    <div class="space-y-3">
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
  if (s.viewMode === 'section') return html + renderCodeBlock(obj.sections[s.sectionName] || `* No ${{s.sectionName}} SECTION declared in ${{obj.name}}.`) + `</div>`;
  if (s.viewMode === 'locals_def') return html + renderCodeBlock(obj.localsDef) + `</div>`;
  if (s.viewMode === 'locals_imp') return html + renderCodeBlock(obj.localsImp) + `</div>`;

  html += `<div class="bg-[var(--card)] border border-[var(--border)] rounded-lg">
    <div class="flex overflow-x-auto border-b border-[var(--border)] bg-[var(--sidebar)] px-2 pt-1.5 gap-1">`;
  for (const t of tabs) {{
    const count = t === 'Methods' ? obj.methods.length
                : t === 'Attributes' ? obj.attributes.length
                : t === 'Interfaces' ? obj.interfaces.length : null;
    const isAct = s.tab === t;
    html += `<button data-se24-tab="${{t}}"
      class="px-3 py-1.5 text-xs whitespace-nowrap cursor-pointer border-b-2 ${{isAct ? 'bg-[var(--card)] text-[var(--primary)] border-[var(--primary)] font-semibold' : 'bg-transparent text-[var(--muted-foreground)] border-transparent'}}">
      ${{t}}${{count !== null ? ` (${{count}})` : ''}}
    </button>`;
  }}
  html += `</div><div class="p-3">`;

  if (s.tab === 'Properties') {{
    html += `<div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <div class="space-y-2 border border-[var(--border)] rounded-md p-3 bg-[var(--background)]">
        <div class="font-semibold border-b border-[var(--border)] pb-1">General Data</div>
        <div><span class="text-[var(--muted-foreground)]">Object Name:</span> <span class="font-mono font-semibold">${{esc(obj.name)}}</span></div>
        <div><span class="text-[var(--muted-foreground)]">Object Type:</span> ${{esc(obj.classType)}}</div>
        <div><span class="text-[var(--muted-foreground)]">Description:</span> ${{esc(obj.description)}}</div>
        <div><span class="text-[var(--muted-foreground)]">Superclass:</span> ${{obj.superclass ? typeLink(obj.superclass) : '—'}}</div>
        <div><span class="text-[var(--muted-foreground)]">Instantiation:</span> ${{esc(obj.instantiation)}}</div>
        <div class="flex items-center gap-4 pt-1">
          <label class="flex items-center gap-1"><input type="checkbox" disabled ${{obj.final ? 'checked' : ''}} /> Final</label>
          <label class="flex items-center gap-1"><input type="checkbox" disabled checked /> Unicode Checks Active</label>
          <label class="flex items-center gap-1"><input type="checkbox" disabled checked /> Fixed Point Arithmetic</label>
        </div>
      </div>
      <div class="space-y-2 border border-[var(--border)] rounded-md p-3 bg-[var(--background)]">
        <div class="font-semibold border-b border-[var(--border)] pb-1">Repository &amp; ADT / abapGit Files</div>
        <div class="space-y-1 font-mono">
          ${{obj.files.map(f => `<div class="px-2 py-1 rounded bg-[var(--card)] border border-[var(--border)]">${{esc(f)}}</div>`).join('')}}
        </div>
      </div>
    </div>`;
  }} else if (s.tab === 'Interfaces') {{
    if (!obj.interfaces.length) {{
      html += `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No interfaces implemented by ${{esc(obj.name)}}.</div>`;
    }} else {{
      html += `<div class="overflow-x-auto"><table class="text-xs w-full">
        <thead><tr><th>Interface</th><th>Modeled Only</th><th>Abstract</th><th>Final</th><th>Description</th></tr></thead><tbody>`;
      for (const inf of obj.interfaces) {{
        html += `<tr class="row-click">
          <td>${{typeLink(inf.name)}}</td><td></td><td></td><td></td>
          <td class="text-[var(--muted-foreground)]">${{esc(MODEL.oo[inf.name]?.description || inf.description || 'SAP Standard Interface')}}</td>
        </tr>`;
      }}
      html += `</tbody></table></div>`;
    }}
  }} else if (s.tab === 'Attributes') {{
    const q = s.attrFilter.trim().toUpperCase();
    const list = obj.attributes.filter(a => !q || a.name.includes(q) || a.type.includes(q));
    html += `<div class="mb-2 flex items-center justify-between gap-2">
      <input id="attr-filter" type="text" value="${{esc(s.attrFilter)}}" placeholder="Filter attributes..."
        class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs w-64" />
      <span class="text-xs text-[var(--muted-foreground)]">${{list.length}} attribute(s)</span>
    </div>`;
    if (!list.length) {{
      html += `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No attributes defined.</div>`;
    }} else {{
      html += `<div class="overflow-x-auto"><table class="text-xs w-full">
        <thead><tr><th>Attribute</th><th>Level</th><th>Visibility</th><th>Read-Only</th><th>Typing</th><th>Associated Type</th><th>Initial Value</th></tr></thead><tbody>`;
      for (const a of list) {{
        html += `<tr class="row-click">
          <td class="font-mono font-semibold">${{esc(a.name)}}</td>
          <td>${{esc(a.level)}}</td>
          <td>${{esc(a.visibility)}}</td>
          <td class="text-center">${{a.readOnly ? '&#10003;' : ''}}</td>
          <td class="font-mono">${{esc(a.typing)}}</td>
          <td>${{typeLink(a.type)}}</td>
          <td class="font-mono text-[var(--muted-foreground)]">${{esc(a.initialValue)}}</td>
        </tr>`;
      }}
      html += `</tbody></table></div>`;
    }}
  }} else if (s.tab === 'Methods') {{
    const q = s.methodFilter.trim().toUpperCase();
    const list = obj.methods.filter(m => !q || m.name.includes(q) || (m.description || '').toUpperCase().includes(q));
    html += `<div class="mb-2 flex flex-wrap items-center justify-between gap-2">
      <input id="method-filter" type="text" value="${{esc(s.methodFilter)}}" placeholder="Filter methods..."
        class="px-2.5 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs w-64" />
      <span class="text-xs text-[var(--muted-foreground)]">Click any method row to enter its ABAP code &amp; signature</span>
    </div>`;
    if (!list.length) {{
      html += `<div class="text-xs text-[var(--muted-foreground)] py-4 text-center">No methods declared in ${{esc(obj.name)}}.</div>`;
    }} else {{
      html += `<div class="overflow-x-auto"><table class="text-xs w-full">
        <thead><tr><th>Method</th><th>Level</th><th>Visibility</th><th>Signature</th><th>Lines</th><th>Description</th></tr></thead><tbody>`;
      for (const m of list) {{
        const lineCnt = m.code ? m.code.split('\\n').length : 0;
        const badges = [
          m.redefinition ? 'Redef' : '',
          m.forTesting ? 'Test' : '',
          m.parameters.length ? `${{m.parameters.length}} param` : '',
          m.exceptions.length ? `${{m.exceptions.length}} exc` : '',
        ].filter(Boolean).join(' · ');
        html += `<tr class="row-click cursor-pointer" data-open-method="${{esc(m.name)}}">
          <td class="font-mono font-semibold text-[var(--link)]">${{esc(m.name)}}</td>
          <td class="whitespace-nowrap">${{esc(m.level)}}</td>
          <td>${{esc(m.visibility)}}</td>
          <td class="whitespace-nowrap text-[var(--muted-foreground)]">${{esc(badges || '—')}}</td>
          <td class="font-mono text-right">${{lineCnt || '—'}}</td>
          <td class="text-[var(--muted-foreground)]">${{esc(m.description || '—')}}</td>
        </tr>`;
      }}
      html += `</tbody></table></div>`;
    }}
  }} else if (s.tab === 'Types') {{
    html += `<div class="p-4 text-xs bg-[var(--background)] border border-[var(--border)] rounded-md space-y-2">
      <div class="font-semibold">0 Local Types — Strictly SE11 DDIC Compliant</div>
      <div class="text-[var(--muted-foreground)]">All 77 dictionary objects live in SE11 (<code>ZTS_*</code>, <code>ZTT_*</code>, <code>ZDE_*</code>, <code>ZD_*</code>). Enter <code>/nSE11</code> or <code>/oSE11</code> in the top-left command field to inspect them.</div>
    </div>`;
  }} else {{
    html += `<div class="text-xs text-[var(--muted-foreground)] py-6 text-center">No ${{esc(s.tab)}} defined in ${{esc(obj.name)}}.</div>`;
  }}

  html += `</div></div></div>`;
  return html;
}}

function renderSe11() {{
  const s = cur();
  const d = MODEL.ddic[s.ddicName] || Object.values(MODEL.ddic)[0];
  if (!d) return '';

  const kinds = [
    {{ k: 'TABL', label: 'Tables' }},
    {{ k: 'STRU', label: 'Structures (ZTS_*)' }},
    {{ k: 'TTYP', label: 'Table Types (ZTT_*)' }},
    {{ k: 'DTEL', label: 'Data Elements (ZDE_*)' }},
    {{ k: 'DOMA', label: 'Domains (ZD_*)' }},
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
      <div class="flex flex-wrap gap-1.5 pt-1">`;
  for (const g of kinds) {{
    const items = Object.values(MODEL.ddic).filter(x => x.kind === g.k);
    html += `<select data-ddic-pick="${{g.k}}" class="px-2 py-1 rounded border border-[var(--border)] bg-[var(--background)] text-xs font-mono">
      <option value="">${{g.label}} (${{items.length}})</option>
      ${{items.map(x => `<option value="${{x.name}}" ${{x.name === d.name ? 'selected' : ''}}>${{x.name}}</option>`).join('')}}
    </select>`;
  }}
  html += `</div></div>`;

  html += `<div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-3">`;
  if (d.kind === 'TABL' || d.kind === 'STRU') {{
    html += `<div class="flex gap-2 border-b border-[var(--border)] pb-2 text-xs">
      <button data-ddic-tab="Fields" class="px-2.5 py-1 rounded cursor-pointer border border-[var(--border)] ${{s.ddicTab === 'Fields' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">Components (${{d.fields.length}})</button>
      <button data-ddic-tab="DDL" class="px-2.5 py-1 rounded cursor-pointer border border-[var(--border)] ${{s.ddicTab === 'DDL' ? 'bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold' : 'bg-[var(--sidebar)]'}}">ADT DDL Source</button>
    </div>`;
    if (s.ddicTab === 'DDL') {{
      html += renderCodeBlock(d.ddl || '// DDL unavailable');
    }} else {{
      html += `<div class="overflow-x-auto"><table class="text-xs w-full">
        <thead><tr><th>Field / Component</th><th>Key</th><th>Component Type (SE11)</th><th>Data Type</th><th>Length</th></tr></thead><tbody>`;
      for (const f of d.fields) {{
        html += `<tr class="row-click">
          <td class="font-mono font-semibold">${{esc(f.name)}}</td>
          <td class="text-center">${{f.key ? '&#128273;' : ''}}</td>
          <td>${{f.rollname ? typeLink(f.rollname) : '—'}}</td>
          <td class="font-mono">${{esc(f.datatype || (f.comptype === 'E' ? 'DTEL' : f.comptype))}}</td>
          <td class="font-mono">${{f.length || '—'}}</td>
        </tr>`;
      }}
      html += `</tbody></table></div>`;
    }}
  }} else if (d.kind === 'DTEL') {{
    html += `<div class="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
      <div class="space-y-1.5">
        <div><strong>Domain:</strong> ${{typeLink(d.domain)}}</div>
        <div><strong>Description:</strong> ${{esc(d.description)}}</div>
      </div>
      <div class="space-y-1.5">
        <div><strong>Short Label:</strong> ${{esc(d.shortLabel)}}</div>
        <div><strong>Medium Label:</strong> ${{esc(d.mediumLabel)}}</div>
        <div><strong>Long Label:</strong> ${{esc(d.longLabel)}}</div>
      </div>
    </div>`;
  }} else if (d.kind === 'DOMA') {{
    html += `<div class="flex flex-wrap gap-4 text-xs pb-2 border-b border-[var(--border)]">
      <span><strong>Data Type:</strong> <span class="font-mono">${{esc(d.datatype)}}</span></span>
      <span><strong>Length:</strong> <span class="font-mono">${{d.length}}</span></span>
      <span><strong>Lowercase:</strong> ${{d.lowercase ? 'Yes' : 'No'}}</span>
    </div>`;
    if (d.fixedValues.length) {{
      html += `<table class="text-xs w-full"><thead><tr><th>Fixed Value</th><th>Short Description</th></tr></thead><tbody>` +
        d.fixedValues.map(v => `<tr><td class="font-mono font-semibold">${{esc(v.value || '(blank)')}}</td><td>${{esc(v.description)}}</td></tr>`).join('') +
        `</tbody></table>`;
    }} else {{
      html += `<div class="text-xs text-[var(--muted-foreground)]">No fixed value range restrictions.</div>`;
    }}
  }} else if (d.kind === 'TTYP') {{
    html += `<div class="space-y-1.5 text-xs">
      <div><strong>Line Type:</strong> ${{typeLink(d.rowType)}}</div>
      <div><strong>Access Mode:</strong> ${{esc(d.accessMode)}}</div>
      <div><strong>Key Fields:</strong> <span class="font-mono">${{d.keys.length ? d.keys.join(', ') : '(Empty / Default Key)'}}</span></div>
    </div>`;
  }}
  html += `</div></div>`;
  return html;
}}

function renderSegw() {{
  const s = MODEL.segw;
  return `<div class="space-y-3">
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex items-center gap-2">
          <span class="text-xs font-semibold text-[var(--muted-foreground)] uppercase">SEGW Project</span>
          <span class="font-mono font-bold text-base">${{esc(s.project)}}</span>
          <span class="px-2 py-0.5 rounded bg-[var(--secondary)] text-[var(--secondary-foreground)] text-xs">OData V2</span>
        </div>
        <div class="flex items-center gap-2 text-xs">
          <span>MPC_EXT: ${{typeLink(s.mpcExt)}}</span>
          <span>DPC_EXT: ${{typeLink(s.dpcExt)}}</span>
        </div>
      </div>
      <div class="text-xs text-[var(--muted-foreground)] mt-1">${{esc(s.description)}}</div>
    </div>

    <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
      <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
        <div class="flex items-center justify-between">
          <span class="font-semibold text-xs">Entity Type: <span class="font-mono">${{esc(s.entityType.name)}}</span></span>
          <span class="text-xs">ABAP: ${{typeLink(s.entityType.abapStructure)}}</span>
        </div>
        <div class="overflow-x-auto"><table class="text-xs w-full">
          <thead><tr><th>Property</th><th>Key</th><th>EDM Type</th><th>Filter</th><th>ABAP Field</th></tr></thead><tbody>
          ${{s.entityType.properties.map(p => `<tr>
            <td class="font-mono font-semibold">${{esc(p.name)}}</td>
            <td class="text-center">${{p.key ? '&#128273;' : ''}}</td>
            <td class="font-mono">${{esc(p.edm)}}</td>
            <td class="text-center">${{p.filterable ? '&#10003;' : ''}}</td>
            <td class="font-mono text-[var(--muted-foreground)]">${{esc(p.abap)}}</td>
          </tr>`).join('')}}
          </tbody></table></div>
      </div>

      <div class="space-y-3">
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
          <div class="flex items-center justify-between">
            <span class="font-semibold text-xs">Function Import: <span class="font-mono">${{esc(s.functionImport.name)}}</span></span>
            <span class="px-2 py-0.5 rounded bg-[var(--primary)] text-[var(--primary-foreground)] font-mono text-xs">${{s.functionImport.httpMethod}}</span>
          </div>
          <table class="text-xs w-full">
            <thead><tr><th>Parameter</th><th>EDM Type</th><th>Required</th></tr></thead><tbody>
            ${{s.functionImport.parameters.map(p => `<tr>
              <td class="font-mono font-semibold">${{esc(p.name)}}</td>
              <td class="font-mono">${{esc(p.edm)}}</td>
              <td>${{p.required ? 'Required' : 'Optional'}}</td>
            </tr>`).join('')}}
            </tbody></table>
        </div>

        <div class="bg-[var(--card)] border border-[var(--border)] rounded-lg p-3 space-y-2">
          <div class="font-semibold text-xs">Service Implementation (click to open ABAP code in SE24)</div>
          <div class="space-y-1.5 text-xs">
            ${{s.operations.map(o => `<button data-segw-jump="${{o.dpc}}|${{o.method}}"
              class="w-full text-left px-2.5 py-2 rounded border border-[var(--border)] bg-[var(--background)] cursor-pointer flex flex-col">
              <span class="font-semibold">${{esc(o.op)}}</span>
              <span class="font-mono text-[var(--link)]">${{esc(o.dpc)}} &#8658; ${{esc(o.method)}}</span>
            </button>`).join('')}}
          </div>
        </div>
      </div>
    </div>
  </div>`;
}}

function renderStatusBar() {{
  const s = cur();
  const bar = document.getElementById('status-bar');
  const msg = document.getElementById('status-msg');
  const meta = document.getElementById('status-meta');
  const icon = app.status.type === 'error' ? '&#10006; ' : (app.status.type === 'success' ? '&#10004; ' : '&#9432; ');
  bar.className = `border-t border-[var(--border)] px-3 py-1.5 flex flex-wrap items-center justify-between gap-2 text-xs status-${{app.status.type}}`;
  msg.innerHTML = icon + esc(app.status.text);
  meta.innerHTML = `<span>T-Code: <strong>${{s.tcode}}</strong></span><span>Session: <strong>${{app.activeIdx + 1}}/${{app.sessions.length}}</strong></span><span>DEV (100)</span>`;
}}

function render() {{
  const s = cur();
  const tcodeInput = document.getElementById('tcode-input');
  tcodeInput.placeholder = s.tcode === 'SESSION_MANAGER' ? 'SE11, SE24, SEGW' : '/nSE11 or /oSE11';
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
    const obj = MODEL.oo[s.objectName];
    const m = obj?.methods.find(x => x.name === s.activeMethod);
    if (m?.code && navigator.clipboard) {{
      navigator.clipboard.writeText(m.code);
      copyBtn.textContent = 'Copied!';
      setTimeout(() => copyBtn.textContent = 'Copy ABAP', 1400);
    }}
  }};

  const sigBtn = document.getElementById('btn-toggle-sig');
  if (sigBtn) sigBtn.onclick = () => {{ s.showSignature = !s.showSignature; render(); }};

  document.querySelectorAll('[data-ddic-pick]').forEach(sel => {{
    sel.onchange = (e) => {{
      if (e.target.value) navigateSymbol(e.target.value);
    }};
  }});
}}

document.addEventListener('click', (e) => {{
  const execEl = e.target.closest('[data-exec-cmd]');
  if (execEl) {{
    executeCommand(execEl.dataset.execCmd);
    return;
  }}
  const swSess = e.target.closest('[data-switch-sess]');
  if (swSess) {{
    app.activeIdx = Number(swSess.dataset.switchSess);
    setStatus('info', `Switched to Session ${{app.activeIdx + 1}} (${{cur().tcode}}).`);
    render();
    return;
  }}
  const clSess = e.target.closest('[data-close-sess]');
  if (clSess) {{
    const idx = Number(clSess.dataset.closeSess);
    if (app.sessions.length > 1) {{
      app.sessions.splice(idx, 1);
      app.activeIdx = Math.min(app.activeIdx, app.sessions.length - 1);
      setStatus('info', `Closed session. Active session: ${{app.activeIdx + 1}}.`);
      render();
    }}
    return;
  }}
  const ooEl = e.target.closest('[data-open-oo]');
  if (ooEl) {{ navigateSymbol(ooEl.dataset.openOo); return; }}
  const symEl = e.target.closest('[data-nav-sym]');
  if (symEl) {{ navigateSymbol(symEl.dataset.navSym); return; }}
  const methEl = e.target.closest('[data-open-method]');
  if (methEl && !methEl.disabled) {{ openMethod(cur().objectName, methEl.dataset.openMethod); return; }}
  const closeM = e.target.closest('[data-close-method]');
  if (closeM) {{ cur().activeMethod = null; render(); return; }}
  const tabEl = e.target.closest('[data-se24-tab]');
  if (tabEl) {{ cur().tab = tabEl.dataset.se24Tab; cur().viewMode = 'form'; cur().activeMethod = null; render(); return; }}
  const vmEl = e.target.closest('[data-view-mode]');
  if (vmEl) {{ cur().viewMode = vmEl.dataset.viewMode; cur().activeMethod = null; render(); return; }}
  const secEl = e.target.closest('[data-section]');
  if (secEl) {{ cur().viewMode = 'section'; cur().sectionName = secEl.dataset.section; cur().activeMethod = null; render(); return; }}
  const ddicTabEl = e.target.closest('[data-ddic-tab]');
  if (ddicTabEl) {{ cur().ddicTab = ddicTabEl.dataset.ddicTab; render(); return; }}
  const segwJump = e.target.closest('[data-segw-jump]');
  if (segwJump) {{
    const [cls, meth] = segwJump.dataset.segwJump.split('|');
    openMethod(cls, meth);
    return;
  }}
}});

document.getElementById('btn-back').onclick = goBack;
document.getElementById('btn-exit-home').onclick = () => executeCommand('/n');
document.getElementById('sidebar-filter').oninput = (e) => {{
  cur().sidebarFilter = e.target.value;
  renderSidebar();
}};
document.getElementById('quick-jump').onchange = (e) => navigateSymbol(e.target.value);

document.getElementById('tcode-form').onsubmit = (e) => {{
  e.preventDefault();
  const inp = document.getElementById('tcode-input');
  const val = inp.value;
  executeCommand(val);
  if (app.status.type !== 'error') {{
    inp.value = '';
  }}
}};

document.addEventListener('keydown', (e) => {{
  if (e.key === 'F3' || (e.key === 'Escape' && cur().activeMethod)) {{
    e.preventDefault();
    if (cur().activeMethod) {{ cur().activeMethod = null; render(); }}
    else goBack();
  }}
}});

const themeBtn = document.getElementById('btn-theme');
if (themeBtn) themeBtn.onclick = () => document.documentElement.classList.toggle('dark');

render();
</script>
</body>
</html>
"""


def main():
    spec = spec_from_file_location("se24_parser", PARSER_PATH)
    mod = module_from_spec(spec)
    spec.loader.exec_module(mod)
    model = mod.build_model()
    model_json = json.dumps(model, ensure_ascii=False).replace("</", "<\\/")

    viewer_dir = REPO / "viewer"
    viewer_dir.mkdir(exist_ok=True)
    out_offline = viewer_dir / "se24-viewer.html"
    out_offline.write_text(render_html(model_json), encoding="utf-8")
    print(f"Generated {out_offline} ({out_offline.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
