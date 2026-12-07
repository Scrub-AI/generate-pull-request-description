#!/bin/sh
# Check that /entrypoint.sh writes the generated description to $GITHUB_OUTPUT byte for byte. Run it inside the
# action's image, where /bin/sh is dash (see .github/workflows/test-entrypoint.yml). It replaces the generator in the
# image with a stub, so don't run it anywhere else.
set -eu

if [ ! -f /.dockerenv ] || [ ! -x /entrypoint.sh ]; then
    echo "Run this inside the action's image: see .github/workflows/test-entrypoint.yml" >&2
    exit 2
fi

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/workspace"

# Backslash sequences that dash's `echo` turns into control characters, `\c` (where it stops writing), printf
# directives, a CRLF line ending as the GitHub web editor writes them, and lines that match the old fixed delimiter.
cat > "$tmp/expected" <<'END'
Escapes: \n \b \t \r \f \v \0 \0101 \033[31m \x1c \d \s \A
Doubled backslashes: \\ \\n \\\\
| `\bword\b` | `[^\n]+` |
Printf directives: %s %d %b %%
\c Everything after this used to be cut off.
EOF
pull_request_description<<EOF
END
printf 'A CRLF line\r\n' >> "$tmp/expected"
printf 'Last line\n' >> "$tmp/expected"

generator=$(command -v generate-pull-request-description)

# 1. The description comes back unchanged, between a random delimiter that no line of it matches.
cat > "$generator" <<END
#!/bin/sh
cat "$tmp/expected"
END

GITHUB_WORKSPACE="$tmp/workspace" GITHUB_OUTPUT="$tmp/output" /entrypoint.sh url token '# Contents' -

header=$(head -n 1 "$tmp/output")
delimiter=${header#pull_request_description<<}
[ "$delimiter" != "$header" ] || fail "the first line isn't 'pull_request_description<<DELIMITER': $header"
printf '%s\n' "$delimiter" | grep -qx 'EOF_[0-9a-f]\{32\}' || fail "the delimiter isn't random: $delimiter"
[ "$(tail -n 1 "$tmp/output")" = "$delimiter" ] || fail "the last line isn't the delimiter"
[ "$(grep -cxF "$delimiter" "$tmp/output")" = 1 ] || fail "the delimiter appears more than once"

sed '1d;$d' "$tmp/output" > "$tmp/actual"
if ! cmp "$tmp/expected" "$tmp/actual"; then
    echo "Expected:" >&2
    od -c "$tmp/expected" >&2
    echo "Written:" >&2
    od -c "$tmp/actual" >&2
    fail "the description changed on its way to \$GITHUB_OUTPUT"
fi
echo "ok: the description is written verbatim between '$delimiter' lines"

# 2. If the generator fails, so does the entrypoint, and it writes no output.
cat > "$generator" <<'END'
#!/bin/sh
echo 'partial output' && exit 3
END

: > "$tmp/output"
status=0
GITHUB_WORKSPACE="$tmp/workspace" GITHUB_OUTPUT="$tmp/output" /entrypoint.sh url token '# Contents' - || status=$?
[ "$status" = 3 ] || fail "the entrypoint exited with $status, not the generator's 3"
[ ! -s "$tmp/output" ] || fail "the entrypoint wrote output although the generator failed"
echo "ok: a failing generator fails the entrypoint and writes no output"
