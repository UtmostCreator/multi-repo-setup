# Dev workspace launcher commands (ws, ws-restart, ws-verify, ...).
# See ws.zsh for what each one does. Keep the two lists equal; tests/shell.bats checks it.
set -g WS_PROJECTS_DIR (path resolve (status dirname)/..)

function ws
    bash "$WS_PROJECTS_DIR/tmux/master.sh" $argv
end

function ws-restart
    bash "$WS_PROJECTS_DIR/workspace/restart.sh" $argv
end

function ws-stop
    bash "$WS_PROJECTS_DIR/workspace/stop.sh" $argv
end

function ws-verify
    bash "$WS_PROJECTS_DIR/health/verify-workspace.sh" $argv
end

function ws-logs
    bash "$WS_PROJECTS_DIR/logging/watch/watch.sh" $argv
end

function ws-stop-logs
    bash "$WS_PROJECTS_DIR/logging/watch/stop-watch.sh" $argv
end

function ws-stack
    bash "$WS_PROJECTS_DIR/workspace/stack/start.sh" $argv
end

function ws-stop-stack
    bash "$WS_PROJECTS_DIR/workspace/stack/stop.sh" $argv
end

function ws-frontend
    bash "$WS_PROJECTS_DIR/workspace/frontend/start.sh" $argv
end

function ws-stop-frontend
    bash "$WS_PROJECTS_DIR/workspace/frontend/stop.sh" $argv
end

function ws-frontend-restart
    bash "$WS_PROJECTS_DIR/workspace/frontend/restart.sh" $argv
end

function ws-frontend-debug
    bash "$WS_PROJECTS_DIR/workspace/frontend/debug.sh" $argv
end

function ws-components-local
    bash "$WS_PROJECTS_DIR/workspace/components-local.sh" $argv
end

function ws-fix
    bash "$WS_PROJECTS_DIR/workspace/fix.sh" $argv
end

function log-workspace
    bash "$WS_PROJECTS_DIR/logging/watch/run.sh" $argv
end

# log-errors lives in restsift now (the PHP copy here was retired).
function log-errors
    if not command -q res
        echo "log-errors: needs restsift (res log-errors); install restsift" >&2
        return 127
    end
    res log-errors $argv
end

function kill-logs
    bash "$WS_PROJECTS_DIR/logging/kill-logs.sh" $argv
end

function ws-health
    bash "$WS_PROJECTS_DIR/health/dashboard.sh" $argv
end
