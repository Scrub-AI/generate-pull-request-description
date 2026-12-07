#!/bin/sh -l
cd "$GITHUB_WORKSPACE" || exit 1

description=$(generate-pull-request-description PULL_REQUEST_START --pull-request-url="$1" --api-token="$2" --header="$3" --list-item-symbol="$4") || exit

# Write the description verbatim. `/bin/sh` is dash here, and dash's `echo` always expands backslash escapes, so a
# description mentioning e.g. `\n`, `\b` or `\c` came back with control characters in it or cut short. A fixed
# delimiter such as `EOF` would also end the output early if the description had a line that matched it.
delimiter="EOF_$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"

{
    printf 'pull_request_description<<%s\n' "$delimiter"
    printf '%s\n' "$description"
    printf '%s\n' "$delimiter"
} >> "$GITHUB_OUTPUT"
