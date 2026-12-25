# Session rules for coding agents

This file applies to every AI coding session in this repository.

## Commit and push to master

1. Work in small steps.
2. Commit and push only when it makes sense (for example, when a step is complete and useful to save).
3. When you commit, push to `master`:

   ```
   git push origin master
   ```

4. Do not make many small commits for tiny or unfinished changes.
5. Do not ask the user for permission to commit or push in this repository.

## Commit message

Use the same style as the history:

- One line, imperative mood, starts with a capital letter.
- Example: `Add death screen with cause and respawn actions`.
- One or two short sentences in the body only when the reason is not clear from the title.
- Never add a co-author line, a `Co-Authored-By:` trailer, or any AI attribution.

## Before you commit

- Check `git status` and `git diff` to see what you are about to commit.
- Stage only the files of your change.
- Do not commit temporary files: `_tmp_*`, `*.log`, `*.TMP`, `desktop.ini`.
- Do not commit `.godot/` or `.worktrees/` (already in `.gitignore`).
- Do not commit secrets, keys or tokens.
- If the project has a check (build, parse, test), run the smallest one that covers the change first.

## When a push fails

- If `origin` is ahead, run `git pull --rebase origin master`, then push again.
- If the push still fails, stop and tell the user what the error says.
- Never use `git push --force` or `git reset --hard` on `master`.

## Branches

- The target branch is `master`.
