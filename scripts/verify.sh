#!/usr/bin/env bash
# Offline verification for a Terraform tree. Never touches a real AWS account:
# runs fmt, init -backend=false + validate per root module, and optional linters/scanners if installed.
# Usage: verify.sh <dir>
set -uo pipefail

dir="${1:-.}"
if [ ! -d "$dir" ]; then echo "usage: $0 <terraform-dir>" >&2; exit 2; fi
if ! command -v terraform >/dev/null 2>&1; then echo "terraform is not installed" >&2; exit 2; fi

failures=0
skipped=()
pass() { printf '  PASS  %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; failures=$((failures + 1)); }

echo "== terraform fmt"
fmt_out=$(mktemp)
if terraform fmt -check -recursive -diff "$dir" >"$fmt_out" 2>&1; then
  pass "fmt"
else
  fail "fmt (run: terraform fmt -recursive $dir)"; sed 's/^/        /' "$fmt_out" | head -40
fi
rm -f "$fmt_out"

echo "== terraform validate (root modules)"
# A root module is a directory with .tf files that declares a backend or provider configuration,
# or any directory with .tf files that is not under a 'modules' folder.
roots=$(find "$dir" -name '*.tf' -not -path '*/.terraform/*' -exec dirname {} \; | sort -u)
for r in $roots; do
  case "$r" in */modules/*) is_module=1 ;; *) is_module=0 ;; esac
  if [ "$is_module" = 1 ] && ! grep -qE '^\s*(backend|provider)\s' "$r"/*.tf 2>/dev/null; then
    continue
  fi
  if out=$(cd "$r" && terraform init -backend=false -input=false -no-color >/dev/null 2>&1 && terraform validate -no-color 2>&1); then
    pass "validate $r"
  else
    fail "validate $r"; echo "$out" | sed 's/^/        /' | head -30
  fi
done

echo "== linters / scanners"
if command -v tflint >/dev/null 2>&1; then
  if (cd "$dir" && tflint --init >/dev/null 2>&1; tflint --recursive --no-color); then pass "tflint"; else fail "tflint"; fi
else skipped+=("tflint (see github.com/terraform-linters/tflint for install)"); fi
if command -v trivy >/dev/null 2>&1; then
  if trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL "$dir"; then pass "trivy config"; else fail "trivy config (HIGH/CRITICAL findings)"; fi
else skipped+=("trivy (brew install trivy)"); fi
if command -v checkov >/dev/null 2>&1; then
  if checkov -d "$dir" --quiet --compact >/dev/null 2>&1; then pass "checkov"; else fail "checkov (run: checkov -d $dir)"; fi
else skipped+=("checkov (pipx install checkov)"); fi

if [ ${#skipped[@]} -gt 0 ]; then
  echo "== skipped (not installed)"
  for s in "${skipped[@]}"; do echo "  SKIP  $s"; done
fi

echo
if [ "$failures" -eq 0 ]; then echo "verify: OK"; else echo "verify: $failures check(s) failed"; fi
exit $((failures > 0 ? 1 : 0))
