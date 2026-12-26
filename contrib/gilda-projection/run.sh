#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: 2026 Jijie Wei (varwof)
# One-command runner for the Gilda/CLC-E projection package (draft).
# Usage:
#   ./run.sh
#   ./run.sh --verifier "<cmd>"
#   REGISTER_DIR=/path/to/register ./run.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
MANIFEST="$HERE/MANIFEST.json"

if command -v python3 >/dev/null 2>&1; then
  PY=python3
else
  echo "error: python3 is required" >&2
  exit 2
fi

# Verify manifest pins and extract vector rows.
"$PY" - "$HERE" "$MANIFEST" <<'PY'
import hashlib, json, os, sys
here, manifest_path = sys.argv[1], sys.argv[2]
man = json.load(open(manifest_path, encoding="utf-8"))
def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()
errors = []
def check(rel, want):
    p = os.path.join(here, rel)
    if not os.path.isfile(p):
        errors.append("missing " + rel); return
    got = sha(p)
    if got != want:
        errors.append("pin mismatch %s: %s != %s" % (rel, got, want))
check(man["profile"]["file"], man["profile"]["sha256"])
check(man["aggregate"]["file"], man["aggregate"]["sha256"])
check(man["runner"]["file"], man["runner"]["sha256"])
for v in man["vectors"]:
    check(v["file"], v["sha256"])
if errors:
    print("MANIFEST VERIFY FAILED", file=sys.stderr)
    for e in errors: print("  " + e, file=sys.stderr)
    raise SystemExit(1)
print("manifest pins: OK (%d vectors)" % len(man["vectors"]))
PY

REFERENCE=0
VERIFIER=""
case "${1:-}" in
  "")
    REFERENCE=1
    ;;
  --help|-h)
    sed -n '5,8p' "$0" | sed 's/^# //'
    exit 0
    ;;
  --verifier)
    VERIFIER="${2:?--verifier requires a command}"
    shift 2
    if [ "$#" -ne 0 ]; then
      echo "error: unexpected argument(s): $*" >&2
      exit 2
    fi
    ;;
  *)
    echo "error: unknown argument: $1" >&2
    exit 2
    ;;
esac

if [ "$REFERENCE" = 1 ]; then
  REGISTER_DIR="${REGISTER_DIR:-$HERE/../../../register}"
  if [ ! -d "$REGISTER_DIR" ] || ! command -v go >/dev/null 2>&1; then
    echo "error: reference runner needs a sibling register checkout and go; set REGISTER_DIR" >&2
    exit 2
  fi
  echo "reference runner: $REGISTER_DIR/cmd/evidence-vectors-run"
  (cd "$REGISTER_DIR" && CLC_EVIDENCE_VECTORS="$HERE/vectors/evidence-vectors.json" go run ./cmd/evidence-vectors-run)
  exit $?
fi

"$PY" - "$HERE" "$MANIFEST" "$VERIFIER" <<'PY'
import json, os, shlex, subprocess, sys
here, manifest_path, verifier = sys.argv[1], sys.argv[2], sys.argv[3]
man = json.load(open(manifest_path, encoding="utf-8"))
vecs = man["vectors"]
outerr = sys.stderr

def run_one(v):
    path = os.path.join(here, v["file"])
    if "{vector}" in verifier:
        cmd = ["bash", "-c", verifier.replace("{vector}", shlex.quote(path))]
    else:
        cmd = shlex.split(verifier) + [path]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=60)
    lines = [l.strip() for l in p.stdout.splitlines() if l.strip()]
    if p.returncode != 0:
        return False, "exit=%d last=%r stderr=%r" % (p.returncode, lines[-1] if lines else "", p.stderr.strip()[:200])
    if not lines:
        return False, "no JSON output"
    try:
        got = json.loads(lines[-1])
    except Exception as exc:
        return False, "last line is not JSON: %s (%r)" % (exc, lines[-1][:120])
    if not isinstance(got, dict):
        return False, "output is not a JSON object"
    exp = v["expect"]
    if "error" in exp:
        return exp["error"] in str(got.get("error", "")), json.dumps(got, ensure_ascii=False)
    if "action_id" in exp:
        return got.get("action_id") == exp["action_id"], json.dumps(got, ensure_ascii=False)
    if "satisfaction" in exp:
        s = got.get("satisfaction") or {}
        if s.get("verdict") != exp["satisfaction"].get("verdict"):
            return False, json.dumps(got, ensure_ascii=False)
        if exp["satisfaction"].get("reason") and s.get("reason") != exp["satisfaction"]["reason"]:
            return False, json.dumps(got, ensure_ascii=False)
    if "verdict" in exp:
        gv = str(got.get("verdict", ""))
        if not gv.startswith(exp["verdict"]):
            return False, json.dumps(got, ensure_ascii=False)
    if exp.get("reason") and exp["reason"] not in json.dumps(got, ensure_ascii=False):
        return False, json.dumps(got, ensure_ascii=False)
    if "expression" in exp and got.get("expression") != exp["expression"]:
        return False, json.dumps(got, ensure_ascii=False)
    if "missing_roles" in exp:
        a = sorted(got.get("missing_roles") or [])
        b = sorted(exp["missing_roles"])
        if a != b:
            return False, json.dumps(got, ensure_ascii=False)
    return True, json.dumps(got, ensure_ascii=False)

passed = 0
for v in vecs:
    ok, detail = run_one(v)
    passed += ok
    print("%-8s %-14s %-4s expect=%s" % (v["id"], v["kind"], "PASS" if ok else "FAIL", v["expect_label"]))
    if not ok:
        print("         " + detail[:240])
print("Total: %d | Pass: %d | Fail: %d" % (len(vecs), passed, len(vecs) - passed))
raise SystemExit(0 if passed == len(vecs) else 1)
PY
