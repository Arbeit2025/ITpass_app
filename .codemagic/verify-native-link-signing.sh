#!/usr/bin/env bash
set -euo pipefail
[[ "$#" == 3 ]] || { echo 'Usage: verify_native_link_signing.sh APP TEAM_ID BUNDLE_ID' >&2; exit 2; }
app="$1"
tmp="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/native-signing.XXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
codesign --verify --strict "$app"
codesign -d --entitlements :- "$app" > "$tmp/signature.plist"
[[ -f "$app/embedded.mobileprovision" ]] || {
  echo "::error::The signed native build has no embedded provisioning profile."
  exit 1
}
security cms -D -i "$app/embedded.mobileprovision" > "$tmp/profile.plist"
python3 - "$tmp/signature.plist" "$tmp/profile.plist" "$2" "$3" <<'PY'
import plistlib
import sys

group = "group.com.arbeit.studylog.link"
identifier = sys.argv[4]
team = sys.argv[3]
with open(sys.argv[1], "rb") as f:
    signature = plistlib.load(f)
with open(sys.argv[2], "rb") as f:
    profile = plistlib.load(f)
def fail(message):
    raise SystemExit(f"::error::{message}")

entitlement = "com.apple.security.application-groups"
profile_entitlements = profile.get("Entitlements", {})
expected_app = team + "." + identifier
if signature.get("application-identifier") != expected_app:
    fail("Archive or export signature belongs to the wrong application or team.")
if profile_entitlements.get("application-identifier") != expected_app:
    fail("The embedded provisioning profile belongs to the wrong application or team.")
if signature.get(entitlement) != [group]:
    fail("The app signature is missing the exact Studylog and IT Passport App Group.")
if group not in (profile_entitlements.get(entitlement) or []):
    fail("The embedded provisioning profile lacks the App Group. Refresh Apple provisioning before retrying.")
print("Verified native App Group in app signature and embedded profile.")
PY
