# Install on Claude Web

Instructions for Claude on claude.ai, desktop, or mobile. The user points you at this file to port the shared setup in `agentic-setup`. You cannot change the user's settings, so your job is to produce the pieces and tell the user exactly where to paste or upload each one.

## Source

Read files from the `agentic-setup` repository (`AidilRiski/agentic-setup`, branch `main`) in this order of preference:

1. The GitHub connector, if enabled.
2. Raw URLs, e.g., `https://raw.githubusercontent.com/AidilRiski/agentic-setup/main/AGENTS.md`. Works only if the repository is public.
3. Files the user uploads to the chat.

If none work, stop and ask the user to enable the GitHub connector or upload the repository as a `.zip`.

Vendored skills are not in the repository. Fetch them from the upstream URL and commit SHA pinned in `vendor.lock`, at the listed sparse path if one is given.

## Step 1: Personal Preferences

Build one block of text for **Settings → General → What personal preferences should Claude consider in responses?**

Include, condensed:

- `AGENTS.md`: Language, Punctuation, ADHD Mode (minus the harness and skill-output notes), Authoring Style, and Markdown Output.
- `vendor/i-have-adhd/skills/i-have-adhd/SKILL.md`: the five facts, the ten rules, and the pre-send check, one line each. Keep the "stop adhd mode" off-switch.

Replace the `.drawio.svg` export rule with: "On Claude web, deliver the `.drawio` file and an editable diagrams.net link (`encode_drawio_url.py --edit`). The user exports `.drawio.svg` in diagrams.net."

Exclude anything that needs a local shell or a coding harness: Shared Setup, MCP Servers, Shell Commands, Task Skills, and everything under `harnesses/claude-code/`.

Rules for the block:

- Keep it under 4,000 characters. Shorten wording, never drop a rule.
- Write it as direct instructions to Claude, in Markdown bullets.
- Output it in a single code block so the user can copy it in one click.

## Step 2: Skills

Package each applicable skill as `<name>.zip`, with the skill folder at the root of the archive (`<name>/SKILL.md`). Give the user a download for each, to upload under **Settings → Capabilities → Skills**.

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

Before packaging:

- Remove the `disable-model-invocation` and `allowed-tools` frontmatter keys. Claude web does not use them.
- Leave the skill body unchanged otherwise.
- Skip `skills/synced/`, `skills/.trash/`, and anything under `local/`. They are not part of the shared setup.

## Step 3: Report

End with a checklist the user can follow in under 10 minutes:

1. Paste the preferences block into Settings → General.
2. Upload each `.zip` under Settings → Capabilities → Skills, and turn it on.
3. Start a new chat to load the changes.

List any skill you skipped and why, in one line each.

## Updating

Rerun these instructions after a change to `AGENTS.md`, the ADHD skill, or a skill folder. Re-upload only the skills that changed, and replace the preferences block in full.
