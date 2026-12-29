#!/bin/sh
# Check audit.sh against small fixtures. Usage: sh tests/run.sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
AUDIT="$ROOT/scripts/audit.sh"
FIXTURES="$ROOT/tests/fixtures"
fail=0

run_audit() {
  sh "$AUDIT" "$1" --skip-tests --skip-startup
}

expect_row() {
  name=$1
  repo=$2
  pattern=$3
  output=$(run_audit "$repo" || true)
  if printf '%s\n' "$output" | grep -F -q "$pattern"; then
    echo "ok   $name"
  else
    echo "FAIL $name"
    echo "  expected: $pattern"
    printf '%s\n' "$output" | sed 's/^/  /'
    fail=1
  fi
}

expect_row "good fixture passes help-doc" \
  "$FIXTURES/good" \
  "| help-doc | required | pass |"

expect_row "good fixture guard comes first" \
  "$FIXTURES/good" \
  "| load-guard | required | pass |"

expect_row "filename mismatch fails help-doc" \
  "$FIXTURES/help-filename" \
  "first-line tag does not match filename"

expect_row "missing command tag fails help-doc" \
  "$FIXTURES/help-command" \
  "missing command tags: Missing"

expect_row "command before guard fails load-guard" \
  "$FIXTURES/guard-late" \
  "executable work appears before the g:loaded_ guard"

expect_row "autoload import before guard is allowed" \
  "$FIXTURES/guard-autoload-import" \
  "| load-guard | required | pass |"

expect_row "README and help version disagreement fails" \
  "$FIXTURES/version-mismatch" \
  "README says Vim 9.0; help says Vim 9.0.0185"

expect_row "matching versions pass" \
  "$FIXTURES/good" \
  "README and help state Vim 9.1"

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "all fixture checks passed"
