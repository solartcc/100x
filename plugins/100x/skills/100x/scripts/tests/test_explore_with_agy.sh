#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$SCRIPT_DIR/explore_with_agy.sh"

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/test-100x-bridge-XXXXXX")"
cleanup() { rm -rf "$TMP_ROOT"; }
trap cleanup EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local msg="$3"
  if [[ "$expected" != "$actual" ]]; then
    fail "$msg (expected='$expected', actual='$actual')"
  fi
}

STUB_AGY="$TMP_ROOT/fake-agy"
cat > "$STUB_AGY" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ -n "${STUB_ARGS_LOG:-}" ]]; then
  printf '%s\n' "$@" > "$STUB_ARGS_LOG"
fi
if [[ -n "${STUB_LAST_ARG_LOG:-}" ]]; then
  printf '%s' "${@: -1}" > "$STUB_LAST_ARG_LOG"
fi
if [[ -n "${STUB_STDERR:-}" ]]; then
  echo "$STUB_STDERR" >&2
fi
if [[ -n "${STUB_WORKDIR_LOG:-}" ]]; then
  pwd -P > "$STUB_WORKDIR_LOG"
fi
if [[ -n "${STUB_INSPECT:-}" ]]; then
  [[ ! -e .git && ! -e ignored.txt && ! -L external-link && ! -e removed.txt ]]
  [[ "$(cat a.txt)" == "unsaved" && "$(cat 'local notes/b.txt')" == "draft" ]]
fi
if [[ -n "${STUB_WAIT_FOR:-}" ]]; then
  for ((i=0; i<100; i++)); do
    [[ -s "$STUB_WAIT_FOR" ]] && break
    sleep 0.05
  done
  [[ -s "$STUB_WAIT_FOR" ]] || exit 90
fi
if [[ -n "${STUB_STAGE_IN:-}" ]]; then
  git -C "$STUB_STAGE_IN" add a.txt
fi
if [[ -n "${STUB_MUTATE_FILE:-}" ]]; then
  echo "dirty" > "$STUB_MUTATE_FILE"
fi
if [[ -n "${STUB_STDOUT:-}" ]]; then
  printf '%s\n' "$STUB_STDOUT"
fi
exit "${STUB_EXIT_CODE:-0}"
EOF
chmod +x "$STUB_AGY"

REPO="$TMP_ROOT/repo"
mkdir -p "$REPO"
git -C "$REPO" init -q
git -C "$REPO" config user.email "test@example.com"
git -C "$REPO" config user.name "Test"
echo "hello" > "$REPO/a.txt"
git -C "$REPO" add a.txt
git -C "$REPO" commit -q -m "init"

# Test 1: missing --prompt-file value exits 2 cleanly.
rc=0
bash "$TARGET" --prompt-file >/dev/null 2>&1 || rc=$?
assert_eq "2" "$rc" "missing --prompt-file argument should exit 2"

# Test 2: nonexistent AGY_BIN_OVERRIDE exits 127.
PROMPT="$TMP_ROOT/prompt.md"
echo "Optimize hot path" > "$PROMPT"
rc=0
AGY_BIN_OVERRIDE="$TMP_ROOT/no-such-agy" bash "$TARGET" --cwd "$REPO" --prompt-file "$PROMPT" >/dev/null 2>&1 || rc=$?
assert_eq "127" "$rc" "missing agy binary should exit 127"

# Test 3: happy path with leading whitespace + '/' prompt, default --sandbox, --out and --err capture.
SLASH_PROMPT="$TMP_ROOT/slash-prompt.md"
printf '  /100x optimize latency\n' > "$SLASH_PROMPT"
ARGS_LOG="$TMP_ROOT/args.log"
LAST_ARG_LOG="$TMP_ROOT/last-arg.txt"
OUT_FILE="$TMP_ROOT/out.md"
ERR_FILE="$TMP_ROOT/err.log"

AGY_BIN_OVERRIDE="$STUB_AGY" \
STUB_ARGS_LOG="$ARGS_LOG" \
STUB_LAST_ARG_LOG="$LAST_ARG_LOG" \
STUB_STDOUT="EXPLORATION_RESULT" \
STUB_STDERR="minor_notice" \
  bash "$TARGET" \
    --cwd "$REPO" \
    --model "gemini-4-neon-xhigh" \
    --timeout "5m" \
    --prompt-file "$SLASH_PROMPT" \
    --out "$OUT_FILE" \
    --err "$ERR_FILE" >/dev/null 2>&1

