#!/usr/bin/env python3
"""Validate the whole repository.

Checks, in order:
  1. every .luau file (except declaration files) passes `luau-analyze` and `luau-compile --null`
  2. every JSON file parses, and every blazium.json in base/ and examples/ matches schema/blazium.schema.json
  3. every pack folder (base/*, examples/*) has main.luau, blazium.json and README.md
  4. top-level global functions of every pack: known engine hooks only, no removed or global-only hooks,
     nothing that looks like a hook but is not one, and every start_timer("name", ...) names a function defined in the file
  5. forbidden calls (os, debug, loadstring, getfenv, setfenv, newproxy, require) and stubs that do nothing
  6. the manifest declares what the code uses (sapi, http plus allow list, boards, config, secrets, data scopes)
  7. types/blazium_lobby.d.luau is structurally sound (luau-analyze 0.743 cannot read `declare`, see README)
  8. relative links in Markdown files resolve
  9. scripts/scan_public.py finds nothing

Tools: luau-analyze and luau-compile come from $LUAU_ANALYZE / $LUAU_COMPILE, then PATH, then .tmp/luau/.
Needs: python 3.10+, jsonschema.

Usage: python3 scripts/validate.py [--no-luau]
Exit code: 0 all passed, 1 anything failed.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))

SKIP_DIRS = {".git", ".tmp", "__pycache__", ".venv", "node_modules"}

# Global functions the lobby script engine calls (verified against games_slobby, see types/blazium_lobby.d.luau).
KNOWN_HOOKS = {
    "_on_lobby_created",
    "_can_peer_join",
    "_on_peer_joined",
    "_on_peer_leave",
    "_on_host_changed",
    "_can_peer_chat",
    "_can_peer_action",
    "on_action",
    "_on_lobby_tick",
    "_on_backend_result",
}

# Names that are NOT lobby hooks and must never be defined as if they were.
NOT_HOOKS = {
    "begin_turn": "not an engine hook; turns change through Lobby methods",
    "end_turn": "a Lobby method, not a global hook",
    "on_turn_timeout": "not an engine hook; use lobby:start_timer",
    "_can_peer_ready": "not an engine hook",
    "on_connecting": "global-script hook, not for lobby packs",
    "on_authorized": "global-script hook, not for lobby packs",
    "on_connected": "global-script hook, not for lobby packs",
}

# A global function whose name looks like a hook but is not in KNOWN_HOOKS is almost certainly a typo.
HOOKISH = re.compile(r"^(_?on_|_?can_peer|_can_|_lobby_|begin_|end_turn)")

FORBIDDEN_CALLS = [
    (re.compile(r"\bos\s*\."), "os is not available in lobby scripts"),
    (re.compile(r"\bdebug\s*\."), "debug is not available in lobby scripts"),
    (re.compile(r"\b(?:loadstring|getfenv|setfenv|newproxy)\b"), "removed from the lobby script engine"),
    (re.compile(r"\brequire\s*\("), "packs have no require; put the code in main.luau"),
    (re.compile(r"\blobby\s*\.\s*(?:rpc|public_data|peers|host|set)\b"), "lobby.lua stubs do nothing in a pack"),
    (re.compile(r"\bread_file_as_string\s*\("), "returns nil inside a lobby callback"),
]

errors: list[str] = []
warnings: list[str] = []
per_pack: dict[str, list[str]] = {}


def err(msg: str, pack: str | None = None) -> None:
    errors.append(msg)
    if pack is not None:
        per_pack.setdefault(pack, []).append(msg)


def rel(p: Path) -> str:
    return p.relative_to(ROOT).as_posix()


def all_files(pattern: str):
    for p in sorted(ROOT.rglob(pattern)):
        if p.is_file() and not any(part in SKIP_DIRS for part in p.relative_to(ROOT).parts):
            yield p


def pack_dirs() -> list[Path]:
    out: list[Path] = []
    for group in ("base", "examples"):
        d = ROOT / group
        if d.is_dir():
            out.extend(sorted(p for p in d.iterdir() if p.is_dir()))
    return out


def strip_comments(src: str) -> str:
    # Good enough for these files: drops "-- ..." to the end of the line. Does not handle "--" inside strings.
    return re.sub(r"--[^\n]*", "", src)


def find_tool(name: str, env_var: str) -> str | None:
    if os.environ.get(env_var):
        return os.environ[env_var]
    found = shutil.which(name)
    if found:
        return found
    for ext in ("", ".exe"):
        candidate = ROOT / ".tmp" / "luau" / (name + ext)
        if candidate.is_file():
            return str(candidate)
    return None


# ---------------------------------------------------------------- 1. luau
def check_luau(skip: bool) -> str:
    files = [p for p in all_files("*.luau") if not p.name.endswith(".d.luau")]
    if skip:
        warnings.append("luau checks skipped (--no-luau)")
        return "skipped"
    analyze = find_tool("luau-analyze", "LUAU_ANALYZE")
    compile_ = find_tool("luau-compile", "LUAU_COMPILE")
    if not analyze or not compile_:
        err("luau-analyze or luau-compile not found (set LUAU_ANALYZE / LUAU_COMPILE, or put them on PATH)")
        return "missing"
    version = subprocess.run([analyze, "--help"], capture_output=True, text=True).stdout.splitlines()[:1]
    print(f"luau tools: {analyze} {version}")
    for f in files:
        pack = rel(f.parent) if f.name == "main.luau" else None
        r = subprocess.run([analyze, str(f)], cwd=ROOT, capture_output=True, text=True)
        if r.returncode != 0 or r.stdout.strip() or r.stderr.strip():
            err(f"luau-analyze {rel(f)}:\n{(r.stdout + r.stderr).strip()}", pack)
        r = subprocess.run([compile_, "--null", str(f)], cwd=ROOT, capture_output=True, text=True)
        if r.returncode != 0:
            err(f"luau-compile {rel(f)}:\n{(r.stdout + r.stderr).strip()}", pack)
    return f"{len(files)} files"


# ---------------------------------------------------------------- 2. json
def check_json() -> str:
    try:
        import jsonschema
    except ImportError:
        err("python package jsonschema is not installed (pip install -r requirements.txt)")
        return "no jsonschema"
    schema = json.loads((ROOT / "schema" / "blazium.schema.json").read_text(encoding="utf-8"))
    jsonschema.Draft202012Validator.check_schema(schema)
    validator = jsonschema.Draft202012Validator(schema)
    count = 0
    for p in all_files("*.json"):
        count += 1
        try:
            doc = json.loads(p.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, UnicodeDecodeError) as e:
            err(f"{rel(p)}: not valid JSON: {e}", rel(p.parent))
            continue
        if p.name == "blazium.json":
            for e in sorted(validator.iter_errors(doc), key=lambda x: list(x.path)):
                where = "/".join(str(x) for x in e.path) or "(root)"
                err(f"{rel(p)}: schema: {where}: {e.message}", rel(p.parent))
    return f"{count} JSON files"


# ---------------------------------------------------------------- 3-6. packs
def check_pack(d: Path) -> None:
    pack = rel(d)
    per_pack.setdefault(pack, [])
    for name in ("main.luau", "blazium.json", "README.md"):
        if not (d / name).is_file():
            err(f"{pack}: missing {name}", pack)
    main, manifest_file = d / "main.luau", d / "blazium.json"
    if not main.is_file():
        return
    src = main.read_text(encoding="utf-8")
    code = strip_comments(src)

    # 4. global functions
    defined: set[str] = set()
    for m in re.finditer(r"^function\s+([A-Za-z_]\w*)\s*\(", code, re.MULTILINE):
        defined.add(m.group(1))
    for m in re.finditer(r"^([A-Za-z_]\w*)\s*=\s*function\b", code, re.MULTILINE):
        defined.add(m.group(1))
    for name in sorted(defined):
        if name in NOT_HOOKS:
            err(f"{pack}: global function {name}: {NOT_HOOKS[name]}", pack)
        elif name not in KNOWN_HOOKS and HOOKISH.match(name):
            err(f"{pack}: global function {name} looks like an engine hook but is not one (known: {', '.join(sorted(KNOWN_HOOKS))})", pack)
    for m in re.finditer(r"start_timer\s*\(\s*([\"'])([^\"']+)\1", code):
        if m.group(2) not in defined:
            err(f"{pack}: start_timer names {m.group(2)!r}, which is not a global function in main.luau", pack)
    for m in re.finditer(r"start_timer\s*\(\s*(?![\"'])", code):
        err(f"{pack}: start_timer takes a function NAME string, not a function value", pack)

    # 5. forbidden calls
    for rx, why in FORBIDDEN_CALLS:
        if rx.search(code):
            err(f"{pack}: {why} ({rx.pattern})", pack)

    # 6. manifest vs usage
    if not manifest_file.is_file():
        return
    try:
        manifest = json.loads(manifest_file.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return  # reported by check_json
    uses = set(manifest.get("uses", []))
    boards = set(manifest.get("boards", []))
    data_read = set(manifest.get("data", {}).get("read", []))
    data_write = set(manifest.get("data", {}).get("write", []))
    http_allow = manifest.get("http", {}).get("allow", [])

    def need(cond: bool, msg: str) -> None:
        if cond:
            err(f"{pack}: {msg}", pack)

    sapi_used = bool(re.search(r"\bsapi\s*\.\s*(?:call|read)\b", code))
    http_used = bool(re.search(r"\bsystem\s*\.\s*http_request\b", code))
    need(sapi_used and "sapi" not in uses, 'uses sapi.* but blazium.json "uses" lacks "sapi"')
    need(http_used and "http" not in uses, 'uses system.http_request but "uses" lacks "http"')
    need(http_used and not http_allow, "uses system.http_request without http.allow hosts")
    need("http" in uses and not http_allow, '"uses" has "http" but http.allow is empty')
    need(bool(re.search(r"\bconfig\s*\.\s*get\b", code)) and "config" not in uses, 'uses config.get but "uses" lacks "config"')
    need(bool(re.search(r"\bsecrets\s*\.\s*get\b", code)) and "secrets" not in uses, 'uses secrets.get but "uses" lacks "secrets"')
    board_calls = re.findall(r"\bboard\s*\(\s*([\"'])([^\"']+)\1", code)
    uses_board = bool(re.search(r"(?<![\w.])board\s*\(", code))
    need(uses_board and not boards, 'uses board(...) but blazium.json has no "boards"')
    for _, name in board_calls:
        need(name not in boards, f'board("{name}") is not listed in "boards"')

    reads = {"get", "get_versioned", "get_many", "list"}
    writes = {"set", "delete", "incr", "cas"}
    for m in re.finditer(r"\bdata\s*\.\s*(global|game|channel|user|lobby)\b(?:\s*\([^)]*\))?\s*:\s*(\w+)", code):
        scope, method = m.group(1), m.group(2)
        if method in writes:
            need(scope not in data_write, f'data.{scope}:{method} needs "{scope}" in data.write')
        elif method in reads:
            need(scope not in data_read and scope not in data_write, f'data.{scope}:{method} needs "{scope}" in data.read')

    # Declared but unused: only a warning, a pack may build the call dynamically.
    if "sapi" in uses and not sapi_used:
        warnings.append(f'{pack}: declares "sapi" but no sapi.call/read found')
    if "http" in uses and not http_used:
        warnings.append(f'{pack}: declares "http" but no system.http_request found')


# ---------------------------------------------------------------- 7. types
def check_types() -> str:
    p = ROOT / "types" / "blazium_lobby.d.luau"
    text = p.read_text(encoding="utf-8")
    if not re.search(r"\b[0-9a-f]{40}\b", text.splitlines()[0] + "\n" + "\n".join(text.splitlines()[:8])):
        err("types/blazium_lobby.d.luau: header must cite the games_slobby commit SHA it was written from")
    opened = len(re.findall(r"^declare class\b", text, re.MULTILINE))
    closed = len(re.findall(r"^end\s*$", text, re.MULTILINE))
    if opened != closed:
        err(f"types/blazium_lobby.d.luau: {opened} 'declare class' blocks but {closed} 'end' lines")
    if text.count("(") != text.count(")") or text.count("{") != text.count("}"):
        err("types/blazium_lobby.d.luau: unbalanced brackets")
    # Every global the .luaurc exposes must be declared.
    luaurc = json.loads((ROOT / ".luaurc").read_text(encoding="utf-8"))
    for g in luaurc.get("globals", []):
        if not re.search(rf"^declare\s+(?:function\s+)?{re.escape(g)}\b", text, re.MULTILINE):
            err(f".luaurc global {g!r} is not declared in types/blazium_lobby.d.luau")
    return f"{opened} classes"


# ---------------------------------------------------------------- 8. links
LINK_RE = re.compile(r"(?<!\!)\[[^\]]*\]\(([^)\s]+)\)")


def check_links() -> str:
    count = 0
    for p in all_files("*.md"):
        text = p.read_text(encoding="utf-8")
        for m in LINK_RE.finditer(text):
            target = m.group(1)
            if re.match(r"^[a-z][a-z0-9+.-]*:", target) or target.startswith("#"):
                continue
            path_part = target.split("#", 1)[0]
            if not path_part:
                continue
            count += 1
            if not (p.parent / path_part).resolve().exists():
                err(f"{rel(p)}: broken relative link {target}")
    return f"{count} relative links"


def main(argv: list[str]) -> int:
    skip = "--no-luau" in argv
    results: list[tuple[str, str]] = []
    results.append(("luau", check_luau(skip)))
    results.append(("json", check_json()))
    for d in pack_dirs():
        check_pack(d)
    results.append(("packs", f"{len(pack_dirs())} packs"))
    results.append(("types", check_types()))
    results.append(("links", check_links()))

    import scan_public

    findings = scan_public.scan(ROOT)
    for f in findings:
        err(f"scan_public: {f}")
    results.append(("scan_public", "clean" if not findings else f"{len(findings)} findings"))

    print()
    for name, detail in results:
        print(f"  {name:12} {detail}")
    print()
    print("Per pack:")
    for pack in sorted(per_pack):
        status = "PASS" if not per_pack[pack] else "FAIL"
        print(f"  {status}  {pack}")
    for w in warnings:
        print(f"warning: {w}")
    if errors:
        print()
        print(f"validate: FAILED ({len(errors)} problems)")
        for e in errors:
            print(f"- {e}")
        return 1
    print()
    print("validate: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
