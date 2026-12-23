#!/usr/bin/env python3
"""
Parses all ABAP OO (.clas.abap/.xml, .intf.abap/.xml, .locals_*.abap) and
SE11 DDIC (.doma.xml, .dtel.xml, .tabl.xml, .ttyp.xml, .asdbtab, .asstruc)
sources under src/ into a structured JSON model for the interactive read-only
SE24 Class Builder / SE11 / SEGW Viewer.
"""
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SRC = REPO / "src"


def xml_text(root, tag, default=""):
    el = root.find(f".//{tag}")
    return (el.text or "").strip() if el is not None else default


def split_statements(code: str):
    """Split ABAP source into (comment_above, statement) pairs while respecting quotes/templates."""
    lines = code.splitlines()
    stmts = []
    pending_comments = []
    buf = []

    for raw in lines:
        stripped = raw.strip()
        if not stripped:
            if not buf:
                pending_comments = []
            continue
        if stripped.startswith('"!') or stripped.startswith('"') or stripped.startswith("*"):
            if not buf:
                c = stripped.lstrip('"*! ').strip()
                if c:
                    pending_comments.append(c)
            continue

        # Strip inline comment outside string literals
        in_sq = False
        in_pipe = False
        clean_chars = []
        i = 0
        while i < len(raw):
            ch = raw[i]
            if ch == "'" and not in_pipe:
                in_sq = not in_sq
            elif ch == "|" and not in_sq:
                if i == 0 or raw[i - 1] != "\\":
                    in_pipe = not in_pipe
            elif ch == '"' and not in_sq and not in_pipe:
                break
            clean_chars.append(ch)
            i += 1
        part = "".join(clean_chars).rstrip()
        if not part.strip():
            continue
        buf.append(part)
        if part.rstrip().endswith("."):
            stmt = "\n".join(buf).strip()
            stmts.append((" ".join(pending_comments), stmt))
            buf = []
            pending_comments = []
    return stmts


def parse_method_signature(stmt: str, level: str, visibility: str, doc: str):
    """Parse a METHODS / CLASS-METHODS declaration."""
    # Remove leading keyword and trailing period
    body = re.sub(r"^(CLASS-METHODS|METHODS)\s+", "", stmt, flags=re.I).rstrip(".").strip()
    m_name = re.match(r"^([^\s]+)\s*(.*)$", body, flags=re.S)
    if not m_name:
        return None
    name = m_name.group(1)
    rest = m_name.group(2).strip()

    is_redef = bool(re.search(r"\bREDEFINITION\b", rest, flags=re.I))
    is_test = bool(re.search(r"\bFOR\s+TESTING\b", rest, flags=re.I))

    params = []
    exceptions = []

    if not is_redef:
        # Split into clauses: IMPORTING, EXPORTING, CHANGING, RETURNING, RAISING
        clause_rx = re.compile(r"\b(IMPORTING|EXPORTING|CHANGING|RETURNING|RAISING)\b", flags=re.I)
        matches = list(clause_rx.finditer(rest))
        for idx, m in enumerate(matches):
            kind = m.group(1).upper()
            start = m.end()
            end = matches[idx + 1].start() if idx + 1 < len(matches) else len(rest)
            chunk = rest[start:end].strip()

            if kind == "RAISING":
                for tok in re.split(r"\s+", chunk):
                    tok = tok.strip()
                    if tok and tok.upper() not in ("RESUMABLE",):
                        exceptions.append(tok.upper())
            else:
                # Parse individual parameters line by line
                for pline in chunk.splitlines():
                    pline = pline.strip()
                    if not pline:
                        continue
                    # e.g., VALUE(rs_diff) TYPE zts_ado_transport_diff OPTIONAL
                    pm = re.match(
                        r"^(?:(VALUE|REFERENCE)\(\s*([^)]+)\s*\)|(\S+))\s+(TYPE\s+REF\s+TO|TYPE|LIKE)\s+([^\s]+)(.*)$",
                        pline,
                        flags=re.I,
                    )
                    if pm:
                        pass_by = (pm.group(1) or "REFERENCE").upper()
                        pname = (pm.group(2) or pm.group(3)).upper()
                        typing = re.sub(r"\s+", " ", pm.group(4).upper())
                        atype = pm.group(5).upper()
                        tail = pm.group(6).strip()
                        optional = bool(re.search(r"\bOPTIONAL\b", tail, flags=re.I))
                        dm = re.search(r"\bDEFAULT\s+(.+)$", tail, flags=re.I)
                        default_val = dm.group(1).strip() if dm else ""
                        if default_val:
                            optional = True
                        params.append({
                            "name": pname,
                            "kind": kind,
                            "passBy": pass_by,
                            "typing": typing,
                            "type": atype,
                            "optional": optional,
                            "default": default_val,
                        })

    return {
        "name": name.upper(),
        "level": level,
        "visibility": visibility,
        "redefinition": is_redef,
        "forTesting": is_test,
        "description": doc,
        "parameters": params,
        "exceptions": exceptions,
        "code": "",
    }


