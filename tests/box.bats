#!/usr/bin/env bats
# The box of test.sh: what a broken script could reach is not there.

@test "the box has no network, no rights, no files of yours, and this repository is read-only" {
    [ "$(sed -n 's/^ *\([a-z0-9]*\):.*/\1/p' /proc/net/dev | grep -vE '^(lo|sit0|tunl0|gre0|gretap0|erspan0|ip_vti0|ip6_vti0|ip6tnl0|ip6gre0)$' | wc -l)" -eq 0 ]
    grep -q '^CapEff:[[:space:]]*0*$' /proc/self/status
    local home; home="$(unset HOME; echo ~)"
    [ ! -e "$home/.ssh" ]
    run touch "$home/x"
    [ "$status" -ne 0 ]
    run touch "$BATS_TEST_DIRNAME/x"
    [ "$status" -ne 0 ]
    [ ! -S /nix/var/nix/daemon-socket/socket ]
}
