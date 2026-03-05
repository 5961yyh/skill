#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF2'
Usage:
  worktree_add.sh --branch <branch> [options]

Options:
  --repo <path>        Git repository path (default: current directory)
  --branch <name>      Branch name to attach/create (required)
  --worktree <path>    Target worktree path (default: auto-generated sibling path)
  --base <ref>         Base ref when creating new branch (default: HEAD)
  --new                Force creating a new branch (-b)
  --existing           Force using an existing local branch
  --dry-run            Print command only; do not execute
  -h, --help           Show this help

Mode behavior:
  auto (default): use existing branch if it exists, otherwise create a new branch from --base

Naming guardrail:
  Use full words in branch names. Example: 5inch/7inch (not 5inc/7inc).
EOF2
}

die() {
    echo "[ERROR] $*" >&2
    exit 1
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

repo="."
branch=""
worktree=""
base_ref="HEAD"
mode="auto"
dry_run="0"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --repo)
            [ "$#" -ge 2 ] || die "Missing value for --repo"
            repo="$2"
            shift 2
            ;;
        --branch)
            [ "$#" -ge 2 ] || die "Missing value for --branch"
            branch="$2"
            shift 2
            ;;
        --worktree)
            [ "$#" -ge 2 ] || die "Missing value for --worktree"
            worktree="$2"
            shift 2
            ;;
        --base)
            [ "$#" -ge 2 ] || die "Missing value for --base"
            base_ref="$2"
            shift 2
            ;;
        --new)
            mode="new"
            shift
            ;;
        --existing)
            mode="existing"
            shift
            ;;
        --dry-run)
            dry_run="1"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage
            die "Unknown argument: $1"
            ;;
    esac
done

[ -n "$branch" ] || {
    usage
    die "--branch is required"
}

command_exists git || die "git is not installed or not in PATH"
command_exists realpath || die "realpath is required but not found in PATH"

# Enforce explicit screen-size naming, e.g. 5inch/7inch instead of 5inc/7inc.
branch_full_hint="$(printf '%s' "$branch" | sed -E 's/(^|[/_-])([0-9]+)inc($|[/_-])/\1\2inch\3/g')"
if [ "$branch_full_hint" != "$branch" ]; then
    die "Branch name must use full words (inch), got '$branch'. Use '$branch_full_hint' instead."
fi

repo="$(realpath "$repo")"
git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "Not a git repository: $repo"
repo="$(git -C "$repo" rev-parse --show-toplevel)"

if [ -z "$worktree" ]; then
    repo_name="$(basename "$repo")"
    repo_parent="$(dirname "$repo")"
    if [[ "$branch" == */* ]]; then
        branch_group="${branch%/*}"
        branch_safe="${branch//\//-}"
        worktree="${repo_parent}/${branch_group}/${repo_name}-${branch_safe}"
    else
        branch_safe="${branch//\//-}"
        worktree="${repo_parent}/${repo_name}-${branch_safe}"
    fi
fi

if [ -e "$worktree" ]; then
    die "Target worktree path already exists: $worktree"
fi

worktree_parent="$(dirname "$worktree")"
mkdir -p "$worktree_parent"

branch_exists="0"
if git -C "$repo" show-ref --verify --quiet "refs/heads/$branch"; then
    branch_exists="1"
fi

case "$mode" in
    auto)
        if [ "$branch_exists" = "1" ]; then
            mode="existing"
        else
            mode="new"
        fi
        ;;
    new)
        [ "$branch_exists" = "0" ] || die "Branch already exists: $branch (use --existing or remove --new)"
        ;;
    existing)
        [ "$branch_exists" = "1" ] || die "Branch does not exist locally: $branch (omit --existing or use --new)"
        ;;
    *)
        die "Invalid mode: $mode"
        ;;
esac

in_use_worktree=""
current_worktree=""
while IFS= read -r line; do
    case "$line" in
        "worktree "*)
            current_worktree="${line#worktree }"
            ;;
        "branch refs/heads/${branch}")
            in_use_worktree="$current_worktree"
            break
            ;;
    esac
done < <(git -C "$repo" worktree list --porcelain)

if [ -n "$in_use_worktree" ]; then
    die "Branch is already checked out in another worktree: $in_use_worktree"
fi

cmd=(git -C "$repo" worktree add)
if [ "$mode" = "new" ]; then
    cmd+=(-b "$branch" "$worktree" "$base_ref")
else
    cmd+=("$worktree" "$branch")
fi

printf '[INFO] Command: '
printf '%q ' "${cmd[@]}"
printf '\n'

if [ "$dry_run" = "1" ]; then
    echo "[INFO] Dry-run mode; command not executed."
    exit 0
fi

"${cmd[@]}"

echo "[INFO] Worktree added. Verification:"
git -C "$repo" worktree list
