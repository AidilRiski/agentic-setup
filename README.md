# Agentic Setup

Harness-agnostic rules, skills, and settings shared by Claude Code, OpenCode, Antigravity CLI (`agy`), and Codex. Clone it as `~/.agents/` on every device, then run `install.sh`. Edit a file here once, and every harness picks up the change in its next session.

## Install

Requires `git` and `jq`. Other tools are optional, and [Dependencies](#dependencies) lists them by feature.

```sh
git clone git@github.com:AidilRiski/agentic-setup.git ~/.agents
~/.agents/install.sh --dry-run
~/.agents/install.sh
```

- Optional: copy `~/.agents/local/` from another device before running `install.sh` to bring work or device-specific content.
- `install.sh` only wires harnesses that are installed. Rerun it after installing a new harness.
- `install.sh` adds `.worktrees/` to your global gitignore (`core.excludesfile`, defaulting to `~/.config/git/ignore`) so in-repo agent worktrees stay untracked.
- Replaced files are kept as `<file>.bak-<timestamp>`.

## Dependencies

`install.sh` ends with a list of missing tools and never installs them. Use `deps.sh` with any tool or group name from [`deps.json`](deps.json):

```sh
~/.agents/deps.sh check                     # every group
~/.agents/deps.sh install diagrams          # one group
~/.agents/deps.sh install bc gh             # single tools
~/.agents/deps.sh install --dry-run exams   # print the commands only
~/.agents/deps.sh install --system diagrams  # prefer pacman, apt, dnf, or brew
```

| Group | Needed for |
|-------|------------|
| `core` | `install.sh` and `update.sh` |
| `claude-code` | Status line and notifications |
| `vscode` | Packaging the VS Code extensions |
| `diagrams` | `drawio-skill` and `mermaid-skill` |
| `exams` | `exam-cheat-sheet` |
| `git-hosting` | GitHub and GitLab from the command line |

- `install` prints the commands and asks before running them. Options can come before or after the tool and group names.
- It installs each tool with the first installer that has a package for it: `mise`, `pnpm`, the tool's install `script`, then `pacman`, `apt`, `dnf`, or `brew`. Tools with no package are listed with a download link.
- Only the system package manager needs `sudo`. Today that is `notifier` on Linux.
- `--system` tries the system package manager first, and falls back to the order above for tools it does not have. Use it on a machine with `sudo`.
- Tools land in `mise` and `~/.local/bin`. Add `~/.local/bin` to `PATH` and [activate `mise`](https://mise.jdx.dev/getting-started.html) in your shell, or `install` warns that a tool is not on your `PATH` yet.

## Git Identities

`identity.sh` gives each repository the git identity and signing setup for its remote host, or for an owner path on that host (e.g., one GitHub organization). Your identities live in `local/identities.json`, which git never tracks. Options can come before or after the command.

### Set up

1. Run `~/.agents/identity.sh install` in a terminal. It asks for each identity and suggests values from your current `~/.gitconfig`. It needs a keyboard, so it does not work through an agent or a `!` command.
2. Check the JSON it shows, then answer `y`. It writes `local/identities.json` (mode `600`) and applies it.
3. In any repository, run `~/.agents/identity.sh check`. Expect `Identity ok.`

To change an identity later, edit `local/identities.json`, then run `identity.sh install` or `install.sh` again. `identity.sh install --dry-run` prints `ok` when the live config already matches, or what it would update. Before setup, it lists the setup steps without asking anything.

### `local/identities.json`

```json
{
  "default": null,
  "identities": {
    "personal": {
      "hosts": ["github.com"],
      "name": "<name>",
      "email": "<email>",
      "signingkey": null
    },
    "work": {
      "hosts": ["git.example.com", "github.com/<organization>"],
      "name": "<name>",
      "email": "<email>",
      "signingkey": "~/.ssh/<key>.pub",
      "signingformat": "ssh"
    }
  }
}
```

| Key | Meaning |
|-----|---------|
| `default` | `null` makes git refuse to commit in a repository whose host matches no identity (`user.useConfigOnly`). A label uses that identity instead |
| `hosts` | Hosts exactly as they appear in remote URLs, including SSH config aliases. Add an owner or group path (`github.com/acme`) to match only the repositories under it. The longest matching entry wins, and each entry belongs to one identity. Matching is case-sensitive |
| `signingkey` | The key that signs commits and tags: an SSH public key path, a GPG key ID, or an X.509 key ID. `null` turns signing off |
| `signingformat` | Optional: provide `openpgp` or `x509` if `signingkey` is not an SSH key. Defaults to `ssh` |

### What `install` changes

- Builds the result in a temporary folder, and writes only when it differs from the live files. Otherwise it prints `ok`.
- Backs up `~/.gitconfig` once, to `~/.gitconfig.identity-backup`. A symlinked `~/.gitconfig` stays a symlink.
- Removes the global `user.name`, `user.email`, `user.signingkey`, `user.useConfigOnly`, `gpg.format`, `commit.gpgsign`, and `tag.gpgsign`. Each identity sets them instead.
- Writes `~/.config/git/identities/<label>.gitconfig`, and adds an `includeIf` for each `hosts` entry's HTTPS, SSH, and `user@host:path` remotes. Host-wide entries come first, so owner paths override them.
- Keeps every other key in `~/.gitconfig` (e.g., `credential`, `url`, `http`).

### `check`

`identity.sh check [<dir>]` compares the repository's `user.name`, `user.email`, and signing setup with the identity for its remote host. It prints `Identity ok.`, or `Identity mismatch.` and exits `1`, and never prints identity details. Agents run it before every commit, tag, or push. It reads each remote's `url` and `pushurl` as stored, before `url.<base>.insteadOf` rewrites them, which are the values `includeIf` matches. It also fails for a repository-level override, and with `default: null`, for any remote that matches no identity. A repository whose remotes match two identities fails with `Identity ambiguous.`

## Layout

```text
~/.agents/
├── AGENTS.md                         # always-on rules for every harness, plus the task skill index
├── install.sh                        # clones vendor/, links local skills, ignores .worktrees/, wires harnesses
├── deps.json                         # tools this setup uses, by group, with package names
├── deps.sh                           # checks and installs the tools in deps.json
├── identity.sh                       # sets the git identity per remote host from local/identities.json
├── update.sh                         # bumps the pins in vendor.lock
├── vendor.lock                       # <name> <git-url> <commit-sha> [<sparse-path>]
├── harnesses/
│   ├── agy/
│   │   └── settings.json             # merged into ~/.gemini/antigravity-cli/settings.json
│   ├── claude-code/
│   │   ├── instructions.md           # Claude Code-only rules
│   │   ├── settings.json             # merged into ~/.claude/settings.json
│   │   └── statusline-command.sh     # status line script
│   ├── claude-web/
│   │   └── INSTALL.md                # steps Claude web follows to port this setup
│   ├── opencode/
│   │   ├── cli.json                  # merged into ~/.config/opencode/cli.json
│   │   └── opencode.json             # merged into ~/.config/opencode/opencode.json
│   └── vscode/
│       ├── extensions/               # each folder is packaged and installed by install.sh
│       │   └── cursor-reference/     # sends file and line references to harness terminals
│       └── settings.json             # merged into the VS Code user settings.json
├── tools/
│   └── paseo/
│       └── config.json               # merged into ~/.paseo/config.json
├── skills/
│   ├── adr/                          # local
│   ├── commit-message/               # local
│   ├── exam-cheat-sheet/             # local
│   ├── jira-ticket/                  # local
│   ├── merge-request/                # local, with template.md and example.md
│   ├── drawio-skill  -> ../vendor/drawio-skill/skills/drawio-skill
│   ├── i-have-adhd   -> ../vendor/i-have-adhd/skills/i-have-adhd
│   └── mermaid-skill -> ../vendor/365-skills/plugins/mermaid/skills/mermaid-skill
├── vendor/                           # git-ignored, upstream clones at the vendor.lock pins
└── local/                            # git-ignored, work or device-specific content
    ├── AGENTS.md                     # optional always-on rules for this device
    ├── harnesses/<harness>/          # instructions.md, plus *.json merged after the tracked fragment
    ├── tools/<tool>/                 # *.json merged after the tracked fragment
    ├── references/<skill>.md         # read by the matching skill when present
    └── skills/<name>/                # linked into skills/ by install.sh
```

## Harness Wiring

`install.sh` generates or links every file below. Edit the sources in `~/.agents/`, never these copies.

| Harness | Rules | ADHD always-on | Skills | Settings |
|---------|-------|----------------|--------|----------|
| Claude Code | `~/.claude/CLAUDE.md` imports `AGENTS.md`, `harnesses/claude-code/instructions.md`, and the `local/` files that exist | Imported in `CLAUDE.md` | `~/.claude/skills -> ~/.agents/skills` | `harnesses/claude-code/settings.json` merged into `~/.claude/settings.json` |
| OpenCode | `~/.config/opencode/AGENTS.md -> ~/.agents/AGENTS.md`, plus `local/AGENTS.md` in `instructions` | `instructions` in `opencode.json` | Native `~/.agents/skills` | `harnesses/opencode/opencode.json` and `cli.json` merged into the live files |
| `agy` | `~/.gemini/AGENTS.md` includes `AGENTS.md` and `local/AGENTS.md` | `~/.gemini/config/rules/i-have-adhd.md` | `~/.gemini/config/skills -> ~/.agents/skills` | `harnesses/agy/settings.json` merged into `~/.gemini/antigravity-cli/settings.json` |
| Codex | `~/.codex/AGENTS.md`, a generated copy of `AGENTS.md`, the ADHD `SKILL.md`, and `local/AGENTS.md` | Included in the generated copy | Native `$HOME/.agents/skills` | None |
| VS Code | None | None | None | `harnesses/vscode/settings.json` merged into `<build>/User/settings.json` for each build folder that exists (`Code`, `Code - OSS`, or `VSCodium`), under `~/Library/Application Support/` (macOS) or `~/.config/` (Linux) |
| Paseo | None | None | None | `tools/paseo/config.json` merged into `~/.paseo/config.json` when `paseo` is installed |

- Check Claude Code with `/memory` and `/skills`. Check `agy` with `/skills`.
- Codex cannot import files. Rerun `install.sh` after any rule change to regenerate its copy.
- Codex settings (`~/.codex/config.toml`) are not managed yet. Safety rules (e.g., blocking `.env` reads), the tab title, and notifications are missing.
- VS Code settings cap editor tab width (`workbench.editor.tabSizing` is `fixed`), so long harness titles are cut instead of widening terminal tabs. The panel terminal always shows its tab list on the right, even with one terminal (`terminal.integrated.tabs.hideCondition` is `never`). Agent CLIs (e.g., `claude`) keep the configured tab title instead of replacing it with their own (`terminal.integrated.tabs.allowAgentCliTitle` is `false`). `install.sh` skips the VS Code `settings.json` if it has comments or trailing commas. Merge those by hand.
- `install.sh` packages each folder in `harnesses/vscode/extensions/` with `pnpm dlx @vscode/vsce` and installs it only when its `package.json` version is not installed, so bump the version after an edit. Packaging uses `--no-dependencies`, so `npm` is not needed, and an extension with dependencies must bundle them into its own files.
- The Cursor Reference extension (`harnesses/vscode/extensions/cursor-reference/`) sends the active file's real path and selected lines (e.g., `/abs/path#L10-20`) to any harness running in a VS Code terminal. Press `Cmd+'` (`Ctrl+'`) to type it into the active terminal. Refer to [its README](harnesses/vscode/extensions/cursor-reference/README.md) for shortcuts, formats, and settings.
- Claude web (claude.ai, desktop, mobile) is not wired by `install.sh`. Point a chat at `harnesses/claude-web/INSTALL.md`, then paste and save what it produces.

## Skills

| Skill | Source | Invocation |
|-------|--------|------------|
| `adr` | Local | Automatic, or `/adr` |
| `commit-message` | Local | Automatic, or `/commit-message` |
| `jira-ticket` | Local | Automatic, or `/jira-ticket` |
| `merge-request` | Local | Automatic, or `/merge-request` |
| `exam-cheat-sheet` | Local | Automatic, or `/exam-cheat-sheet` |
| `drawio-skill` | [`Agents365-ai/drawio-skill`](https://github.com/Agents365-ai/drawio-skill) | `/drawio-skill` only |
| `mermaid-skill` | [`Agents365-ai/365-skills`](https://github.com/Agents365-ai/365-skills) (`plugins/mermaid`) | `/mermaid-skill` only |
| `i-have-adhd` | [`ayghri/i-have-adhd`](https://github.com/ayghri/i-have-adhd) | Always on through the rules wiring. Turn off per session with "stop adhd mode" |

- `drawio-skill`, `mermaid-skill`, and `i-have-adhd` set `disable-model-invocation: true`, so models never load them on their own in Claude Code, OpenCode, and `agy`.
- Skills in `local/skills/` (e.g., `slack-up`) are linked into `skills/` and excluded from git.

## Common Tasks

| Task | Action |
|------|--------|
| Change a rule for every harness | Edit `AGENTS.md`, then run `install.sh` |
| Change a rule for one harness | Edit `harnesses/<harness>/instructions.md`. Only `claude-code` is wired today |
| Change a task rule | Edit `skills/<skill>/SKILL.md` |
| Add a skill | Create `skills/<name>/SKILL.md`, or `local/skills/<name>/SKILL.md` for a device-only skill, then run `install.sh` |
| Add an upstream skill | Add a line to `vendor.lock`, symlink its skill folder into `skills/`, then run `install.sh` |
| Update upstream skills | Run `update.sh`, review `git diff vendor.lock`, then run `install.sh` |
| Add a dependency | Add the tool to `tools` and to a group in `deps.json`. `bin` lists commands or paths, and any match counts as installed. Prefer an installer that needs no root: `packages.mise`, `packages.pnpm`, or a `script`. `requires` lists the tools those installers need. `packages.mise` and `url` can be an object with `linux` and `macos` keys |
| Change a harness setting | Edit `harnesses/<harness>/*.json`, or `local/harnesses/<harness>/*.json` for device or work values, then run `install.sh` |
| Change a tool setting | Edit `tools/<tool>/*.json`, or `local/tools/<tool>/*.json` for device or work values, then run `install.sh` |

Commit tracked changes on a branch and raise a small PR. Never commit `local/` or `vendor/`.

## Gotchas

- Settings merge: `install.sh` merges the tracked fragment, then the local fragment, into each live file. Objects merge key by key, and keys not in either fragment stay as they are (e.g., keys written by `gt`). Never put secrets in a tracked fragment.
- Arrays in a fragment are owned by the setup. Tracked and local arrays are joined in order, and the result replaces the live array. A permission granted through a harness UI is dropped on the next run unless it is added to a fragment.
- `{{HOME}}` in a fragment string becomes the device's home folder. Use it for absolute paths (e.g., `agy` permission targets, which do not accept globs).
- OpenCode `instructions`: `install.sh` owns this key and replaces it on every run.
- Codex ignores `disable-model-invocation`. Disable implicit invocation with `agents/openai.yaml` or `~/.codex/config.toml` if needed.
- Skills with `disable-model-invocation: true` are hidden from the model. Asking a model to list its skills won't show them. Use `/skills` or `/` autocomplete instead.
- OpenCode reads both `~/.claude/skills` and `~/.agents/skills`. They resolve to the same folder, so the duplicates are harmless.
- `agy` has a 24 KB limit per rules file.
- `agy` permission targets are exact paths, absolute or relative to the workspace, with no globs. `harnesses/agy/settings.json` covers credential folders, harness settings files, and `.env` at the workspace root only. It cannot match `.env` in subfolders, `.env.*`, `credentials*`, or `secrets*` the way the Claude Code and OpenCode rules do.
- The Claude Code `Notification` hook uses `grrr` (macOS) if it is installed, then `notify-send` (Linux). Without either, no notification appears.
- Shells launched from VS Code set `GIT_ASKPASS`. `install.sh` and `update.sh` unset it and set `GIT_TERMINAL_PROMPT=0`.
- File-tool permissions in every harness can be bypassed by shell commands (e.g., `cat .env`).
