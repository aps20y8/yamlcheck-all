#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CHECKER="$ROOT_DIR/bin/yamlcheck"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

pass() { printf 'ok - %s\n' "$1"; }
fail() { printf 'not ok - %s\n' "$1" >&2; exit 1; }

mkdir -p "$TMP_DIR/good" "$TMP_DIR/bad"

cat > "$TMP_DIR/good/app.yml" <<'YAML'
version: 1
services:
  web:
    image: nginx
    ports:
      - "8080:80"
YAML

if "$CHECKER" --root "$TMP_DIR/good" --quiet; then
  pass "accepts a valid yaml file"
else
  fail "rejected a valid yaml file"
fi

if "$CHECKER" --root "$TMP_DIR/good" --list | grep -q 'app.yml'; then
  pass "lists yaml files"
else
  fail "did not list yaml files"
fi

cat > "$TMP_DIR/bad/tab.yml" <<'YAML'
service:
	name: demo
YAML

if "$CHECKER" --root "$TMP_DIR/bad" --quiet 2>/dev/null; then
  fail "accepted tab indentation"
else
  pass "rejects tab indentation"
fi
rm -f "$TMP_DIR/bad/tab.yml"

cat > "$TMP_DIR/bad/colon.yml" <<'YAML'
name:demo
YAML

if "$CHECKER" --root "$TMP_DIR/bad" --quiet 2>/dev/null; then
  fail "accepted a key without a space"
else
  pass "rejects a key without a space"
fi
rm -f "$TMP_DIR/bad/colon.yml"

cat > "$TMP_DIR/bad/indent.yml" <<'YAML'
root:
   child: value
YAML

if "$CHECKER" --root "$TMP_DIR/bad" --quiet 2>/dev/null; then
  fail "accepted odd indentation"
else
  pass "rejects odd indentation"
fi
rm -f "$TMP_DIR/bad/indent.yml"

printf 'name: demo\r\n' > "$TMP_DIR/bad/crlf.yml"

if "$CHECKER" --root "$TMP_DIR/bad" --quiet 2>/dev/null; then
  fail "accepted crlf line endings"
else
  pass "rejects crlf line endings"
fi
rm -f "$TMP_DIR/bad/crlf.yml"

python3 - "$ROOT_DIR/config/yamlcheck.toml" <<'PY'
import sys
import tomllib

with open(sys.argv[1], "rb") as handle:
    config = tomllib.load(handle)
assert config["indent"] == 2
assert config["allow_tabs"] is False
PY
pass "config parses as toml"

printf 'all tests passed\n'