def parse_constants_block(stmt: str, visibility: str, doc: str):
    """Parse CONSTANTS: ... (including nested BEGIN OF structs)."""
    attrs = []
    body = re.sub(r"^CONSTANTS\s*:?\s*", "", stmt, flags=re.I).rstrip(".").strip()
    struct_prefix = ""
    for item in body.split(","):
        item = item.strip()
        if not item:
            continue
        m_begin = re.match(r"^BEGIN\s+OF\s+(\S+)$", item, flags=re.I)
        if m_begin:
            struct_prefix = m_begin.group(1).upper() + "-"
            continue
        if re.match(r"^END\s+OF\s+", item, flags=re.I):
            struct_prefix = ""
            continue
        m = re.match(r"^(\S+)\s+(TYPE\s+REF\s+TO|TYPE|LIKE)\s+([^\s]+)\s+VALUE\s+(.+)$", item, flags=re.I | re.S)
        if m:
            attrs.append({
                "name": struct_prefix + m.group(1).upper(),
                "level": "Constant",
                "visibility": visibility,
                "readOnly": True,
                "typing": re.sub(r"\s+", " ", m.group(2).upper()),
                "type": m.group(3).upper(),
                "initialValue": m.group(4).strip(),
                "description": doc,
            })
    return attrs


def parse_data_stmt(stmt: str, level: str, visibility: str, doc: str):
    body = re.sub(r"^(CLASS-DATA|DATA)\s+", "", stmt, flags=re.I).rstrip(".").strip()
    m = re.match(r"^(\S+)\s+(TYPE\s+REF\s+TO|TYPE|LIKE)\s+([^\s]+)(.*)$", body, flags=re.I)
    if not m:
        return None
    tail = m.group(4) or ""
    ro = bool(re.search(r"\bREAD-ONLY\b", tail, flags=re.I))
    vm = re.search(r"\bVALUE\s+(.+)$", tail, flags=re.I)
    val = vm.group(1).strip() if vm else ""
    return {
        "name": m.group(1).upper(),
        "level": level,
        "visibility": visibility,
        "readOnly": ro,
        "typing": re.sub(r"\s+", " ", m.group(2).upper()),
        "type": m.group(3).upper(),
        "initialValue": val,
        "description": doc,
    }


def extract_method_implementations(impl_code: str):
    """Return dict of METHOD_NAME -> full METHOD ... ENDMETHOD. source."""
    impls = {}
    lines = impl_code.splitlines()
    cur_name = None
    cur_lines = []
    for line in lines:
        m = re.match(r"^\s*METHOD\s+([^\s.]+)\s*\.\s*$", line, flags=re.I)
        if m:
            cur_name = m.group(1).upper()
            cur_lines = [line]
        elif cur_name is not None:
            cur_lines.append(line)
            if re.match(r"^\s*ENDMETHOD\s*\.\s*$", line, flags=re.I):
                impls[cur_name] = "\n".join(cur_lines)
                cur_name = None
                cur_lines = []
    return impls


