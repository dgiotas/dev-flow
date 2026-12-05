#!/usr/bin/env bash
# Deterministic tests for plugins/dev-flow/scripts/review-risk.sh.
# They run from .claude/test-cmd, and every diff is generated into a
# temporary directory.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
script="$here/plugins/dev-flow/scripts/review-risk.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0

pass() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fail=1; }

# mkdiff <path> <changed line>: a one-hunk git diff, line including its +/- sign
mkdiff() {
  printf 'diff --git a/%s b/%s\n--- a/%s\n+++ b/%s\n@@ -1 +1 @@\n%s\n' "$1" "$1" "$1" "$1" "$2" > "$tmp/d"
}

# expect <name> <exit> <output line>
expect() {
  out=$(bash "$script" "$tmp/d"); rc=$?
  if [ "$rc" = "$2" ] && printf '%s\n' "$out" | grep -qxF -- "$3"; then pass "$1"; else bad "$1 (rc=$rc)"; echo "$out"; fi
}

mkdiff src/format.js '+const total = a + b'
expect "plain change is clear" 0 "result=clear"
mkdiff docs/login.md '+Set the password and token.'
expect "documentation is clear" 0 "result=clear"
mkdiff docs/authors.txt '+Jane'
expect "author is not auth" 0 "result=clear"

mkdiff package.json '+  "left-pad": "1.0.0"'
expect "manifest" 1 "risk=dependencies path=package.json"
mkdiff .github/workflows/ci.yml '+  contents: write'
expect "workflow" 1 "risk=ci-infra path=.github/workflows/ci.yml"
mkdiff .env.example '+A=1'
expect "env file" 1 "risk=secrets-config path=.env.example"
mkdiff app/AuthService.php '+return true;'
expect "auth path" 1 "risk=auth path=app/AuthService.php"
mkdiff app/UserController.php '+return true;'
expect "entry point path" 1 "risk=entry-point path=app/UserController.php"
mkdiff src/a.js '-  checkPermission(user)'
expect "removed check" 1 "risk=auth path=src/a.js"
mkdiff src/a.py '+requests.get(url, verify=False)'
expect "outbound call" 1 "risk=outbound path=src/a.py"
expect "disabled verification" 1 "risk=unsafe-default path=src/a.py"
mkdiff src/a.php '+$q = "SELECT * FROM users WHERE id = $id";'
expect "raw SQL" 1 "risk=injection path=src/a.php"
mkdiff src/a.js '+++counter; const token = x'
expect "added line starting with ++" 1 "risk=auth path=src/a.js"

printf 'diff --git a/src/login.js b/src/x.js\nsimilarity index 100%%\nrename from src/login.js\nrename to src/x.js\n' > "$tmp/d"
expect "rename away from a risky path" 1 "risk=auth path=src/x.js"
printf 'diff --git a/img/upload.png b/img/upload.png\nBinary files differ\n' > "$tmp/d"
expect "binary file by path" 1 "risk=uploads path=img/upload.png"

printf ' src/a.js | 2 +-\n' > "$tmp/d"
expect "stat output is refused" 2 "error=not-diff"
printf 'diff --git src/a.js src/a.js\n' > "$tmp/d"
expect "diff without prefixes is refused" 2 "error=not-diff"
: > "$tmp/d"
expect "empty diff is refused" 2 "error=not-diff"
rm "$tmp/d"
expect "missing file" 2 "error=diff-missing"

if [ "$fail" = 0 ]; then echo ALL-PASS; else echo SOME-FAILED; exit 1; fi
