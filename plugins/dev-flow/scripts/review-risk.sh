#!/usr/bin/env bash
# review-risk.sh: decide whether a diff needs a security review. A keyword
# heuristic over changed paths and changed lines (added and removed), not a
# security analysis. Documentation files (md, mdx, rst, adoc) are not matched.
# Used by /dev-flow:build step 5 and the pr-review skill.
# Usage: bash review-risk.sh <diff-file>   (git unified diff with a/ b/ prefixes)
# Output (key=value lines): one risk=<category> path=<path> per match, files=<n>,
#   risks=<n>, result=clear|risky, and a final summary= line.
#   Errors print error=<code> then summary=.
# Exit: 0 clear, 1 risky, 2 usage or unreadable input (error=usage|diff-missing|not-diff).
# Skip a security review only on exit 0.
set -u

die() { echo "error=$1"; echo "summary=$2"; exit 2; }

[ "$#" = 1 ] || die usage "usage: bash review-risk.sh <diff-file>"
[ -f "$1" ] || die diff-missing "diff not found: $1"

out=$(LC_ALL=C awk '
function hit(c) { if (!((c, path) in seen)) { seen[c, path] = 1; risks++; print "risk=" c " path=" path } }
function paths(p) {
  if (p ~ /(^|\/)(package(-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|composer\.(json|lock)|requirements[^\/]*\.txt|pyproject\.toml|poetry\.lock|uv\.lock|go\.(mod|sum)|cargo\.(toml|lock)|pom\.xml|(build|settings)\.gradle(\.kts)?|gemfile(\.lock)?)$/) hit("dependencies")
  if (p ~ /(^|\/)(\.github|\.circleci|k8s|helm|terraform|nginx)\// || p ~ /(^|\/)(\.gitlab-ci\.yml|dockerfile[^\/]*|docker-compose[^\/]*|compose\.ya?ml|jenkinsfile)$/ || p ~ /\.tf$/) hit("ci-infra")
  if (p ~ /(^|\/)\.env[^\/]*$/ || p ~ /\.(pem|key|p12|pfx)$/ || p ~ /secret|credential/) hit("secrets-config")
  if (p ~ /auth($|[^o]|ori[sz])|oauth|login|session|permission|polic(y|ies)|middleware|security|jwt|password/) hit("auth")
  if (p ~ /payment|billing|checkout|invoice|wallet|stripe/) hit("payments")
  if (p ~ /crypt/) hit("crypto")
  if (p ~ /upload/) hit("uploads")
  if (p ~ /controller|route|handler|webhook|resolver|(^|\/)api\//) hit("entry-point")
}
function lines(l) {
  if (l ~ /passw(or)?d|secret|api[_-]?key|token|jwt|oauth|session|cookie|authori[sz]|authenticat|permission|csrf|isadmin|is_admin/) hit("auth")
  if (l ~ /payment|stripe|iban|cvv|(credit|debit)[_ -]?card|card[_-]?number/) hit("payments")
  if (l ~ /encrypt|decrypt|hmac|bcrypt|argon2|md5|sha1|private[_ -]?key|math\.random|mt_rand/) hit("crypto")
  if (l ~ /upload|multipart|\$_files/) hit("uploads")
  if (l ~ /\$_(get|post|request|cookie)|req(uest)?\.(body|query|params|headers)|@(request|get|post|put|patch|delete)mapping|@(app|router)\.(route|get|post|put|patch|delete)|(app|router)\.(get|post|put|patch|delete)\(/) hit("entry-point")
  if (l ~ /(^|[^a-z_])(eval|exec|system|popen)\(|shell_exec|child_process|subprocess|unserialize|pickle\.|yaml\.load|innerhtml|v-html|whereraw|selectraw|db::raw|queryraw|select .+ from |insert into |delete from |update .+ set /) hit("injection")
  if (l ~ /curl|guzzle|httpclient|resttemplate|urlopen|requests\.(get|post|put|delete)|file_get_contents|axios|redirect/) hit("outbound")
  if (l ~ /verify *= *false|rejectunauthorized|insecureskipverify|access-control-allow|cors|chmod|debug *[=:] *true/) hit("unsafe-default")
}
/^diff --git / {
  files++; hunk = 0; doc = 0
  s = $0; sub(/\r$/, "", s); sub(/"$/, "", s)
  n = split(s, a, / "?b\//)
  path = a[n]
  if (n < 2) { bad = 1; next }
  doc = (tolower(path) ~ /\.(md|mdx|rst|adoc)$/)
  if (!doc) paths(tolower(path))
  next
}
/^rename from / { p = tolower(substr($0, 13)); if (!doc) paths(p); next }
/^@@/ { hunk = 1; next }
hunk && /^[-+]/ { if (!doc) lines(tolower(substr($0, 2))) }
END {
  if (bad || !files) exit 2
  print "files=" files
  print "risks=" risks + 0
}
' "$1") || die not-diff "no readable git diff headers (diff --git a/ b/) in $1"

echo "$out"
risks=${out##*risks=}
files=${out##*files=}; files=${files%%$'\n'*}
if [ "$risks" = 0 ]; then
  echo "result=clear"
  echo "summary=review-risk: no security-sensitive match in $files file(s)"
  exit 0
fi
echo "result=risky"
echo "summary=review-risk: $risks security-sensitive match(es) in $files file(s)"
exit 1
