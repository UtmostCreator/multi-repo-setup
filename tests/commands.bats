#!/usr/bin/env bats
# app-configs calls these files by name, from its shell commands and mise tasks. When you
# rename one, change home/dot_ws.zsh.tmpl, ws.fish.tmpl and mise.toml there too.

@test "every script that the ws commands and the projects tasks of app-configs start is here" {
    local file
    for file in tmux/{master,ssh}.sh workspace/{restart,stop,fix,components-local}.sh workspace/stack/{start,stop}.sh \
        workspace/frontend/{start,stop,restart,debug}.sh health/{verify-workspace,dashboard,run}.sh \
        logging/kill-logs.sh logging/watch/{watch,stop-watch,run}.sh repo-checks.sh github/{sync-main,pr-watch}.sh; do
        [ -f "$BATS_TEST_DIRNAME/../$file" ] || { echo "missing: $file"; return 1; }
    done
}
