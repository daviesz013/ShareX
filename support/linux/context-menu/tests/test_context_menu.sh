#!/usr/bin/env bash
# Tests for sharex-send-to and sharex-context-menu with a fake sharex-cli and
# a fake notify-send. Run: bash support/linux/context-menu/tests/test_context_menu.sh
set -u

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC=$(dirname "$HERE")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

export HOME="$TMP/home"
export XDG_DATA_HOME="$TMP/data"
export SHAREX_BIN_DIR="$TMP/bin"
export CALLS="$TMP/calls"
export NOTES="$TMP/notes"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$SHAREX_BIN_DIR" "$TMP/fakebin"
: >"$CALLS"; : >"$NOTES"

HOSTILE='Evil $(touch PWNED) "q" ; `id` %s \n'
FP1=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
FP2=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

cat >"$TMP/fakebin/sharex-cli" <<FAKE
#!/usr/bin/env bash
case \$1 in
    devices)
        printf '%s\ton line\tWise Cherry\n' $FP1 | sed 's/on line/online/'
        printf '%s\toffline\t%s\n' $FP2 '$HOSTILE'
        printf 'not-hex\tonline\tIgnored\n'
        ;;
    send)
        { printf 'ARGS:'; printf '[%s]' "\$@"; printf '\n'; } >>"\$CALLS"
        [ -n "\${FAKE_FAIL:-}" ] && { echo "Transfer declined"; exit 1; }
        exit 0
        ;;
esac
FAKE
cat >"$TMP/fakebin/notify-send" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$NOTES"
FAKE
chmod +x "$TMP/fakebin/"*
export PATH="$TMP/fakebin:$PATH"

pass=0; failed=0
check() { # check <description> <command...>
    local d=$1; shift
    if "$@"; then pass=$((pass + 1)); else failed=$((failed + 1)); printf 'FAIL: %s\n' "$d"; fi
}
contains() { grep -qF -- "$2" "$1"; }

# --- install ---
bash "$SRC/sharex-context-menu" install >"$TMP/install.out" 2>&1 || { cat "$TMP/install.out"; exit 1; }
check "helper installed" test -x "$SHAREX_BIN_DIR/sharex-send-to"
check "nautilus script for device" test -x "$XDG_DATA_HOME/nautilus/scripts/ShareX/Send to Wise Cherry"
check "nautilus choose script" test -x "$XDG_DATA_HOME/nautilus/scripts/ShareX/Send to... (choose device)"
check "nemo action for device" test -f "$XDG_DATA_HOME/nemo/actions/sharex-${FP1:0:16}.nemo_action"
check "dolphin service menu" test -x "$XDG_DATA_HOME/kio/servicemenus/sharex-send-to.desktop"
check "fallback desktop entry" test -f "$XDG_DATA_HOME/applications/sharex-send-to.desktop"
check "invalid fingerprint skipped" bash -c "! grep -rq 'not-hex' '$XDG_DATA_HOME'"
check "no hostile text in any Exec line" bash -c "! grep -rh '^Exec=' '$XDG_DATA_HOME' | grep -q 'PWNED\\|id\`\\|\$('"
check "nemo exec uses the fingerprint" contains "$XDG_DATA_HOME/nemo/actions/sharex-${FP1:0:16}.nemo_action" "--device $FP1 -- %F"
check "dolphin exec uses the fingerprint" contains "$XDG_DATA_HOME/kio/servicemenus/sharex-send-to.desktop" "--device $FP2 -- %F"
check "dolphin lists both device actions" contains "$XDG_DATA_HOME/kio/servicemenus/sharex-send-to.desktop" "Actions=sharex_${FP1:0:16};sharex_${FP2:0:16};sharex_choose;"
check "hostile alias lost its % and backslash" bash -c "grep -q '^Name=Send to Evil \$(touch PWNED)' '$XDG_DATA_HOME/nemo/actions/sharex-${FP2:0:16}.nemo_action'"

