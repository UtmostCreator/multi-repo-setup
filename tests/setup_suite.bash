#!/usr/bin/env bash
# Bats runs this once, before the first test. In the box of test.sh the first program is bwrap.
setup_suite() {
    [[ "$(cat /proc/1/comm 2>/dev/null)" == bwrap ]] || {
        echo "FAIL  the tests run only in their box, so that they cannot change this computer; run: bash test.sh" >&2
        return 1
    }
}
