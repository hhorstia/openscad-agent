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

for t in $(declare -F | awk '{print $3}' | grep '^test_' | grep -v '^test_case$'); do
    test_case "$t"
done

echo ""
echo "$PASSED passed, $FAILED failed"
[[ "$FAILED" == 0 ]]