# --- the generated Nautilus script, with nasty file names ---
cd "$TMP" || exit 1
weird=("with space.txt" '-dash.txt' 'quote"d.txt' "it's.txt" '$(touch PWNED2).txt' 'back`tick`.txt' 'semi;colon.txt')
mkdir folder
for f in "${weird[@]}"; do : >"$f"; done
selected=$(printf '%s\n' "${weird[@]/#/$TMP/}" "$TMP/folder")
: >"$CALLS"
NAUTILUS_SCRIPT_SELECTED_FILE_PATHS=$selected bash "$XDG_DATA_HOME/nautilus/scripts/ShareX/Send to Wise Cherry"
status=$?
check "nautilus script exit 0" test "$status" -eq 0
expected="ARGS:[send][--to][fp:$FP1][--]"
for f in "${weird[@]}"; do expected+="[$TMP/$f]"; done
expected+="[$TMP/folder]"
check "paths arrive intact, one argument each" test "$(cat "$CALLS")" = "$expected"
check "no command injection happened" bash -c "[ ! -e '$TMP/PWNED' ] && [ ! -e '$TMP/PWNED2' ]"
check "success notification" contains "$NOTES" "Sent to Wise Cherry"
check "waiting notification" contains "$NOTES" "waiting for Wise Cherry"

# --- failure path ---
: >"$NOTES"
FAKE_FAIL=1 "$SHAREX_BIN_DIR/sharex-send-to" --device "$FP1" -- "$TMP/with space.txt"
check "failure exit status 1" test "$?" -eq 1
check "failure notification with CLI text" contains "$NOTES" "Transfer declined"

# --- usage errors ---
"$SHAREX_BIN_DIR/sharex-send-to" --device 'x; rm -rf ~' -- "$TMP/with space.txt" 2>/dev/null
check "rejects a non-hex device id" test "$?" -eq 2
"$SHAREX_BIN_DIR/sharex-send-to" --device "$FP1" -- "$TMP/missing" 2>/dev/null
check "rejects a missing file" test "$?" -eq 1
"$SHAREX_BIN_DIR/sharex-send-to" --device "$FP1" 2>/dev/null
check "rejects no files" test "$?" -eq 2

# --- file:// URI input ---
: >"$CALLS"
"$SHAREX_BIN_DIR/sharex-send-to" --device "$FP1" -- "file://$TMP/with%20space.txt"
check "decodes file:// URIs" contains "$CALLS" "[$TMP/with space.txt]"

# --- relative paths become absolute ---
: >"$CALLS"
(cd "$TMP" && "$SHAREX_BIN_DIR/sharex-send-to" --device "$FP1" -- ./-dash.txt folder)
check "relative paths are made absolute" test "$(cat "$CALLS")" = "ARGS:[send][--to][fp:$FP1][--][$TMP/./-dash.txt][$TMP/folder]"

# --- only / uninstall ---
bash "$SRC/sharex-context-menu" uninstall >/dev/null
check "uninstall removes everything" bash -c "[ ! -e '$XDG_DATA_HOME/nautilus/scripts/ShareX' ] && [ ! -e '$SHAREX_BIN_DIR/sharex-send-to' ] && ! ls '$XDG_DATA_HOME'/nemo/actions/sharex-* >/dev/null 2>&1 && [ ! -e '$XDG_DATA_HOME/kio/servicemenus/sharex-send-to.desktop' ]"
bash "$SRC/sharex-context-menu" install --only nemo >/dev/null
check "--only nemo skips dolphin" test ! -e "$XDG_DATA_HOME/kio/servicemenus/sharex-send-to.desktop"
check "--only nemo writes nemo" test -f "$XDG_DATA_HOME/nemo/actions/sharex-choose.nemo_action"
bash "$SRC/sharex-context-menu" install --only bogus >/dev/null 2>&1
check "--only validates the list" test "$?" -eq 1

printf '%d passed, %d failed\n' "$pass" "$failed"
[ "$failed" -eq 0 ]