def extract_sections(def_code: str):
    """Extract raw Public / Protected / Private sections for SE24 Go-To Section view."""
    sections = {"PUBLIC": "", "PROTECTED": "", "PRIVATE": ""}
    sec_rx = re.compile(r"^\s*(PUBLIC|PROTECTED|PRIVATE)\s+SECTION\s*\.", flags=re.I | re.M)
    matches = list(sec_rx.finditer(def_code))
    for i, m in enumerate(matches):
        sec = m.group(1).upper()
        start = m.start()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(def_code)
        sections[sec] = def_code[start:end].strip()
    return sections


def parse_oo_object(abap_path: Path):
    is_intf = abap_path.name.endswith(".intf.abap")
    xml_path = abap_path.with_suffix(".xml")
    raw = abap_path.read_text(encoding="utf-8")

    # Metadata from .clas.xml / .intf.xml
    desc = ""
    category = "00"
    if xml_path.exists():
        root = ET.parse(xml_path).getroot()
        desc = xml_text(root, "DESCRIPT")
        category = xml_text(root, "CATEGORY", "00")

    name = abap_path.name.split(".")[0].upper()
    folder = abap_path.parent.relative_to(SRC).as_posix()

    if is_intf:
        def_code = raw
        impl_code = ""
    else:
        m_impl = re.search(r"^\s*CLASS\s+\S+\s+IMPLEMENTATION\s*\.", raw, flags=re.I | re.M)
        if m_impl:
            def_code = raw[:m_impl.start()].strip()
            impl_code = raw[m_impl.start():].strip()
        else:
            def_code = raw
            impl_code = ""

    # Header properties
    superclass = ""
    m_sup = re.search(r"\bINHERITING\s+FROM\s+(\S+)", def_code, flags=re.I)
    if m_sup:
        superclass = m_sup.group(1).upper()
    is_final = bool(re.search(r"\bFINAL\b", def_code.split("PUBLIC SECTION")[0], flags=re.I)) if not is_intf else False
    is_testing = bool(re.search(r"\bFOR\s+TESTING\b", def_code.split("PUBLIC SECTION")[0], flags=re.I)) if not is_intf else False
    create_mode = "Public"
    if re.search(r"\bCREATE\s+PROTECTED\b", def_code, flags=re.I):
        create_mode = "Protected"
    elif re.search(r"\bCREATE\s+PRIVATE\b", def_code, flags=re.I):
        create_mode = "Private"

    class_type = "Interface" if is_intf else (
        "Exception Class" if category == "40" else (
            "Test Class (ABAP Unit)" if is_testing or category == "05" else "Usual ABAP Class"
        )
    )

    interfaces = []
    attributes = []
    methods = []
    visibility = "Public"

    for doc, stmt in split_statements(def_code):
        up = stmt.upper()
        if re.match(r"^PUBLIC\s+SECTION\.", up):
            visibility = "Public"
        elif re.match(r"^PROTECTED\s+SECTION\.", up):
            visibility = "Protected"
        elif re.match(r"^PRIVATE\s+SECTION\.", up):
            visibility = "Private"
        elif re.match(r"^INTERFACES\s+", up):
            iname = re.sub(r"^INTERFACES\s+", "", stmt, flags=re.I).rstrip(".").strip().upper()
            interfaces.append({"name": iname, "abstract": False, "final": False, "description": doc})
        elif re.match(r"^CONSTANTS\b", up):
            attributes.extend(parse_constants_block(stmt, visibility, doc))
        elif re.match(r"^CLASS-DATA\s+", up):
            a = parse_data_stmt(stmt, "Static Attribute", visibility, doc)
            if a:
                attributes.append(a)
        elif re.match(r"^DATA\s+", up):
            a = parse_data_stmt(stmt, "Instance Attribute", visibility, doc)
            if a:
                attributes.append(a)
        elif re.match(r"^CLASS-METHODS\s+", up):
            m = parse_method_signature(stmt, "Static Method", visibility, doc)
            if m:
                methods.append(m)
        elif re.match(r"^METHODS\s+", up):
            m = parse_method_signature(stmt, "Instance Method", visibility, doc)
            if m:
                methods.append(m)

    # Match implementations to methods (including interface methods not explicitly redeclared)
    impl_map = extract_method_implementations(impl_code)
    known = {m["name"]: m for m in methods}
    for mname, mcode in impl_map.items():
        if mname in known:
            known[mname]["code"] = mcode
        else:
            # Interface method implementation (e.g. zif_ado_git_client~ensure_repository)
            methods.append({
                "name": mname,
                "level": "Instance Method",
                "visibility": "Public",
                "redefinition": False,
                "forTesting": False,
                "fromInterface": mname.split("~")[0] if "~" in mname else "",
                "description": f"Implements {mname}",
                "parameters": [],
                "exceptions": [],
                "code": mcode,
            })

    # Local helper includes (.clas.locals_def.abap / .clas.locals_imp.abap)
    base_no_ext = abap_path.name.replace(".clas.abap", "").replace(".intf.abap", "")
    locals_def_p = abap_path.parent / f"{base_no_ext}.clas.locals_def.abap"
    locals_imp_p = abap_path.parent / f"{base_no_ext}.clas.locals_imp.abap"
    locals_def = locals_def_p.read_text(encoding="utf-8") if locals_def_p.exists() else ""
    locals_imp = locals_imp_p.read_text(encoding="utf-8") if locals_imp_p.exists() else ""

    files = [abap_path.relative_to(REPO).as_posix()]
    if xml_path.exists():
        files.append(xml_path.relative_to(REPO).as_posix())
    if locals_def:
        files.append(locals_def_p.relative_to(REPO).as_posix())
    if locals_imp:
        files.append(locals_imp_p.relative_to(REPO).as_posix())

    return {
        "name": name,
        "kind": "INTF" if is_intf else "CLAS",
        "classType": class_type,
        "folder": folder,
        "description": desc,
        "superclass": superclass,
        "final": is_final,
        "forTesting": is_testing,
        "instantiation": create_mode,
        "status": "Active",
        "interfaces": interfaces,
        "attributes": attributes,
        "methods": methods,
        "sections": extract_sections(def_code) if not is_intf else {"PUBLIC": def_code, "PROTECTED": "", "PRIVATE": ""},
        "fullSource": raw,
        "localsDef": locals_def,
        "localsImp": locals_imp,
        "files": files,
    }


