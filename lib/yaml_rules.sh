#!/usr/bin/env bash
# shellcheck shell=bash
# Rule helpers for bin/yamlcheck.

YAMLCHECK_INDENT=2
YAMLCHECK_ALLOW_TABS=0
YAMLCHECK_REQUIRE_DOC=0
YAMLCHECK_MAX_LINE=120
YAMLCHECK_EXCLUDE_DIRS=".git vendor node_modules dist"

trim_value() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

load_config() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local line key value
  while IFS= read -r line; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    [[ "$line" =~ ^([a-z_]+)[[:space:]]*=[[:space:]]*(.*)$ ]] || continue
    key="${BASH_REMATCH[1]}"
    value="$(trim_value "${BASH_REMATCH[2]}")"
    value="${value%%#*}"
    value="$(trim_value "$value")"
    case "$key" in
      indent) [[ "$value" =~ ^[0-9]+$ ]] && YAMLCHECK_INDENT="$value" ;;
      allow_tabs) [[ "$value" == "true" ]] && YAMLCHECK_ALLOW_TABS=1 || YAMLCHECK_ALLOW_TABS=0 ;;
      require_document_start) [[ "$value" == "true" ]] && YAMLCHECK_REQUIRE_DOC=1 || YAMLCHECK_REQUIRE_DOC=0 ;;
      max_line_length) [[ "$value" =~ ^[0-9]+$ ]] && YAMLCHECK_MAX_LINE="$value" ;;
      exclude_dirs) YAMLCHECK_EXCLUDE_DIRS="$value" ;;
    esac
  done < "$file"
}

is_excluded() {
  local path="$1" dir
  # shellcheck disable=SC2086
  for dir in $YAMLCHECK_EXCLUDE_DIRS; do
    case "/$path/" in
      */"$dir"/*) return 0 ;;
    esac
  done
  return 1
}

report_error() {
  local file="$1" line="$2" message="$3"
  printf '%s:%s: %s\n' "$file" "$line" "$message" >&2
}

check_yaml_file() {
  local file="$1"
  local errors=0
  local line_number=0
  local saw_content=0
  local saw_start=0
  local line prefix body indent

  while IFS= read -r line || [[ -n "$line" ]]; do
    line_number=$((line_number + 1))

    if [[ "$line" == *$'\r'* ]]; then
      report_error "$file" "$line_number" "carriage return found; use LF line endings"
      errors=$((errors + 1))
    fi

    if [[ "$line" == *$'\t'* && "$YAMLCHECK_ALLOW_TABS" -eq 0 ]]; then
      report_error "$file" "$line_number" "tab character found; YAML indentation must use spaces"
      errors=$((errors + 1))
    fi

    if [[ "$YAMLCHECK_MAX_LINE" -gt 0 && "${#line}" -gt "$YAMLCHECK_MAX_LINE" ]]; then
      report_error "$file" "$line_number" "line exceeds ${YAMLCHECK_MAX_LINE} characters"
      errors=$((errors + 1))
    fi

    if [[ "$line" == "---" || "$line" == ---[[:space:]]* ]]; then
      saw_start=$((saw_start + 1))
      continue
    fi
    if [[ "$line" == "..." ]]; then
      continue
    fi
    if [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*# ]]; then
      continue
    fi

    saw_content=1
    prefix="${line%%[![:space:]]*}"
    indent="${#prefix}"
    if [[ "$YAMLCHECK_INDENT" -gt 0 && $((indent % YAMLCHECK_INDENT)) -ne 0 ]]; then
      report_error "$file" "$line_number" "indentation of $indent spaces is not a multiple of $YAMLCHECK_INDENT"
      errors=$((errors + 1))
    fi

    body="${line:$indent}"
    if [[ "$body" =~ ^-[A-Za-z_] ]]; then
      report_error "$file" "$line_number" "list marker needs a space after '-'"
      errors=$((errors + 1))
    fi
    if [[ "$body" != -* && "$body" =~ ^[^:#]+:[^[:space:]] ]]; then
      report_error "$file" "$line_number" "mapping key needs a space after ':'"
      errors=$((errors + 1))
    fi
  done < "$file"

  if [[ "$YAMLCHECK_REQUIRE_DOC" -eq 1 && "$saw_content" -eq 1 && "$saw_start" -eq 0 ]]; then
    report_error "$file" 1 "document start marker '---' is required"
    errors=$((errors + 1))
  fi

  printf '%s' "$errors"
}
