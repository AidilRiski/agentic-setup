---
name: jira-ticket
description: Draft, create, or edit Jira tickets (stories, spikes, tasks). Use when writing a ticket summary or description, adding action items or checkboxes, or setting ticket fields.
---

# Jira Ticket

## Format

- Draft first: show the summary, fields, and description in chat. Create the ticket only after the user confirms.
- Issue type: `Story` by default.
- Spikes: add the `spike` label. Do not prefix the summary with `[Spike]`.
- Summary: outcome statement (`<subject> should <outcome>`), no trailing period.
- Description, in order:
  1. Intro paragraph (1 to 3 sentences): current state, the change, and why.
  2. `#### Action Items`: checkboxes (see Checkboxes), one bounded action per item, written as an imperative sentence ending with a period. For multi-environment work, add one parent item per environment with nested steps.
  3. `#### References`: ordered list of links (repos, runbooks, advisories, related tickets).
- Backtick technical names (ADF `code` mark).
- Testing or verification items: list only checks that will actually be run. Never invent links.

## Checkboxes

Jira's markdown format escapes `[]` and `[ ]` to `\[\]` / `\[ \]`, breaking checkbox rendering. When creating/editing Jira tickets that need checkboxes, always use `contentFormat: "adf"` with `taskList`/`taskItem` nodes (`state: "TODO"`) instead of markdown checkbox syntax.

## Local References

Optional: if `~/.agents/local/references/jira-ticket.md` exists, read it for project, board, component, and field IDs.