def parse_ddic():
    ddic = {}
    ddic_root = SRC / "ddic"

    # Domains
    for f in sorted((ddic_root / "domains").glob("*.doma.xml")):
        r = ET.parse(f).getroot()
        name = xml_text(r, "DOMNAME")
        fvs = []
        for fv in r.findall(".//DD07V"):
            fvs.append({
                "value": xml_text(fv, "DOMVALUE_L"),
                "description": xml_text(fv, "DDTEXT"),
            })
        ddic[name] = {
            "name": name,
            "kind": "DOMA",
            "description": xml_text(r, "DDTEXT"),
            "datatype": xml_text(r, "DATATYPE"),
            "length": int(xml_text(r, "LENG", "0") or 0),
            "lowercase": xml_text(r, "LOWERCASE") == "X",
            "fixedValues": fvs,
            "file": f.relative_to(REPO).as_posix(),
        }

    # Data elements
    for f in sorted((ddic_root / "data_elements").glob("*.dtel.xml")):
        r = ET.parse(f).getroot()
        name = xml_text(r, "ROLLNAME")
        ddic[name] = {
            "name": name,
            "kind": "DTEL",
            "description": xml_text(r, "DDTEXT"),
            "domain": xml_text(r, "DOMNAME"),
            "shortLabel": xml_text(r, "SCRTEXT_S"),
            "mediumLabel": xml_text(r, "SCRTEXT_M"),
            "longLabel": xml_text(r, "SCRTEXT_L"),
            "file": f.relative_to(REPO).as_posix(),
        }

    # Structures & Tables
    for sub, kind_label in (("structures", "STRU"), ("tables", "TABL")):
        for f in sorted((ddic_root / sub).glob("*.tabl.xml")):
            r = ET.parse(f).getroot()
            name = xml_text(r, "TABNAME")
            fields = []
            for fld in r.findall(".//DD03P"):
                fields.append({
                    "name": xml_text(fld, "FIELDNAME"),
                    "key": xml_text(fld, "KEYFLAG") == "X",
                    "rollname": xml_text(fld, "ROLLNAME"),
                    "datatype": xml_text(fld, "DATATYPE"),
                    "comptype": xml_text(fld, "COMPTYPE"),
                    "length": int(xml_text(fld, "LENG", "0") or 0),
                })
            ddl_ext = ".stru.asstruc" if kind_label == "STRU" else ".tabl.asdbtab"
            ddl_path = f.parent / f"{name.lower()}{ddl_ext}"
            ddic[name] = {
                "name": name,
                "kind": kind_label,
                "description": xml_text(r, "DDTEXT"),
                "deliveryClass": xml_text(r, "CONTFLAG"),
                "fields": fields,
                "ddl": ddl_path.read_text(encoding="utf-8") if ddl_path.exists() else "",
                "file": ddl_path.relative_to(REPO).as_posix() if ddl_path.exists() else f.relative_to(REPO).as_posix(),
            }

    # Table types
    for f in sorted((ddic_root / "table_types").glob("*.ttyp.xml")):
        r = ET.parse(f).getroot()
        name = xml_text(r, "TYPENAME")
        keys = [xml_text(k, "KEYFIELD") for k in r.findall(".//DD42V/DD42V")]
        ddic[name] = {
            "name": name,
            "kind": "TTYP",
            "description": xml_text(r, "DDTEXT"),
            "rowType": xml_text(r, "ROWTYPE"),
            "accessMode": "Sorted" if xml_text(r, "ACCESSMODE") == "S" else "Standard",
            "keys": keys,
            "file": f.relative_to(REPO).as_posix(),
        }

    return ddic


