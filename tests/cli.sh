#!/bin/bash
# Tests for the claude-profiles CLI. Everything happens in a throwaway folder
# with a fake Claude.app and test mode on, so it never opens, quits or changes
# your real Claude, and works on CI machines without Claude installed.
#
#   bash tests/cli.sh                               # macOS system bash 3.2
#   TEST_SHELL=$(command -v bash) bash tests/cli.sh # newer bash

set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
CP="$HERE/bin/claude-profiles"
SH="${TEST_SHELL:-/bin/bash}"

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
bash "$HERE/tests/fake-claude.sh" "$T/Claude.app"
mkdir -p "$T/Applications" "$T/Support"

export CLAUDE_PROFILES_TEST_MODE=1
export CLAUDE_PROFILES_CLAUDE_APP="$T/Claude.app"
export CLAUDE_PROFILES_APPS_DIR="$T/Applications"
export CLAUDE_PROFILES_SUPPORT_DIR="$T/Support"
export CLAUDE_PROFILES_TRASH_DIR="$T/Trash"
export CLAUDE_PROFILES_SCAN_DIRS="$T/Applications"
export CLAUDE_PROFILES_BUNDLE_ID="test.claude-profiles.fake-claude"
export CLAUDE_PROFILES_TEST_LINK_HANDLER="$T/Claude.app"
export CLAUDE_PROFILES_TEST_PS="$T/ps.txt"
export CLAUDE_PROFILES_TEST_OPEN_LOG="$T/open.log"
EXE="$T/Claude.app/Contents/MacOS/Claude"
: > "$T/ps.txt"

