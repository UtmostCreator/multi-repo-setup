#!/usr/bin/env bats
# The ws commands: the same in fish and zsh, and each one starts a script that is here.

bats_require_minimum_version 1.5.0
setup() { ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"; }

# NAME<TAB>SCRIPT for each command, with the folders spelled out.
zsh_list() {
    sed -nE 's/^alias ([a-z-]+)=["'\'']([^"'\'']+)["'\''].*/\1\t\2/p' "$ROOT/shell/ws.zsh" |
        sed -E 's#bash ##; s#\$WS_(HEALTH|LOGGING)_DIR#$WS_PROJECTS_DIR/\L\1#' | sort
}
fish_list() {
    awk '/^function / { name = $2; next }
         name != "" && (/^ *bash / || /^ *res /) { sub(/^ *(bash )?/, ""); gsub(/"/, ""); sub(/ *\$argv$/, ""); print name "\t" $0; name = "" }' "$ROOT/shell/ws.fish" | sort
}

@test "fish and zsh have the same commands, and every script is here" {
    run diff <(zsh_list) <(fish_list)
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ "$(zsh_list | wc -l)" -ge 17 ]
    local script
    while IFS= read -r script; do
        [ -f "$ROOT/$script" ] || { echo "missing: $script"; return 1; }
    done < <(zsh_list | sed -n 's#.*\$WS_PROJECTS_DIR/##p')
}

@test "every mise task starts a script that is here" {
    local script count=0
    while IFS= read -r script; do
        count=$((count + 1))
        [ -f "$ROOT/$script" ] || { echo "missing: $script"; return 1; }
    done < <(sed -n "s/^run = 'bash \(.*\)'$/\1/p" "$ROOT/mise.toml")
    [ "$count" -eq 5 ]
}

@test "both files load from another folder and find this one" {
    cd /
    if command -v fish >/dev/null; then
        run fish --no-config -c "source $ROOT/shell/ws.fish; functions -q ws ws-health log-errors; and echo \$WS_PROJECTS_DIR"
        [ "$output" = "$ROOT" ] || { echo "$output"; return 1; }
    fi
    if command -v zsh >/dev/null; then
        run zsh -fc "source $ROOT/shell/ws.zsh; alias ws >/dev/null && echo \$WS_PROJECTS_DIR"
        [ "$output" = "$ROOT" ] || { echo "$output"; return 1; }
    fi
}

@test "log-errors goes to restsift, and says so when restsift is missing" {
    command -v fish >/dev/null || skip "fish not installed"
    mkdir "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/only-fish"
    printf '#!/bin/sh\necho "res $*"\n' >"$BATS_TEST_TMPDIR/bin/res"; chmod +x "$BATS_TEST_TMPDIR/bin/res"
    run env PATH="$BATS_TEST_TMPDIR/bin:$PATH" fish --no-config -c "source $ROOT/shell/ws.fish; log-errors --level error app.log"
    [ "$output" = "res log-errors --level error app.log" ]
    # Only fish: the folder it is installed in can hold res as well.
    ln -s "$(command -v fish)" "$BATS_TEST_TMPDIR/only-fish/fish"
    run -127 env PATH="$BATS_TEST_TMPDIR/only-fish" fish --no-config -c "source $ROOT/shell/ws.fish; log-errors x.log"
    [[ "$output" == *"restsift"* ]]
}
