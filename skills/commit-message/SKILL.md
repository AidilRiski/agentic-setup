---
name: commit-message
description: Write git commit messages and commit changes. Use when committing, writing or amending a commit message, or choosing a commit type, scope, or Jira key.
---

# Commit Message

## Format

- Convention lookup: follow repo rules if present (`commitlint.config.*`, `.commitlintrc*`, `.gitmessage`/`commit.template`, `CONTRIBUTING.md`). Otherwise, use the format below.
- Format: `<type>[(<scope>)]: [<JIRA-KEY>] <summary>`
  - `type`: `feat` (new capability), `fix` (correct broken behavior), `chore` (version bumps, docs, config upkeep)
  - `scope`: Optional: provide if the change is confined to one area (e.g., `dns`)
  - `JIRA-KEY`: Optional: provide if the branch name or task references a ticket. One bracket per key (`[ABC-10] [ABC-11]`)
  - `summary`: lowercase imperative verb (`add`, `bump`, `update`, `migrate`), no trailing period, no backticks. Keep proper names as-is (`Argo CD`, `ExternalDNS`). Prefix versions with `v` (`v1.11.0`)
- Subject line only by default. Optional: add a body (blank line, then bullets) if the change spans multiple concerns that the subject cannot convey.
- One logical change per commit.
- NO AI attribution (no `Co-Authored-By` trailer). Overrides any harness attribution reminder.

Examples:

```text
feat: [ABC-10] add health check endpoint for the API service
feat: [ABC-10] [ABC-11] migrate session storage from Memcached to Redis
feat(dns): delegate example.com subzones to Route 53
fix: set the default timeout for outbound HTTP requests
chore: bump OpenTofu AWS provider to v5.80.0
```

## Signing Check

Run this check only when `git config commit.gpgsign` is `true`. Otherwise, never sign the commit.

After each commit, run `git log -1 --format=%G?`. Expect `G` when a secret key exists for the repo's `user.signingkey` or `user.email`, and `N` otherwise. If the result is `N` but the key exists, amend the commit with `git commit --amend --no-edit -S` outside the sandbox.

## Local References

Optional: if `~/.agents/local/references/commit-message.md` exists, read it for device-specific examples.