pass=0 fail=0
ok()    { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad()   { fail=$((fail + 1)); printf 'FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '     %s\n' "$2"; }
run()   { "$SH" "$CP" "$@" 2>&1; }
runj()  { "$SH" "$CP" --json "$@" 2>/dev/null; }
check() { if eval "$2"; then ok "$1"; else bad "$1" "${3:-}"; fi; }
# Evaluate a JavaScript expression against JSON on stdin (no dependencies).
jq_js() {
  osascript -l JavaScript -e 'function run(a){var o=JSON.parse(a[0]);return String(new Function("o","return ("+a[1]+")")(o))}' "$(cat)" "$1"
}
jget() { osascript -l JavaScript -e 'function run(a){ObjC.import("Foundation");var o=JSON.parse(ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(a[0],4,null)));var v=o[a[1]];return v===null?"null":String(v)}' "$1" "$2"; }

APP="$T/Applications/Claude Test.app"
DATA="$T/Support/Claude-Test"
PLIST="$APP/Contents/Info.plist"

# --- basics
out=$(run --version);            check "version"              '[[ "$out" == "claude-profiles "* ]]' "$out"
out=$(runj --version | jq_js 'o.version'); check "version --json" '[[ "$out" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]' "$out"
"$SH" "$CP" nonsense >/dev/null 2>&1; check "unknown command exits 2" '[ $? = 2 ]'
out=$(run list);                 check "list shows default"   '[[ "$out" == *default* ]]' "$out"

# --- create
out=$(run create "bad name");    check "rejects bad names"    '[[ "$out" == *"letters, digits"* ]]' "$out"
out=$(run create Default);       check "rejects default"      '[[ "$out" == *"normal Claude app"* ]]' "$out"
out=$(run create Test --theme blue); check "rejects bad theme" '[[ "$out" == *"theme must be"* ]]' "$out"

out=$(runj create Test --theme light)
check "create succeeds"          '[ -d "$APP" ] && [ -d "$DATA" ]' "$out"
check "create --json"            '[ "$(printf "%s" "$out" | jq_js "o.profile.name+\"/\"+o.profile.theme+\"/\"+o.profile.open")" = Test/light/false ]' "$out"
check "launcher is marked"       '[ "$(/usr/libexec/PlistBuddy -c "Print :ClaudeProfilesName" "$PLIST")" = Test ]'
check "launcher has own bundle id" '[ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$PLIST")" = local.claude-profiles.Test ]'
check "launcher uses Claude icon" '[ -f "$APP/Contents/Resources/applet.icns" ] && [ ! -e "$APP/Contents/Resources/Assets.car" ]'
check "launcher signature valid" 'codesign --verify "$APP" 2>/dev/null'
check "launcher points at data dir" 'osadecompile "$APP/Contents/Resources/Scripts/main.scpt" | grep -qF "$DATA"'
check "data dir is private"      '[ "$(stat -f %Lp "$DATA")" = 700 ]'
check "theme saved"              '[ "$(jget "$DATA/config.json" userThemeMode)" = light ]'

out=$(run create Test);          check "won't overwrite a profile" '[[ "$out" == *"already exists"* ]]' "$out"

# Pretend Claude has run: a config with other keys, a null and an account.
printf '{"locale":"en-US","lastSeen":null,"userThemeMode":"light","lastKnownAccountUuid":"aaaaaaaa-1111"}' > "$DATA/config.json"
out=$(run create Test --force)
check "--force rebuilds and keeps login" '[ -d "$APP" ] && [ "$(jget "$DATA/config.json" lastKnownAccountUuid)" = aaaaaaaa-1111 ]' "$out"

# --- theme
out=$(run theme Test dark)
check "theme changes"            '[ "$(jget "$DATA/config.json" userThemeMode)" = dark ]' "$out"
check "theme keeps other keys"   '[ "$(jget "$DATA/config.json" locale)" = en-US ] && [ "$(jget "$DATA/config.json" lastSeen)" = null ]'
out=$(run theme Nope dark);      check "theme needs a profile" '[[ "$out" == *"no profile named"* ]]' "$out"

# --- list
out=$(run list)
check "list shows profile"       'printf "%s" "$out" | grep -E "^Test +no +aaaaaaaa +dark" >/dev/null' "$out"
out=$(runj list)
check "list --json"              '[ "$(printf "%s" "$out" | jq_js "o.profiles.map(p=>p.name+\":\"+p.account).join(\",\")")" = "default:null,Test:aaaaaaaa-1111" ]' "$out"

printf ' 222 %s --user-data-dir=%s\n' "$EXE" "$DATA" > "$T/ps.txt"
out=$(runj list)
check "list sees an open profile" '[ "$(printf "%s" "$out" | jq_js "o.profiles[1].open+\"/\"+o.profiles[1].pid")" = true/222 ]' "$out"

# Regression: many Claude processes, with SIGPIPE ignored as under Node.js.
{ printf ' 111 %s\n' "$EXE"; for i in $(seq 300 900); do printf ' %s %s --user-data-dir=/x/%s\n' "$i" "$EXE" "$i"; done; } > "$T/ps.txt"
out=$( (trap '' PIPE; "$SH" "$CP" --json list 2>&1) ); code=$?
check "list --json with many Claude processes" '[ "$code" = 0 ] && [ "$(printf "%s" "$out" | jq_js "o.profiles[0].pid")" = 111 ]' "exit $code: ${out:0:300}"
out=$( ("$SH" "$CP" --json list 2>&1) ); code=$?
check "same, with SIGPIPE at default" '[ "$code" = 0 ]' "exit $code: ${out:0:300}"
printf ' 222 %s --user-data-dir=%s\n' "$EXE" "$DATA" > "$T/ps.txt"
out=$(run theme Test light);     check "theme refuses while open" '[[ "$out" == *"is open"* ]]' "$out"
: > "$T/ps.txt"

mkdir -p "$T/Support/Claude"
printf '{"lastKnownAccountUuid":"aaaaaaaa-1111"}' > "$T/Support/Claude/config.json"
out=$(run list);                 check "list warns on shared account" '[[ "$out" == *"same account"* ]]' "$out"
out=$(runj list | jq_js 'JSON.stringify(o.sharedAccounts)')
check "list --json shared accounts" '[ "$out" = "[[\"default\",\"Test\"]]" ]' "$out"

# --- doctor
"$SH" "$CP" doctor >/dev/null 2>&1; check "doctor exits 3 on problems" '[ $? = 3 ]'
out=$(runj doctor | jq_js 'o.ok+"/"+o.checks.filter(c=>!c.ok).map(c=>c.id).join(",")')
check "doctor --json flags shared account" '[ "$out" = false/shared-account ]' "$out"
printf '{"lastKnownAccountUuid":"bbbbbbbb-2222"}' > "$T/Support/Claude/config.json"
"$SH" "$CP" doctor >/dev/null 2>&1; check "doctor exits 0 when fine" '[ $? = 0 ]'

FAKE="$T/Applications/Claude 2.app"
bash "$HERE/tests/fake-claude.sh" "$FAKE"
out=$(runj doctor | jq_js 'o.checks.filter(c=>c.id=="stray-copies")[0].paths.join(",")')
check "doctor finds Claude copy" '[ "$out" = "$FAKE" ]' "$out"
out=$(run doctor --fix 2>&1);    check "doctor --fix asks first" '[[ "$out" == *"--yes"* ]] && [ -d "$FAKE" ]' "$out"
out=$(runj --yes doctor --fix | jq_js 'o.ok+"/"+o.checks.filter(c=>c.id=="stray-copies")[0].fixed')
check "doctor --fix bins the copy" '[ "$out" = true/true ] && [ ! -e "$FAKE" ] && [ -d "$T/Trash/Claude 2.app" ]' "$out"

CLAUDE_PROFILES_TEST_LINK_HANDLER="/Applications/Other.app" "$SH" "$CP" doctor >/dev/null 2>&1
check "doctor flags wrong link handler" '[ $? = 3 ]'

# --- login
out=$(run login Nope);           check "login needs a profile" '[[ "$out" == *"no profile named"* ]]' "$out"
printf ' 111 %s\n' "$EXE" > "$T/ps.txt"
out=$(run login Test --timeout 0); check "login refuses while others open" '[[ "$out" == *"quit them first"* ]]' "$out"
: > "$T/open.log"
out=$(runj --yes login Test --quit-others --timeout 0)
check "login --quit-others closes and reopens" '[ "$(printf "%s" "$out" | jq_js "o.signedIn+\"/\"+o.reopened.join(\",\")")" = false/default ] && [ ! -s "$T/ps.txt" ] && [ "$(tr "\n" , < "$T/open.log")" = "Test,default," ]' "$out"

( sleep 1; printf '{"lastKnownAccountUuid":"bbbbbbbb-2222"}' > "$DATA/config.json" ) &
out=$(runj login Test --timeout 10)
wait
check "login sees the new account" '[ "$(printf "%s" "$out" | jq_js "o.signedIn+\"/\"+o.account+\"/\"+o.previousAccount")" = true/bbbbbbbb-2222/aaaaaaaa-1111 ]' "$out"
check "login warns about shared account" '[ "$(printf "%s" "$out" | jq_js "o.sharedWith.join()")" = default ]' "$out"

# --- open / remove
: > "$T/open.log"
out=$(runj open Test);           check "open" '[ "$(cat "$T/open.log")" = Test ]' "$out"
out=$(run remove default);       check "can't remove default" '[[ "$out" == *"can'"'"'t be removed"* ]]' "$out"
out=$(run remove Test)
check "remove bins the app, keeps data" '[ ! -e "$APP" ] && [ -d "$T/Trash/Claude Test.app" ] && [ -d "$DATA" ]' "$out"
run create Test >/dev/null
out=$(runj --yes remove Test --data)
check "remove --data bins the data" '[ "$(printf "%s" "$out" | jq_js "o.dataRemoved")" = true ] && [ ! -e "$DATA" ] && [ -d "$T/Trash/Claude-Test" ]' "$out"
# create --force, remove and remove --data each binned a "Claude Test.app", often within one second.
check "same name in Bin is kept"  '[ "$(ls "$T/Trash" | grep -c "^Claude Test")" = 3 ] && [ -z "$(find "$T/Trash" -mindepth 2 -maxdepth 2 -name "Claude Test*.app")" ]' "$(ls "$T/Trash")"
mkdir -p "$T/x"; for i in 1 2 3; do mkdir -p "$T/x/Same.app"; "$SH" -c 'source /dev/stdin' <<< "$(sed -n "/^trash() {/,/^}/p" "$CP"); TRASH_DIR=\"$T/Trash2\"; lsregister() { :; }; trash \"$T/x/Same.app\""; done
check "binning one name 3 times in a second" '[ "$(ls "$T/Trash2" | grep -c "^Same")" = 3 ]' "$(ls "$T/Trash2" 2>&1)"

printf '\n%d passed, %d failed (bash %s)\n' "$pass" "$fail" "$("$SH" -c 'echo $BASH_VERSION')"
[ "$fail" = 0 ]
