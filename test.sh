#!/usr/bin/env bash
# Runs the tests: bash test.sh [BATS OPTION...] [FILE...]   (without a file: all of them)
# The tests start and stop programs, so they run only in a box of bubblewrap: no network, no
# rights, no other programs, and everything read-only except an empty /tmp. Your home and the
# services in /run are not there. Without bubblewrap nothing runs, so not on macOS yet.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
root="$PWD"
if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then sed -n '2,5s/^# //p' test.sh; exit 0; fi
for need in bwrap bats python3 yq jq tmux; do
  command -v "$need" >/dev/null || { echo "FAIL  tests  $need is not installed; nothing was run" >&2; exit 1; }
done

files=0
for arg in "$@"; do [[ "$arg" != *.bats ]] || files=1; done
run='bats "$@"'
if ((files == 0)); then
  set -- "$@" tests logging/test
  run='python3 -m unittest discover -s health -p test_health.py && bats "$@"'
fi

home="$(unset HOME; echo ~)"
box=(bwrap --die-with-parent --new-session --unshare-all --cap-drop ALL --ro-bind / / --dev /dev --proc /proc
  --tmpfs /tmp --tmpfs /var/tmp --tmpfs /run)
for dir in /home /root /Users /mnt /media /srv "$home" /nix/var/nix/daemon-socket; do
  [[ ! -d "$dir" || -L "$dir" ]] || box+=(--tmpfs "$dir")
done
[[ ! -e /run/current-system ]] || box+=(--ro-bind /run/current-system /run/current-system)
# Programs that are installed in your home, such as ~/.nix-profile/bin.
while IFS= read -r -d : dir; do
  [[ "$dir" == "$home"/?* && -d "$dir" ]] || continue
  box+=(--ro-bind "$(realpath "$dir")" "$dir")
done <<<"$PATH:"
box+=(--ro-bind "$root" "$root" --remount-ro "$home" --remount-ro /run --chdir "$root" --clearenv)
for name in PATH USER LOGNAME LANG LC_ALL TZ LOCALE_ARCHIVE; do
  [[ -z "${!name+x}" ]] || box+=(--setenv "$name" "${!name}")
done
exec "${box[@]}" --setenv HOME /tmp --setenv TERM xterm --setenv PYTHONDONTWRITEBYTECODE 1 \
  --setenv __NIXOS_SET_ENVIRONMENT_DONE 1 bash -c "$run" _ "$@"
