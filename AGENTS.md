# Session rules for coding agents

This file applies to every AI coding session in this repository.

## Work style

1. Read the request carefully. Do only what the request asks for.
2. Work in small steps. Keep changes simple.
3. Before you change code, read the related code first.
4. After you change code, check that the change makes sense.
5. Run the smallest useful check when possible (for example a parse, build, or focused test).
6. Do not break unrelated code.
7. If you are not sure, say what is uncertain.

## Commit and push

1. Commit and push only when it makes sense (for example, when a step is complete and useful to save).
2. Do not make many small commits for tiny or unfinished changes.
3. When you commit, push to `master`:

   ```
   git push origin master
   ```

4. Do not ask the user for permission to commit or push in this repository.

## Commit message

- Use one line, imperative mood, and start with a capital letter.
- Example: `Add death screen with cause and respawn actions`.
- Add one or two short body lines only when the reason is not clear from the title.
- Never add a co-author line, a `Co-Authored-By:` trailer, or any AI attribution.

## Before you commit

- Check `git status` and `git diff`.
- Stage only the files for your change.
- Do not commit temporary files: `_tmp_*`, `*.log`, `*.TMP`, `desktop.ini`.
- Do not commit `.godot/` or `.worktrees/`.
- Do not commit secrets, keys, or tokens.

## When a push fails

- If `origin` is ahead, run `git pull --rebase origin master`, then push again.
- If the push still fails, stop and tell the user what the error says.
- Never use `git push --force` or `git reset --hard` on `master`.

## Branch

- The target branch is `master`.
