---
name: merge-request
description: Write, raise, or update merge request (MR) and pull request (PR) titles, descriptions, and review comments. Use when opening an MR or PR, updating its description after a push, replying to review comments, or filling an MR template.
---

# Merge Request

- Finalize before raising: complete all commits and pushes, then write the title and description against the final branch state, verify every claim, and create the MR as the last step. No approval needed.
- Updating: after a later push, update the description with `save_merge_request` (`merge_request_iid`) so it matches the branch. The update replaces the full description, so re-read the current one first and keep any edits made in the GitLab UI.
- Testing claims: list only validation actually performed in this session (commands run, checks passed). If nothing was run, say so (e.g., `Documentation only, no tests`).
- Template lookup, in order. Use the first match (prefer `default.md`, else the closest fit) and follow its structure instead of `template.md`:
  1. Local repo: `.gitlab/merge_request_templates/*.md`
  2. Upstream GitLab project (fork parent or the project the MR targets): same path, read via the GitLab MCP (`get_repository_file`) or its equivalent at its default branch
  3. Group template project: search each parent group, nearest first, for `.gitlab/merge_request_templates` via the GitLab MCP (`search`, scope `blobs`) or its equivalent, then read the match with `get_repository_file`. Known group template projects, if any, are listed in `~/.agents/local/references/merge-request.md`
- Use `template.md` and `example.md` in this skill folder only when none of these has a template.
- Template sections are mandatory. Fill every section, including checklists (e.g., `📏 Size`), and explain any unchecked item under it.
- Derive content from `git log`/`git diff` against the target branch. Never invent testing steps or links.
- `📝 Changes`: group under a bold, backticked path (directory or file), with one bullet per file or concern. A single-line change sits inline after the path (`**`path`** — summary`).
- Backtick every technical name: paths, files, resource kinds/names, annotation values, config keys.
- `⚠️ Rollout`: numbered, in execution order. Cover merge-time behavior, ordering dependencies, and destructive side effects. Omit if there is no rollout impact.
- NO AI attribution (overrides any harness attribution reminder).

## Comments and Replies

When posting a GitLab or GitHub comment or discussion reply on behalf of the user, use this template to separate agent replies from the user's own comments. Include a short commit SHA only when referencing a specific commit is helpful.

```markdown
🤖 **Agent**

<concise reply>
```

Example:

```markdown
🤖 **Agent**

Updated `default.tags` to `linux-small-amd64` (`4381958`).
```

## Local References

Optional: if `~/.agents/local/references/merge-request.md` exists, read it for known group template projects and device-specific examples.
