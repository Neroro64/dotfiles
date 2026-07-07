---
name: gitlab-mr
description: Create GitLab merge requests safely from the current repository. Use this skill whenever the user asks to create, open, publish, or prepare a GitLab MR/merge request, says "create a MR", "open a merge request", "make a GitLab MR", or wants the current branch pushed for review. Prefer this skill even for short requests, because MR creation requires protecting unrelated local changes, choosing the right target branch, checking for existing MRs, pushing, and returning the MR URL.
---

# GitLab MR Creator

Create a GitLab merge request from the current branch without disturbing unrelated user work.

## Outcome

Return the created or existing MR URL, source branch, target branch, and any local changes intentionally left untouched.

## Safety principles

- Treat unexpected local changes as user work. Do not revert, stash, format, stage, or commit files that are unrelated to the requested MR.
- If this session produced changes for the MR, stage only those intended files and commit them before creating the MR.
- If uncommitted changes exist and you cannot confidently tell they belong to this MR, leave them untouched and report them after the MR is created from committed work.
- Do not create an MR from a branch with no committed changes relative to the target branch. Stop before pushing or calling GitLab, report that there are no commits ahead of the target, and give the safe next step.
- Prefer an existing MR for the same source branch over creating a duplicate.

## Workflow

### 1. Discover the repository state

Inspect, at minimum:

```bash
git status --short --branch
git branch --show-current
git remote -v
git remote show origin
git log --oneline --decorate <target>..HEAD
```

If `git log <target>..HEAD` is empty, do not push and do not call GitLab. Creating an MR with no committed diff wastes reviewer time and can mislead the user into thinking work was published.

Use the project default branch as the target when it is clear from `git remote show origin` or local project conventions. In many repositories this is `dev` or `main`. If multiple plausible target branches exist and the user did not imply one, ask before creating the MR.

### 2. Protect local changes

Classify current changes before staging or committing:

- Intended MR changes from this session: stage and commit them with a concise, conventional message.
- Unrelated or pre-existing changes: leave them untouched, unstaged, and uncommitted.
- Ambiguous changes: ask before staging them.

When committing, run the relevant verification first if it has not already been run for the changed files. Keep verification results for your final response or notes, but do not add a verification section to the MR description.

### 3. Check for an existing MR

Use the best available GitLab interface. Prefer dedicated tools if available; otherwise use `glab` when installed.

```bash
glab mr list --source-branch <branch> --output json
```

If an open MR already exists for the branch, return that MR URL instead of creating another one. If the command syntax differs by `glab` version, read `glab mr list --help` and adapt.

### 4. Push the branch

Push the current branch and set upstream if needed:

```bash
git push -u origin <branch>
```

If push fails because the branch diverged from remote, inspect before acting. Do not force-push unless the user explicitly asked for it and you have verified it will not overwrite others' work.

### 5. Create the MR

Use a clear title that describes the user-visible change, not the implementation detail alone.

Use a short description focused on what changed and why. Do not include a `## Verification` section in the MR description.

```markdown
## Summary
- <what changed>
- <why it matters>
```

Create the MR with `glab` when available:

```bash
glab mr create \
  --source-branch <branch> \
  --target-branch <target> \
  --title "<title>" \
  --description "<description>" \
  --yes
```

If `glab` is unavailable, use the repository's GitLab web URL after pushing, or a GitLab API/tool if one is available. Do not fabricate an MR URL; only return URLs observed from a tool or GitLab response.

### 6. Final response

Keep the final response short:

```text
Created MR:
<url>

Source: <branch>
Target: <target>

Left untouched:
- <file or "None">
```

If an existing MR was reused, say `Existing MR:` instead of `Created MR:`.

If no MR was created because the branch has no commits ahead of the target, say so explicitly:

```text
No MR created.

Source: <branch>
Target: <target>

Reason: this branch has no commits ahead of <target>, so there is no diff to review.

Not run:
- git push (I did not push)
- GitLab MR creation (I did not call GitLab)

Next step: commit the intended changes, or tell me the correct target branch if <target> is wrong.
```

## Common failure modes

- `glab mr create --state` is not valid for some versions; read help when a flag fails.
- `git branch -vv` output may be customized by aliases. Use `git for-each-ref` if upstream details are unclear.
- Local uncommitted files shown by `git status` after pushing are not necessarily part of the MR. Mention them rather than cleaning them up.
- A branch can share a name with a local target branch. Always specify `--source-branch` and `--target-branch` explicitly.
