#!/usr/bin/env bash
# open-s1g-mesh - pre-publish checks: line endings, bash syntax, python syntax, secret patterns.
#   bash tools/check.sh          (from the repository root)
# Run it on a real Linux machine too before a release; see CONTRIBUTING.md.
# SPDX-License-Identifier: GPL-2.0-or-later
cd "$(dirname "$0")/.." || exit 1
fail=0

echo "== CRLF line endings"
crlf=$(git ls-files 2>/dev/null || find . -type f -not -path './.git/*')
crlf=$(printf '%s\n' "$crlf" | while read -r f; do [ -f "$f" ] && od -An -c "$f" | grep -q '\\r' && echo "$f"; done)
if [ -n "$crlf" ]; then echo "$crlf" | sed 's/^/  CRLF: /'; fail=1; else echo "  none"; fi

echo "== bash -n"
for f in install.sh lib/*.sh scripts/*.sh tools/*.sh; do
    if bash -n "$f"; then echo "  ok  $f"; else echo "  FAIL $f"; fail=1; fi
done

echo "== python syntax"
PY=python3; "$PY" -c 'pass' 2>/dev/null || PY=python
for f in scripts/*.py; do
    [ -e "$f" ] || continue
    if "$PY" -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$f" 2>/dev/null; then
        echo "  ok  $f"
    else
        echo "  FAIL $f"; fail=1
    fi
done

if command -v shellcheck >/dev/null 2>&1; then
    echo "== shellcheck (warnings and errors)"
    shellcheck -S warning install.sh lib/*.sh scripts/*.sh tools/*.sh || fail=1
fi

echo "== secret patterns"
pat='(BEGIN [A-Z ]*PRIVATE KEY|tskey-|ghp_[A-Za-z0-9]{20}|gh[ousr]_[A-Za-z0-9]{20}|AKIA[0-9A-Z]{16}|xox[baprs]-|sk-[A-Za-z0-9]{20}|(password|passphrase|psk|secret|token)[A-Za-z_]*=["'"'"']?[^"'"'"' $]{4,})'
hits=$(grep -rInE "$pat" --exclude-dir=.git --exclude=check.sh . | grep -vE '_PASSWORD=""|wpa_passphrase=\$|sae_password="\$|PASSWORD:-|_PASSWORD=\$' || true)
if [ -n "$hits" ]; then echo "$hits" | sed 's/^/  /'; fail=1; else echo "  none"; fi

if command -v gitleaks >/dev/null 2>&1; then
    echo "== gitleaks"
    gitleaks detect --no-git --source . --redact || fail=1
fi

[ "$fail" = 0 ] && echo "[+] all checks passed" || echo "[!] checks FAILED"
exit "$fail"
