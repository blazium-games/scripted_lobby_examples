#!/usr/bin/env python3
"""Fail when the repository contains anything that must not be public.

Checks every text file for:
  * IPv4 literals, the loopback host name and private-network host suffixes
  * key and token prefixes (platform keys, payment keys, source host tokens, cloud keys, private keys)
  * paths that belong to staff or internal routes
  * any URL host that is not on the allow list below

The patterns are assembled from fragments so that this file does not match itself.

Usage: python3 scripts/scan_public.py [root]
Exit code: 0 clean, 1 findings.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

SKIP_DIRS = {".git", ".tmp", "__pycache__", "node_modules", ".venv"}
MAX_BYTES = 2_000_000

# Hosts that may appear in a URL. Wildcards: a leading "*." allows any subdomain.
ALLOWED_URL_HOSTS = {
    "docs.blazium.games",
    "blazium.games",
    "www.blazium.games",
    "github.com",
    "raw.githubusercontent.com",
    "docs.github.com",
    "json-schema.org",
    "example.com",
    "*.example.com",
    "api.example.invalid",
    "*.example.invalid",
}

def _rx(*parts: str) -> re.Pattern[str]:
    return re.compile("".join(parts))


PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("IPv4 address", _rx(r"(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.]*\d)")),
    ("loopback host name", _rx(r"\blocal", r"host\b")),
    ("private host suffix", _rx(r"\b[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.(?:inter", r"nal|svc|lan|corp|intra|local)\b")),
    ("platform key prefix", _rx(r"\bbg", r"ames_")),
    ("payment key prefix", _rx(r"\b(?:sk|rk|pk)_(?:li", r"ve|te", r"st)_")),
    ("webhook secret prefix", _rx(r"\bwh", r"sec_")),
    ("source host token", _rx(r"\b(?:gh[pousr]_|github_", r"pat_)[A-Za-z0-9_]{6,}")),
    ("cloud key", _rx(r"\bAK", r"IA[0-9A-Z]{16}\b")),
    ("chat token", _rx(r"\bxox[abprs]-[A-Za-z0-9-]{6,}")),
    ("private key block", _rx(r"-----BEGIN [A-Z ]*PRIV", r"ATE KEY-----")),
    ("JWT", _rx(r"\bey", r"J[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.")),
    ("internal route", _rx(r"(?<![A-Za-z0-9_])/inter", r"nal(?:/|\b)")),
    ("staff mail route", _rx(r"/ad", r"min/mail")),
    ("staff key text", _rx(r"\bAD", r"MIN[ _-]?KEY\b")),
]

URL_RE = re.compile(r"https?://([A-Za-z0-9.-]+)", re.IGNORECASE)
OWN_DOMAIN_RE = re.compile(r"\b((?:[A-Za-z0-9-]+\.)+)blazium\.(?:games|online|net|dev|com|io)\b", re.IGNORECASE)


def host_allowed(host: str) -> bool:
    host = host.lower().rstrip(".")
    for rule in ALLOWED_URL_HOSTS:
        if rule.startswith("*."):
            if host.endswith(rule[1:]):
                return True
        elif host == rule:
            return True
    return False


def iter_files(root: Path):
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.relative_to(root).parts):
            continue
        if path.stat().st_size > MAX_BYTES:
            continue
        yield path


def scan(root: Path) -> list[str]:
    findings: list[str] = []
    for path in iter_files(root):
        try:
            text = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue  # binary or unreadable: not something we publish as text
        rel = path.relative_to(root).as_posix()
        for lineno, line in enumerate(text.splitlines(), start=1):
            for label, rx in PATTERNS:
                if rx.search(line):
                    findings.append(f"{rel}:{lineno}: {label}")
            for m in URL_RE.finditer(line):
                if not host_allowed(m.group(1)):
                    findings.append(f"{rel}:{lineno}: URL host not on the allow list: {m.group(1)}")
            for m in OWN_DOMAIN_RE.finditer(line):
                full = m.group(0).lower()
                if not host_allowed(full):
                    findings.append(f"{rel}:{lineno}: host of the platform that is not public documentation: {full}")
    return sorted(set(findings))


def main(argv: list[str]) -> int:
    root = Path(argv[1]).resolve() if len(argv) > 1 else Path(__file__).resolve().parent.parent
    findings = scan(root)
    if findings:
        print("scan_public: FAILED")
        for f in findings:
            print("  " + f)
        return 1
    print("scan_public: ok (no internal names, keys or unlisted hosts)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
