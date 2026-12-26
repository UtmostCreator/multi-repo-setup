# multi-repo-setup

Work on several project repositories at once: a tmux workspace, health checks,
logs, and GitHub helpers. For Linux, WSL2 and macOS; Laravel Herd steps are for macOS only.

It was a folder of [app-configs](https://github.com/utmostcreator/app-configs) until December 2026;
the history came along. It works without app-configs. app-configs installs a fixed version of it with Nix,
loads the `ws` commands in your shell and writes the settings file. To use your own clone instead,
set `WS_PROJECTS_DIR` to its folder.

Everything is config-driven — there are no project names in any tracked
script. The real values are in `~/.config/projects/config.yaml`, which is yours
and not in this repository.

## What it gives you

| Command | Script | What it does |
|------|--------|--------------|
| `ws` | `tmux/master.sh` | Master workspace (fixed 5-pane layout, percentage model). Configured via `WS_*` variables in `workspace/config.sh`, not `config.yaml`. |
| `mise run projects:ssh` | `tmux/ssh.sh` | N tmux panes, one `ssh <alias>` per entry under `ssh_workspace.hosts`. |
| `mise run projects:repo -- <id>` | `repo-checks.sh` | Per-repo git status snapshot for one project. |
| `mise run projects:health` | `health/run.sh` | Discover & run every `health/checks.d/*.sh`, pretty-print via `glow`. `-- --json` gives raw JSON for dashboards. |
| `mise run projects:sync-main` | `github/sync-main.sh` | Fetch + fast-forward `main` on every project. |
| `mise run projects:pr-watch` | `github/pr-watch.sh` | Poll GitHub for PR transitions on tracked repos. |

## Setup (once per host)

```bash
git clone https://github.com/utmostcreator/multi-repo-setup.git   # only without app-configs, or to change the scripts

# In app-configs: the settings, which stay out of Git
cp home/projects.yaml.example home/.chezmoidata/projects.yaml
$EDITOR home/.chezmoidata/projects.yaml
mise run apply       # writes ~/.config/projects/config.yaml
```

Run the `mise run projects:*` commands in this folder; the first time, mise asks you to run
`mise trust`. `bash health/run.sh` and the other scripts work without mise.

Without app-configs, write `~/.config/projects/config.yaml` yourself with the schema below,
and load the `ws` commands from your shell settings: `source PATH/shell/ws.fish` or `source PATH/shell/ws.zsh`. Every script reads that file with `yq`.

## Schema

```yaml
projects:
  <id>:                       # short slug (app, frontend, api, ...)
    name: "human label"
    dir: "~/work/<id>"        # absolute or tilde path
    repo_url: "git@github.com:org/<id>.git"   # for sync-main + pr-watch
    pane_label: "ID-UPPER"    # tmux pane title
    branch_pattern: ""        # optional regex; empty = no auto-checkout
    service:                  # optional; omit for non-service projects
      pane: "<id>-service"
      start_cmd: "npm run dev"
      log: "~/work/<id>/storage/logs/dev.log"
    health:
      checks: [http, process] # check ids from health/checks.d/
      http_url: "http://<id>.local/up"

tmux:
  master_session: "dev-workspace"
  log_session: "dev-logs"
  layout:
    log_percent: 25
    primary_percent: 50
    secondary_percent: 25
    tertiary_percent: 30

ssh_workspace:
  session: "remote-shells"
  hosts: [test-host, poc-host]

github:
  pr_watch:
    enabled: true
    interval_seconds: 20
    include_repos: [org/<id>]
    events:
      pr_opened:           { enabled: true }
      pr_review_requested: { enabled: true }
      pr_merged:           { enabled: true }
      ci_failed:           { enabled: true }

health:
  retries:
    http_tries: 5
    http_sleep_seconds: 2
```

## Tmux master layout

Order in the YAML controls pane assignment:

```
┌────────────────────────────────────────────────────────┐
│             logs pane (log_percent of height)          │
│         tails each project's service.log               │
├────────────────────────┬───────────────────────────────┤
│ projects[0] PRIMARY    │ projects[1] SECONDARY         │
│   + repo-checks        │                               │
│   + branch_pattern     │                               │
│     auto-checkout      ├───────────────────────────────┤
│                        │ projects[2] TERTIARY          │
├────────────────────────┼───────────────────────────────┤
│ projects[3] BOTTOM_L   │ projects[4] BOTTOM_R          │
└────────────────────────┴───────────────────────────────┘

second window: "services" — one pane per project with service.start_cmd
```

Fewer than 5 projects → the layout collapses (only the panes that have a project assigned are created).

## Adding / removing a project

Adding:

```bash
$EDITOR home/.chezmoidata/projects.yaml   # in app-configs
# add a `<new-id>:` block under `projects:` with at minimum: name, dir, repo_url, pane_label
chezmoi apply         # re-renders ~/.config/projects/config.yaml
ws --force   # restart workspace
```

Removing:

```bash
$EDITOR home/.chezmoidata/projects.yaml
# delete the `<id>:` block
chezmoi apply
ws --force
```

The scripts have no hard-coded project ids — everything follows from the YAML.

## Health result contract

Each discovered check must exit successfully and emit at least one JSON object with a nonempty `name`, string `section` and `note`, and `status` equal to `ok`, `warn` or `fail`. Empty, malformed or invalid output, a nonzero check exit, or discovering no checks produces an explicit failure. JSON, quiet and pretty modes return 1 for failures and 0 for success or warnings. Warnings remain visible as `overall.status: warn`; they are not verified health.

For a project managed by a system service, set `projects.<id>.service.unit` to its exact unit, for example `example.service`. The process check then uses that identity without falling back to executable matching. An active unit establishes unit activity; application readiness still needs appropriate evidence. Without a configured unit, a matching executable produces `warn` because an unrelated project may use the same executable; no match produces `fail`. HTTP checks require an explicitly configured endpoint whose side effects have been reviewed.

The tests of this use mock services and temporary check directories.

## Writing a new health check

Each check is a self-contained 5–15 line script under
`health/checks.d/`:

```bash
#!/usr/bin/env bash
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=health/lib.sh
source "$SCRIPT_DIR/../lib.sh"

# Run for every project that lists "<check-id>" under health.checks
for id in $(proj_health_for_each_project disk-space); do
  dir="$(proj_expand_path "$(proj_field "$id" dir)")"
  PROJ_CHECK_NAME="${id}-disk"
  if [[ "$(df -P "$dir" | awk 'NR==2 {print $5}' | tr -d %)" -lt 90 ]]; then
    proj_emit ok "$id" "disk under 90%"
  else
    proj_emit fail "$id" "disk over 90%" "df -h $dir"
  fi
done
```

Add the check id (e.g. `disk-space`) under `health.checks` on any
project in your `projects.yaml` to enable it. No registry, no wiring.

## Anonymisation contract

The committed source tree contains zero real project names, ssh
hostnames, repo URLs, or owner identities. The only project-shaped
strings in code are:

- check ids in `health/checks.d/*.sh` (these are intentional category
  names — `http`, `process`, `tmux` — not project names)
- tmux session defaults (`dev-workspace`, `dev-logs`, `remote-shells`)
  which are overridable via `tmux.*` in your YAML

If you find a project name leaked into a tracked script, that is a bug; fix it
in the same bounded change or open a repository issue.

## Not ported

- VPN-specific DNS workarounds (tied to one corporate VPN)
- Site uptime checks and SSH-environment launchers with hard-coded host names
- Compatibility wrapper scripts

## Workspace launcher (`ws`)

`shell/ws.fish` and `shell/ws.zsh` hold the commands below. The scripts read `workspace/config.sh` (`WS_*`, overridable).
Project names are generic placeholders (`backend`, `web-frontend`, `integration`,
`ui-components`, `payments`); edit `workspace/config.sh` to match your checkouts.

| Alias | Script | Purpose |
|---|---|---|
| `ws` | `tmux/master.sh` | Open the tmux workspace, pull/check repos, start services, verify |
| `ws-restart` / `ws-stop` | `workspace/restart.sh` / `workspace/stop.sh` | Stop, refresh and reopen / stop only |
| `ws-verify` | `health/verify-workspace.sh` | Verify tmux, Herd, Redis, services, endpoints, logs |
| `ws-health` / `ws-health --once` | `health/dashboard.sh` | Live dashboard with sounds / one snapshot |
| `ws-fix` | `workspace/fix.sh` | Interactive fixer for failed health checks |
| `ws-stack` / `ws-stop-stack` | `workspace/stack/{start,stop}.sh` | Herd, Colima, Redis, backend dev server |
| `ws-frontend` / `ws-stop-frontend` | `workspace/frontend/{start,stop}.sh` | Frontend dev server (netlify dev) |
| `ws-frontend-restart` | `workspace/frontend/restart.sh` | Restart only the frontend pane |
| `ws-frontend-debug` | `workspace/frontend/debug.sh` | Standalone start/stop/status/logs |
| `ws-components-local` | `workspace/components-local.sh` | `apply`/`refresh`/`watch`/`rollback`/`status`, `--start-dev` |
| `ws-logs` / `ws-stop-logs` | `logging/watch/watch.sh` | Backend log watcher; npm output is captured continuously to `~/logs` |
| `log-workspace` | `logging/watch/run.sh` | lnav investigation workspace (see `logging/README.md`) |
| `log-errors` | `res log-errors` (restsift) | Error report over log files |

## Tests

`bash test.sh` runs all of them in about half a minute; `bash test.sh tests/lib.bats` runs one
file. They need bubblewrap, Bats, tmux, `yq`, `jq` and Python, and refuse to run
without the box that keeps them away from your computer. Not tried on macOS: bubblewrap is
for Linux only.

## Licence

Apache License 2.0, see [LICENSE](LICENSE).
