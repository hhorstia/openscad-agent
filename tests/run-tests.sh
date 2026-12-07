#!/bin/bash

# Tests for the skill scripts. Runs against a stub openscad, so OpenSCAD
# does not need to be installed.
#
# Usage: tests/run-tests.sh

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPTS="$TESTS_DIR/../.claude/skills"
RENDER="$SCRIPTS/preview-scad/scripts/render-scad.sh"
EXPORT="$SCRIPTS/export-stl/scripts/export-stl.sh"
VERSION="$SCRIPTS/openscad/scripts/version-scad.sh"

export OPENSCAD="$TESTS_DIR/stub-openscad.sh"

PASSED=0
FAILED=0

# Each test runs in a subshell inside a fresh directory, with OUT and RC
# holding the output and exit code of the last `run` call.
run() {
    OUT=$("$@" 2>&1)
    RC=$?
}

fail() {
    echo "    $1"
    echo "    --- output (exit $RC) ---"
    echo "$OUT" | sed 's/^/    | /'
    exit 1
}

expect_contains() {
    [[ "$OUT" == *"$1"* ]] || fail "expected output to contain: $1"
}

expect_not_contains() {
    [[ "$OUT" != *"$1"* ]] || fail "expected output not to contain: $1"
}

# Checks that the stub received these arguments as consecutive, intact words.
expect_args_contain() {
    local expected
    expected=$(printf '%s\n' "$@")
    [[ -f args.txt ]] || fail "openscad was not called"
    # Newlines on both sides so only whole arguments match
    [[ $'\n'"$(cat args.txt)"$'\n' == *$'\n'"$expected"$'\n'* ]] \
        || fail "expected openscad args to contain: $*"$'\n'"    got: $(tr '\n' ' ' < args.txt)"
}

expect_exit() {
    [[ "$RC" == "$1" ]] || fail "expected exit code $1, got $RC"
}

expect_failure() {
    [[ "$RC" != 0 ]] || fail "expected a non-zero exit code"
}

test_case() {
    local name="$1"
    local dir
    dir=$(mktemp -d "${TMPDIR:-/tmp}/openscad-agent-test.XXXXXX")
    if (cd "$dir" && touch model.scad && "$name"); then
        echo "PASS  $name"
        PASSED=$((PASSED + 1))
    else
        echo "FAIL  $name"
        FAILED=$((FAILED + 1))
    fi
    rm -rf "$dir"
}

# --- render-scad.sh ---

test_render_with_output_reports_success() {
    run "$RENDER" model.scad --output model_001.png
    expect_exit 0
    expect_contains "Success: Preview saved to model_001.png"
}

test_render_default_output_reports_success() {
    run "$RENDER" model.scad
    expect_exit 0
    expect_contains "Success: Preview saved to model_preview.png"
}

test_render_fails_when_no_image_is_written() {
    STUB_WRITE=0 run "$RENDER" model.scad --output model_001.png
    expect_failure
    expect_contains "did not create model_001.png"
}

test_render_forwards_define() {
    STUB_ARGS_FILE=args.txt run "$RENDER" model.scad -D 'mode="fit_test"'
    expect_exit 0
    expect_args_contain -D 'mode="fit_test"'
}

test_render_forwards_several_defines_in_order() {
    STUB_ARGS_FILE=args.txt run "$RENDER" model.scad -D 'mode="fit_test"' -D 'cutaway=true'
    expect_exit 0
    expect_args_contain -D 'mode="fit_test"' -D 'cutaway=true'
}

test_render_define_without_value_fails() {
    run "$RENDER" model.scad -D
    expect_failure
    expect_contains "Error: -D needs a value"
}

test_render_failure_shows_openscad_output() {
    STUB_EXIT=1 STUB_WRITE=0 STUB_STDERR="ERROR: Parser error" run "$RENDER" model.scad
    expect_failure
    expect_contains "ERROR: Parser error"
}

# --- export-stl.sh ---

test_export_reports_triangle_count() {
    STUB_TRIANGLES=42 run "$EXPORT" model.scad
    expect_exit 0
    expect_contains "Triangles: 42"
}

test_export_forwards_define() {
    STUB_ARGS_FILE=args.txt run "$EXPORT" model.scad -D 'mode="fit_test"' --output model_fit.stl
    expect_exit 0
    expect_args_contain -D 'mode="fit_test"'
    expect_contains "Output: model_fit.stl"
}

test_export_define_without_value_fails() {
    run "$EXPORT" model.scad -D
    expect_failure
    expect_contains "Error: -D needs a value"
}

test_export_fails_when_openscad_fails_despite_stale_stl() {
    echo "stale" > model.stl
    STUB_EXIT=1 STUB_WRITE=0 STUB_STDERR="ERROR: Parser error" run "$EXPORT" model.scad
    expect_failure
    expect_contains "RESULT: Export failed"
    expect_not_contains "Export successful"
}

