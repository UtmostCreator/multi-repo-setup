#!/usr/bin/env bats
# What the commands show: real line breaks, one word and colour for each state, the result.

setup() {
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export HOME="$BATS_TEST_TMPDIR/home"; mkdir -p "$HOME"
    STUBS="$BATS_TEST_TMPDIR/bin"; mkdir -p "$STUBS"
}

@test "ws-health shows real line breaks when the health check returns nothing" {
    fake="$BATS_TEST_TMPDIR/health"; mkdir -p "$fake"
    cp "$REPO_ROOT/health/dashboard.sh" "$fake/"
    printf 'exit 1\n' >"$fake/monitor.sh"
    for t in clear afplay paplay; do printf '#!/bin/sh\nexit 0\n' >"$STUBS/$t"; done
    printf '#!/bin/sh\ncat\n' >"$STUBS/glow"
    # The view loops until Ctrl+C: end it at its first wait, not after a time.
    printf '#!/bin/sh\nkill -TERM "$PPID"\n' >"$STUBS/sleep"
    chmod +x "$STUBS"/*
    run timeout 20 env WS_HEALTH_MD_REFRESH=5 PATH="$STUBS:$PATH" bash "$fake/dashboard.sh"
    [ "$status" -eq 143 ]
    [[ "$output" != *'\n'* ]]
    grep -qx -- '- Status: \*\*HALTED\*\*' <<<"$output"
}

@test "health colours: each state gets exactly one colour and one word" {
    run bash -c '
        GREEN=g YELLOW=y DIM=d RED=r RESET=
        source "$1/health/lib/render.sh"
        for s in ok success warn skip fail; do printf "%s:%s " "$(status_color "$s")" "$(status_label "$s")"; done
    ' _ "$REPO_ROOT"
    [ "$output" = "g:OK g:OK y:WARN d:SKIP r:FAIL " ]
}

@test "ws-stop-frontend says whether the ports are free" {
    eval "$(sed -n '/^report_ports()/,/^}/p' "$REPO_ROOT/workspace/frontend/stop.sh")"
    port_busy() { [ "$1" = "$BUSY" ]; }
    BUSY=none run report_ports 3000 3001
    [ "$output" = "OK    frontend  stopped; ports 3000 and 3001 are free" ]
    BUSY=3001 run report_ports 3000 3001
    [ "$output" = "WARN  frontend  port 3001 is still in use; see who holds it with: lsof -nP -iTCP:3001" ]
}