assert_eq "EXPLORATION_RESULT" "$(cat "$OUT_FILE")" "stdout should be written to --out"
assert_eq "minor_notice" "$(cat "$ERR_FILE")" "stderr should be written to --err"
grep -qx -- "--sandbox" "$ARGS_LOG" || fail "expected --sandbox flag by default"
grep -qx -- "--mode" "$ARGS_LOG" || fail "expected --mode flag"
grep -qx -- "plan" "$ARGS_LOG" || fail "expected plan mode"
grep -qx -- "gemini-4-neon-xhigh" "$ARGS_LOG" || fail "expected custom model"
PASSED_PROMPT="$(cat "$LAST_ARG_LOG")"
if [[ "$PASSED_PROMPT" =~ ^[[:space:]]*/ ]]; then
  fail "prompt passed to agy must not start with '/': $PASSED_PROMPT"
fi

# Test 4: non-zero agy exit code propagates cleanly along with stderr.
rc=0
AGY_BIN_OVERRIDE="$STUB_AGY" \
STUB_EXIT_CODE=42 \
STUB_STDERR="network blocked" \
  bash "$TARGET" --cwd "$REPO" --prompt-file "$PROMPT" --err "$ERR_FILE" >/dev/null 2>&1 || rc=$?
assert_eq "42" "$rc" "non-zero agy exit code should propagate"
grep -q "network blocked" "$ERR_FILE" || fail "stderr should capture failure message"

# Test 5: working tree mutation during read-only run triggers exit 3.
rc=0
AGY_BIN_OVERRIDE="$STUB_AGY" \
STUB_MUTATE_FILE="$REPO/unexpected.txt" \
STUB_STDOUT="oops" \
  bash "$TARGET" --cwd "$REPO" --prompt-file "$PROMPT" >/dev/null 2>&1 || rc=$?
assert_eq "3" "$rc" "working tree mutation should exit 3"
rm -f "$REPO/unexpected.txt"

# Test 6: --no-sandbox omits --sandbox and PATH discovery works without AGY_BIN_OVERRIDE.
FAKE_HOME="$TMP_ROOT/empty-home"
FAKE_BIN="$TMP_ROOT/fake-bin"
mkdir -p "$FAKE_HOME" "$FAKE_BIN"
cp "$STUB_AGY" "$FAKE_BIN/agy"
chmod +x "$FAKE_BIN/agy"
NO_SB_ARGS="$TMP_ROOT/no-sandbox-args.log"
HOME="$FAKE_HOME" \
PATH="$FAKE_BIN:$PATH" \
STUB_ARGS_LOG="$NO_SB_ARGS" \
STUB_STDOUT="PATH_OK" \
  bash "$TARGET" --cwd "$REPO" --no-sandbox --prompt-file "$PROMPT" >/dev/null 2>&1
if grep -qx -- "--sandbox" "$NO_SB_ARGS"; then
  fail "--no-sandbox should omit --sandbox"
fi

# Verify the actual local content, including deletion, spaces and untracked files.
echo "unsaved" > "$REPO/a.txt"
mkdir "$REPO/local notes"
echo "draft" > "$REPO/local notes/b.txt"
echo "ignored.txt" > "$REPO/.gitignore"
echo "private" > "$REPO/ignored.txt"
ln -s "$PROMPT" "$REPO/external-link"
echo "removed" > "$REPO/removed.txt"
git -C "$REPO" add removed.txt
rm "$REPO/removed.txt"
export AGY_BIN_OVERRIDE="$STUB_AGY"
bridge() {
  bash "$TARGET" --cwd "$REPO" --prompt-file "$PROMPT" "$@"
}
STUB_INSPECT=1 STUB_WORKDIR_LOG="$TMP_ROOT/snapshot" bridge
snapshot="$(cat "$TMP_ROOT/snapshot")"
[[ "$snapshot" != "$REPO" && ! -e "$snapshot" ]] || fail "snapshot was not isolated and removed"

# Integrity failures take precedence over child exit codes and suppress reports.
expect_violation() {
  local file="$1" status="$2" diagnostic="$3" rc=0
  STUB_MUTATE_FILE="$file" STUB_EXIT_CODE="$status" STUB_STDOUT="INVALID_REPORT" \
    bridge --out "$TMP_ROOT/rejected.md" > "$TMP_ROOT/rejected.stdout" 2> "$TMP_ROOT/rejected.err" || rc=$?
  assert_eq 3 "$rc" "expected integrity failure for $file with agy exit $status"
  grep -Fq "$diagnostic" "$TMP_ROOT/rejected.err" || fail "missing diagnostic for $file"
  [[ ! -s "$TMP_ROOT/rejected.stdout" && ! -e "$TMP_ROOT/rejected.md" ]] || fail "unverified output escaped"
}
expect_violation "a.txt" 0 "snapshot"
expect_violation "local notes/b.txt" 42 "snapshot"
expect_violation "local notes/added.txt" 124 "snapshot"
assert_eq "unsaved" "$(cat "$REPO/a.txt")" "original modified file was overwritten"
assert_eq "draft" "$(cat "$REPO/local notes/b.txt")" "original untracked file was overwritten"
[[ ! -e "$REPO/local notes/added.txt" ]] || fail "snapshot addition escaped"