test_export_generic_warning_is_not_passed() {
    STUB_STDERR="WARNING: Ignoring unknown variable 'width'" run "$EXPORT" model.scad
    expect_exit 0
    expect_not_contains "PASSED"
    expect_contains "Ignoring unknown variable 'width'"
}

test_export_pass_does_not_claim_mesh_checks() {
    run "$EXPORT" model.scad
    expect_exit 0
    expect_contains "STATUS: PASSED - OpenSCAD reported no geometry warnings"
    expect_not_contains "watertight"
    expect_not_contains "No self-intersections found"
}

test_export_reports_non_manifold() {
    STUB_STDERR="WARNING: Object may not be a valid 2-manifold" run "$EXPORT" model.scad
    expect_contains "Non-manifold geometry detected"
    expect_not_contains "PASSED"
}

# --- version-scad.sh ---

test_version_increments_latest() {
    touch piano_001.scad piano_002.scad
    run "$VERSION" piano
    expect_exit 0
    expect_contains "Next version: piano_003"
}

test_version_name_with_regex_characters() {
    touch a+b_001.scad
    run "$VERSION" "a+b"
    expect_exit 0
    expect_contains "Next version: a+b_002"
}

# --- installing the skills elsewhere ---

# Skills get symlinked into ~/.claude/skills and used from other project folders,
# so their docs must not point at script paths inside this repo.
test_skill_docs_have_no_repo_relative_script_paths() {
    OUT=$(grep -n '\.claude/skills/' "$SCRIPTS"/*/SKILL.md)
    RC=$?
    [[ "$RC" != 0 ]] || fail "SKILL.md files still reference .claude/skills/ paths"
}

# Each skill must call its scripts through ${CLAUDE_SKILL_DIR}, every such path must
# exist, and every command in the body must be pre-approved by an identical
# allowed-tools entry (permission rules match the command text literally).
test_skill_script_paths_resolve_and_are_allowed() {
    local skill_md skill_dir paths path resolved allowed
    for skill_md in "$SCRIPTS"/*/SKILL.md; do
        skill_dir=$(dirname "$skill_md")
        paths=$(grep -o '"${CLAUDE_SKILL_DIR}/[^"]*"' "$skill_md" | sort -u)
        [[ -n "$paths" ]] || fail "$skill_md has no \${CLAUDE_SKILL_DIR} script paths"
        # The frontmatter is everything between the first two "---" lines
        allowed=$(awk 'NR == 1 && /^---$/ { inside = 1; next } inside && /^---$/ { exit } inside' "$skill_md")
        while IFS= read -r path; do
            resolved="${path//\"/}"
            resolved="$skill_dir${resolved#\$\{CLAUDE_SKILL_DIR\}}"
            [[ -x "$resolved" ]] || fail "$skill_md: $path does not resolve to an executable script"
            [[ "$allowed" == *"Bash($path *)"* ]] || fail "$skill_md: no allowed-tools entry Bash($path *)"
        done <<< "$paths"
    done
}

# Any file a skill points at through ${CLAUDE_SKILL_DIR} (scripts, reference docs) must exist.
test_skill_file_references_exist() {
    local skill_md skill_dir ref
    for skill_md in "$SCRIPTS"/*/SKILL.md; do
        skill_dir=$(dirname "$skill_md")
        while IFS= read -r ref; do
            [[ -n "$ref" ]] || continue
            [[ -e "$skill_dir${ref#\$\{CLAUDE_SKILL_DIR\}}" ]] || fail "$skill_md: $ref does not exist"
        done < <(grep -o '\${CLAUDE_SKILL_DIR}/[^"` )]*' "$skill_md" | sort -u)
    done
}

test_scripts_work_through_a_symlinked_skills_dir() {
    ln -s "$SCRIPTS" linked-skills
    run linked-skills/preview-scad/scripts/render-scad.sh model.scad --output model_001.png
    expect_exit 0
    expect_contains "Success: Preview saved to model_001.png"
    [[ -f model_001.png ]] || fail "expected model_001.png in the current folder"
}

# --- repository layout ---

# Design files live in models/<project>/ and must never be committed with the tooling.
test_models_folder_is_gitignored() {
    local repo="$TESTS_DIR/.."
    for path in models/phone_stand/phone_stand_001.scad models/phone_stand/phone_stand_001.png \
                models/phone_stand/phone_stand_001.stl models/notes.md; do
        git -C "$repo" check-ignore -q --no-index "$path" || fail "expected $path to be gitignored"
    done
}

for t in $(declare -F | awk '{print $3}' | grep '^test_' | grep -v '^test_case$'); do
    test_case "$t"
done

echo ""
echo "$PASSED passed, $FAILED failed"
[[ "$FAILED" == 0 ]]
