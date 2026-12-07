#!/bin/bash

# Stand-in for the openscad binary, used by run-tests.sh.
# Behaviour is controlled with env vars so each test can simulate a scenario:
#   STUB_STDERR     text printed to stderr (OpenSCAD prints warnings there)
#   STUB_EXIT       exit code (default 0)
#   STUB_WRITE      1 to write the -o file, 0 to skip it (default 1)
#   STUB_TRIANGLES  triangle count written into a binary STL (default 12)
#   STUB_ARGS_FILE  if set, every argument is written to this file, one per line

if [[ -n "$STUB_ARGS_FILE" ]]; then
    printf '%s\n' "$@" > "$STUB_ARGS_FILE"
fi

OUT=""
FORMAT=""
while [[ $# -gt 0 ]]; do
    case $1 in
        -o) OUT="$2"; shift 2 ;;
        --export-format) FORMAT="$2"; shift 2 ;;
        *) shift ;;
    esac
done

if [[ -n "$STUB_STDERR" ]]; then
    echo "$STUB_STDERR" >&2
fi

if [[ "${STUB_WRITE:-1}" == 1 && -n "$OUT" ]]; then
    if [[ "$FORMAT" == "binstl" ]]; then
        # Binary STL: 80-byte header, then the triangle count as little-endian uint32
        n=${STUB_TRIANGLES:-12}
        {
            head -c 80 /dev/zero
            printf "$(printf '\\%03o\\%03o\\%03o\\%03o' \
                $((n & 255)) $(((n >> 8) & 255)) $(((n >> 16) & 255)) $(((n >> 24) & 255)))"
        } > "$OUT"
    else
        echo "stub output" > "$OUT"
    fi
fi

exit "${STUB_EXIT:-0}"