def build_model():
    oo_files = sorted(list(SRC.rglob("*.intf.abap")) + list(SRC.rglob("*.clas.abap")))
    oo_objs = {}
    for f in oo_files:
        obj = parse_oo_object(f)
        oo_objs[obj["name"]] = obj

    # Propagate interface method signatures onto implementing class methods
    for obj in oo_objs.values():
        if obj["kind"] != "CLAS":
            continue
        for m in obj["methods"]:
            if "~" in m["name"] and not m["parameters"]:
                iname, mshort = m["name"].split("~", 1)
                if iname in oo_objs:
                    for im in oo_objs[iname]["methods"]:
                        if im["name"] == mshort:
                            m["parameters"] = im["parameters"]
                            m["exceptions"] = im["exceptions"]
                            if im["description"]:
                                m["description"] = im["description"]
                            break

    ddic = parse_ddic()
    segw = {
        "project": "ZADO_CTS_PROMOTE_SRV",
        "description": "SAP Gateway OData V2 Service for Automated DEV -> TEST Transport Promotion",
        "mpcExt": "ZCL_ZADO_CTS_MPC_EXT",
        "dpcExt": "ZCL_ZADO_CTS_DPC_EXT",
        "entityType": {
            "name": "TransportPromotion",
            "abapStructure": "ZTS_ADO_PROMOTION_RES",
            "entitySet": "TransportPromotionSet",
            "properties": [
                {"name": "Trkorr", "abap": "TRKORR", "edm": "Edm.String(20)", "key": True, "filterable": False},
                {"name": "SapProject", "abap": "SAP_PROJECT", "edm": "Edm.String(20)", "key": False, "filterable": True},
                {"name": "PullRequestId", "abap": "PULL_REQUEST_ID", "edm": "Edm.Int32", "key": False, "filterable": True},
                {"name": "RepositoryId", "abap": "REPOSITORY_ID", "edm": "Edm.String(64)", "key": False, "filterable": True},
                {"name": "RepositoryName", "abap": "REPOSITORY_NAME", "edm": "Edm.String(128)", "key": False, "filterable": False},
                {"name": "PrStatus", "abap": "PR_STATUS", "edm": "Edm.String(20)", "key": False, "filterable": False},
                {"name": "TargetSystem", "abap": "TARGET_SYSTEM", "edm": "Edm.String(10)", "key": False, "filterable": False},
                {"name": "TargetClient", "abap": "TARGET_CLIENT", "edm": "Edm.String(3)", "key": False, "filterable": False},
                {"name": "ImportStatus", "abap": "IMPORT_STATUS", "edm": "Edm.String(20)", "key": False, "filterable": True},
                {"name": "ReturnCode", "abap": "RETURN_CODE", "edm": "Edm.Int32", "key": False, "filterable": False},
                {"name": "Message", "abap": "MESSAGE", "edm": "Edm.String(255)", "key": False, "filterable": False},
                {"name": "ImportedAt", "abap": "IMPORTED_AT", "edm": "Edm.DateTime", "key": False, "filterable": False},
            ],
        },
        "functionImport": {
            "name": "PromoteByPullRequest",
            "httpMethod": "POST",
            "returnType": "TransportPromotion (1..1)",
            "dpcMethod": "/IWBEP/IF_MGW_APPL_SRV_RUNTIME~EXECUTE_ACTION",
            "parameters": [
                {"name": "PullRequestId", "edm": "Edm.Int32", "required": True},
                {"name": "RepositoryId", "edm": "Edm.String(64)", "required": True},
                {"name": "Trkorr", "edm": "Edm.String(20)", "required": False},
                {"name": "TargetSystem", "edm": "Edm.String(10)", "required": False},
                {"name": "TargetClient", "edm": "Edm.String(3)", "required": False},
                {"name": "DryRun", "edm": "Edm.Boolean", "required": False},
                {"name": "ForceImport", "edm": "Edm.Boolean", "required": False},
            ],
        },
        "operations": [
            {"op": "Execute Action (POST /PromoteByPullRequest)", "dpc": "ZCL_ZADO_CTS_DPC_EXT", "method": "/IWBEP/IF_MGW_APPL_SRV_RUNTIME~EXECUTE_ACTION"},
            {"op": "Create (POST /TransportPromotionSet)", "dpc": "ZCL_ZADO_CTS_DPC_EXT", "method": "/IWBEP/IF_MGW_APPL_SRV_RUNTIME~CREATE_ENTITY"},
            {"op": "GetEntity (GET /TransportPromotionSet('TRKORR'))", "dpc": "ZCL_ZADO_CTS_DPC_EXT", "method": "/IWBEP/IF_MGW_APPL_SRV_RUNTIME~GET_ENTITY"},
            {"op": "GetEntitySet (GET /TransportPromotionSet)", "dpc": "ZCL_ZADO_CTS_DPC_EXT", "method": "/IWBEP/IF_MGW_APPL_SRV_RUNTIME~GET_ENTITYSET"},
        ],
    }

    return {"oo": oo_objs, "ddic": ddic, "segw": segw}


if __name__ == "__main__":
    model = build_model()
    out_json = Path("/Users/user/.gemini/antigravity/brain/4b91300f-5e52-4d6d-9312-cfa75d80368b/scratch/se24_model.json")
    out_json.write_text(json.dumps(model, indent=2), encoding="utf-8")
    print(f"Parsed {len(model['oo'])} OO objects and {len(model['ddic'])} SE11 DDIC objects:")
    for k, v in model["oo"].items():
        with_code = sum(1 for m in v["methods"] if m["code"])
        print(f"  {v['kind']} {k:28s} | attrs={len(v['attributes']):2d} | methods={len(v['methods']):2d} (impl={with_code:2d})")
