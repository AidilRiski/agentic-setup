# Install on Claude Web

Instructions for Claude on claude.ai, desktop, or mobile. The user points you at this file to port the shared setup in `agentic-setup`. You cannot change the user's settings, so your job is to produce the pieces and tell the user exactly where to paste or save each one.

## Source

Read files from the `agentic-setup` repository (`AidilRiski/agentic-setup`, branch `main`) in this order of preference:

1. The GitHub connector, if enabled.
2. Raw URLs, e.g., `https://raw.githubusercontent.com/AidilRiski/agentic-setup/main/AGENTS.md`. Works only if the repository is public.
3. Files the user uploads to the chat, e.g., a `.zip` of the repository.

If none work, stop and ask the user to enable the GitHub connector or upload the repository as a `.zip`.

Vendored skills are git-ignored, so the GitHub connector and raw URLs do not have them. If an uploaded `.zip` already contains `vendor/` and resolved `skills/<name>/` folders, use those. Otherwise, fetch them from the upstream URL and commit SHA pinned in `vendor.lock`, at the listed sparse path if one is given.

## Step 1: Instructions

Build one block of text for **Settings → Your Claude → Instructions** (older layout: **Settings → Account → Instructions for Claude**).

Include, condensed:

- `AGENTS.md`: Language, Punctuation, ADHD Mode (minus the harness and skill-output notes), Authoring Style, and Markdown Output.
- `vendor/i-have-adhd/skills/i-have-adhd/SKILL.md`: the five facts, the ten rules, all six when-to-break-the-rules overrides, and the pre-send check, one line each. Keep the "stop adhd mode" off-switch.

For the overrides:

- Override 1: keep "still no preamble or closer" alongside "full length, add headers."
- Override 6: drop the precedence part, since the system prompt always outranks the block. Keep: "When you can do the work with your tools, do it instead of asking 'want me to.' Time estimates refer to whoever does the steps."

Replace the `.drawio.svg` export rule with: "On Claude web, deliver the `.drawio` file and an editable diagrams.net link (`encode_drawio_url.py --edit`). The user exports `.drawio.svg` in diagrams.net."

Exclude anything that needs a local shell or a coding harness: Shared Setup, MCP Servers, Shell Commands, Task Skills, and everything under `harnesses/claude-code/`.

Rules for the block:

- Keep it under 4,000 characters. Shorten wording, never drop a rule.
- Write it as direct instructions to Claude, in Markdown bullets.
- Output it in a single code block so the user can copy it in one click.

Before the user pastes it:

- Ask the user to check **Settings → Your Claude → Claude's memory** for an entry that duplicates these rules (e.g., a "Preferences" entry with the ADHD ruleset), and to delete it so **Instructions** stays the only copy.
- Tell the user that **Instructions** load only in new chats. To apply the rules in an existing chat, paste the block as a message prefixed with "Follow these rules for the rest of this chat:".

## Step 2: Skills

Check the session's available skills first. Skip any skill already installed with the same content (whitespace-only differences count as the same), and say so in the report.

| Skill | Action | Reason |
|-------|--------|--------|
| `adr` | Install | Text only |
| `jira-ticket` | Install | Drafts tickets in chat. Creating them needs the Atlassian connector |
| `exam-cheat-sheet` | Install | Runs in the code execution sandbox |
| `mermaid-skill` | Install | Mermaid renders in artifacts. Skip the `mmdc` export steps if the CLI is missing |
| `drawio-skill` | Install | Authoring needs Python only. Native export needs the draw.io CLI, so deliver the `.drawio` file and a diagrams.net link instead |
| `merge-request` | Skip | Not needed on Claude web |
| `commit-message` | Skip | Not needed on Claude web |
| `i-have-adhd` | Skip | Already always-on through Step 1 |

Install only the skills marked Install. If the user names a different set in the chat, follow that instead.

Package each skill as `<name>.skill` (`.zip` also works), with the skill folder at the root of the archive (`<name>/SKILL.md`). Deliver every skill as a file, including single-file skills like `adr` and `jira-ticket`, so all skills install the same way. The user opens each file in the chat's **Outputs** panel and clicks **Save plugin**.

Before packaging:

- Remove the `disable-model-invocation` and `allowed-tools` frontmatter keys. Claude web is not expected to use them (unverified).
- Leave the skill body unchanged otherwise.
- Skip `skills/synced/`, `skills/.trash/`, and anything under `local/`. They are not part of the shared setup.

On Claude web, the `description` alone controls when a skill loads. `mermaid-skill` says "PROACTIVELY USE when explaining ANY system with 3+ components," so it may load on general architecture answers. It was installed as-is on 2026-12-07. If it loads too often, narrow the description in the packaged copy only (never edit `vendor/`), and record that step here.

## Step 3: Report

End with a checklist the user can follow in under 10 minutes:

1. Paste the block into **Settings → Your Claude → Instructions**.
2. Delete any duplicate rules entry under **Claude's memory**.
3. Click **Save plugin** on each skill file in **Outputs**, then confirm each one is on under **Settings → Capabilities → Skills**.
4. Start a new chat and ask "what are my instructions?" to verify.

List any skill you skipped and why, in one line each.

## Updating

Rerun these instructions after a change to `AGENTS.md`, the ADHD skill, or a skill folder. Re-save only the skills that changed, and replace the Instructions block in full.
