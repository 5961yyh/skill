#!/usr/bin/env bash
set -euo pipefail

SKILLS_DIR="${CODEX_HOME:-$HOME/.codex}/skills"
REMOTE_NAME_DEFAULT="origin"

usage() {
    cat <<'USAGE'
Usage:
  sync_skills.sh setup <remote_url> [remote_name]
  sync_skills.sh push [commit_message] [remote_name]
  sync_skills.sh pull [remote_name]
  sync_skills.sh status
  sync_skills.sh help

Examples:
  sync_skills.sh setup git@github.com:you/codex-skills.git
  sync_skills.sh push "update git-worktree-add"
  sync_skills.sh pull
USAGE
}

die() {
    echo "[ERROR] $*" >&2
    exit 1
}

require_git() {
    command -v git >/dev/null 2>&1 || die "git not found in PATH"
}

is_git_repo() {
    git -C "$SKILLS_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1
}

ensure_skills_dir() {
    [ -d "$SKILLS_DIR" ] || die "skills dir not found: $SKILLS_DIR"
}

ensure_repo() {
    ensure_skills_dir
    if ! is_git_repo; then
        echo "[INFO] Initializing git repo in $SKILLS_DIR"
        git -C "$SKILLS_DIR" init
        # Keep a predictable default branch name.
        git -C "$SKILLS_DIR" checkout -B main >/dev/null 2>&1 || true
    fi
}

ensure_branch() {
    local branch
    branch="$(git -C "$SKILLS_DIR" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
    if [ -z "$branch" ]; then
        branch="main"
        git -C "$SKILLS_DIR" checkout -B "$branch" >/dev/null 2>&1 || true
    fi
    printf '%s\n' "$branch"
}

ensure_remote() {
    local remote_name="$1"
    git -C "$SKILLS_DIR" remote get-url "$remote_name" >/dev/null 2>&1 || \
        die "remote '$remote_name' is not configured; run: sync_skills.sh setup <remote_url> [$remote_name]"
}

has_local_changes() {
    if ! git -C "$SKILLS_DIR" diff --quiet; then
        return 0
    fi
    if ! git -C "$SKILLS_DIR" diff --cached --quiet; then
        return 0
    fi
    return 1
}

cmd_setup() {
    local remote_url="$1"
    local remote_name="${2:-$REMOTE_NAME_DEFAULT}"

    [ -n "$remote_url" ] || die "remote_url is required"
    ensure_repo

    if git -C "$SKILLS_DIR" remote get-url "$remote_name" >/dev/null 2>&1; then
        git -C "$SKILLS_DIR" remote set-url "$remote_name" "$remote_url"
        echo "[INFO] Updated remote '$remote_name' => $remote_url"
    else
        git -C "$SKILLS_DIR" remote add "$remote_name" "$remote_url"
        echo "[INFO] Added remote '$remote_name' => $remote_url"
    fi

    git -C "$SKILLS_DIR" remote -v
}

cmd_status() {
    ensure_skills_dir

    echo "[INFO] SKILLS_DIR=$SKILLS_DIR"
    if ! is_git_repo; then
        echo "[INFO] Not a git repository yet. Run setup first."
        return 0
    fi

    git -C "$SKILLS_DIR" status -sb
    git -C "$SKILLS_DIR" remote -v || true
}

cmd_push() {
    local commit_message="${1:-sync skills: $(date '+%Y-%m-%d %H:%M:%S')}"
    local remote_name="${2:-$REMOTE_NAME_DEFAULT}"
    local branch

    ensure_repo
    ensure_remote "$remote_name"
    branch="$(ensure_branch)"

    git -C "$SKILLS_DIR" add -A

    if ! git -C "$SKILLS_DIR" diff --cached --quiet; then
        git -C "$SKILLS_DIR" commit -m "$commit_message"
    else
        echo "[INFO] No changes to commit."
    fi

    if git -C "$SKILLS_DIR" rev-parse --abbrev-ref --symbolic-full-name "@{u}" >/dev/null 2>&1; then
        git -C "$SKILLS_DIR" push
    else
        git -C "$SKILLS_DIR" push -u "$remote_name" "$branch"
    fi
}

cmd_pull() {
    local remote_name="${1:-$REMOTE_NAME_DEFAULT}"
    local branch

    ensure_repo
    ensure_remote "$remote_name"
    branch="$(ensure_branch)"

    if has_local_changes; then
        die "local changes detected in $SKILLS_DIR; commit/stash before pull"
    fi

    git -C "$SKILLS_DIR" fetch "$remote_name"

    if git -C "$SKILLS_DIR" show-ref --verify --quiet "refs/remotes/${remote_name}/${branch}"; then
        git -C "$SKILLS_DIR" pull --rebase "$remote_name" "$branch"
    else
        echo "[WARN] Remote branch '${remote_name}/${branch}' not found; nothing to pull."
    fi
}

main() {
    require_git

    local cmd="${1:-help}"
    case "$cmd" in
        setup)
            [ "$#" -ge 2 ] || die "Usage: sync_skills.sh setup <remote_url> [remote_name]"
            cmd_setup "$2" "${3:-$REMOTE_NAME_DEFAULT}"
            ;;
        push)
            cmd_push "${2:-}" "${3:-$REMOTE_NAME_DEFAULT}"
            ;;
        pull)
            cmd_pull "${2:-$REMOTE_NAME_DEFAULT}"
            ;;
        status)
            cmd_status
            ;;
        help|-h|--help)
            usage
            ;;
        *)
            usage
            die "Unknown command: $cmd"
            ;;
    esac
}

main "$@"
