---
name: git-worktree-add
description: Create and execute safe git worktree add workflows with branch/path prechecks and fast command generation. Use when the user asks to add/create a Git worktree, open a parallel checkout for another branch, or mentions phrases like "worktree add", "添加工作树", "新建工作树", or "并行分支开发目录".
---

# Git Worktree Add

Use this skill to add worktrees quickly with consistent checks and predictable command output.

## Workflow

1. Collect inputs:
- `repo`: git repository path (default to current working directory)
- `branch`: target branch name (required)
- `worktree`: destination path (optional; auto-generate when omitted)
- `base`: base ref for new branch creation (optional; default `HEAD`)

2. Resolve the helper script path:
```bash
SKILL_ROOT="${CODEX_HOME:-$HOME/.codex}/skills/git-worktree-add"
```

3. Run the helper script first:
```bash
"${SKILL_ROOT}/scripts/worktree_add.sh" --repo "<repo>" --branch "<branch>" [--worktree "<path>"] [--base "<ref>"]
```

4. Verify immediately:
```bash
git -C "<repo>" worktree list
```

## Script Behavior

- Use mode `auto` by default:
- If branch exists, attach that branch to the new worktree.
- If branch does not exist, create it from `base`.
- Enforce full branch naming for screen size tokens:
  - Use `5inch`/`7inch`, not `5inc`/`7inc`.
  - Example: `lvju/5inc` will be rejected with a hint to use `lvju/5inch`.
- Default auto path:
  - Branch with `/`: `<repo_parent>/<full_branch_prefix_path>/<repo_name>-<full_branch_safe>`
  - Branch without `/`: `<repo_parent>/<repo_name>-<branch_safe>`
  - Example: `lvju/5inch` => `/path/to/lvju/repo-lvju-5inch`
- Auto-create the parent directory for the target worktree path.
- Reject branch creation when branch is already checked out in another worktree.
- Reject operation when target path already exists.
- Print final `git worktree add` command before executing.

## Quick Patterns

Create a new branch from `origin/main` with auto-generated worktree path:
```bash
SKILL_ROOT="${CODEX_HOME:-$HOME/.codex}/skills/git-worktree-add"
"${SKILL_ROOT}/scripts/worktree_add.sh" --repo "/path/to/repo" --branch "feat/demo" --base "origin/main"
# auto path => /path/to/feat/repo-feat-demo
# nested branch example: evb/yiyuan/5inch => /path/to/evb/yiyuan/repo-evb-yiyuan-5inch
```

Attach an existing branch to a fixed path:
```bash
SKILL_ROOT="${CODEX_HOME:-$HOME/.codex}/skills/git-worktree-add"
"${SKILL_ROOT}/scripts/worktree_add.sh" --repo "/path/to/repo" --branch "hotfix/bug-1" --worktree "/path/to/repo-hotfix-bug-1" --existing
```

Preview command without execution:
```bash
SKILL_ROOT="${CODEX_HOME:-$HOME/.codex}/skills/git-worktree-add"
"${SKILL_ROOT}/scripts/worktree_add.sh" --repo "/path/to/repo" --branch "feat/demo" --dry-run
```

## Troubleshooting

- If branch is already checked out, choose a different branch or remove the old worktree first.
- If path already exists, choose a new path or clean the old directory.
- If repo check fails, point `--repo` to a valid git repository root.
- If the script reports `5inc/7inc`, rename to `5inch/7inch` and retry.