# Model a concurrent write to the real source. Preserve it even on error/timeout.
expect_violation "$REPO/a.txt" 42 "source"
assert_eq "dirty" "$(cat "$REPO/a.txt")" "must not restore real edits"
expect_violation "$REPO/local notes/b.txt" 0 "source"
expect_violation "$REPO/local notes/added.txt" 124 "source"
STUB_STAGE_IN="$REPO" expect_violation "" 0 "Git state changed"
assert_eq "dirty" "$(git -C "$REPO" show :a.txt)" "must not unstage external edits"
rc=0
STUB_EXIT_CODE=124 STUB_STDOUT="partial" bridge > "$TMP_ROOT/timeout.out" 2>/dev/null || rc=$?
assert_eq 124 "$rc" "clean timeout must propagate"
[[ ! -s "$TMP_ROOT/timeout.out" ]] || fail "partial output leaked after timeout"

# A caller cannot point diagnostics or reports back at the original files.
ln -s "$REPO/a.txt" "$TMP_ROOT/alias"
for flag in --out --err; do
  rc=0
  bridge "$flag" "$TMP_ROOT/alias" >/dev/null 2>&1 || rc=$?
  assert_eq 2 "$rc" "reject output symlink into source"
done
assert_eq "dirty" "$(cat "$REPO/a.txt")" "caller clobbered source"

# A sparse, untracked file exercises the real byte limit without allocating its contents.
echo "!large.bin" >> "$REPO/.gitignore"
python3 -B - "$REPO/large.bin" <<'PY'
import sys
with open(sys.argv[1], "wb") as stream:
    stream.truncate(512 * 1024**2 + 1)
PY
rc=0
STUB_ARGS_LOG="$TMP_ROOT/limit.args" bridge --err "$TMP_ROOT/limit.err" \
  > "$TMP_ROOT/limit.stdout" 2> "$TMP_ROOT/limit.stderr" || rc=$?
assert_eq 2 "$rc" "oversized snapshot must fail before launch"
[[ ! -e "$TMP_ROOT/limit.args" && ! -s "$TMP_ROOT/limit.stdout" ]] || fail "oversized scope ran agy"
grep -Fq "100X_SNAPSHOT_LIMIT" "$TMP_ROOT/limit.stderr" || fail "missing resource fallback signal"
cmp "$TMP_ROOT/limit.err" "$TMP_ROOT/limit.stderr" || fail "resource diagnostics disagree"
echo "large.bin" >> "$REPO/.gitignore"

# Force overlap with no --err, including on BSD mktemp. No shared scratch paths.
for track in one two; do
  other=one
  if [[ "$track" == one ]]; then other=two; fi
  STUB_WORKDIR_LOG="$TMP_ROOT/$track.path" STUB_WAIT_FOR="$TMP_ROOT/$other.path" \
    STUB_STDERR="$track" STUB_STDOUT="$track" bridge > "$TMP_ROOT/$track.out" 2> "$TMP_ROOT/$track.err" &
  if [[ "$track" == one ]]; then first=$!; else second=$!; fi
done
wait "$first"
wait "$second"
[[ "$(cat "$TMP_ROOT/one.path")" != "$(cat "$TMP_ROOT/two.path")" ]] || fail "shared snapshot"
for track in one two; do
  assert_eq "$track" "$(cat "$TMP_ROOT/$track.out")" "crossed stdout"
  assert_eq "$track" "$(cat "$TMP_ROOT/$track.err")" "crossed stderr"
  [[ ! -e "$(cat "$TMP_ROOT/$track.path")" ]] || fail "snapshot leaked"
done

# Execute the documented example verbatim with a synthetic question.
SKILL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
example="$(sed -n '/^```bash$/,/^```$/p' "$SKILL_DIR/references/runtime-codex.md" | sed '1d;$d')"
SKILL_DIR="$SKILL_DIR" WORKSPACE_ROOT="$REPO" TARGET="ranking latency" \
  CONSTRAINTS="per-user freshness" QUESTION="Can repeated sorting disappear?" \
  STUB_LAST_ARG_LOG="$TMP_ROOT/example.prompt" STUB_STDOUT="IDEAS" \
  bash -c "$example" > "$TMP_ROOT/example.out"
assert_eq "IDEAS" "$(cat "$TMP_ROOT/example.out")" "documented invocation"
for expected in "ranking latency" "per-user freshness" "Can repeated sorting disappear?" "Read only"; do
  grep -Fq "$expected" "$TMP_ROOT/example.prompt" || fail "brief omitted $expected"
done

python3 -B -m unittest discover -s "$SCRIPT_DIR/tests" -p 'test_*.py' -v
echo "100x bridge and workflow checks passed"
