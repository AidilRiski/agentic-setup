# Cursor Reference

Sends the active file's real path and selected lines to the terminal, so any harness running there (e.g., Claude Code, OpenCode, or `agy`) knows where you are.

```text
/Users/me/project/src/auth.ts#L42-58
```

## Shortcuts

| macOS | Windows/Linux | Action |
|-------|---------------|--------|
| `Cmd+'` | `Ctrl+'` | Type the reference into the active terminal, without pressing Enter |
| `Cmd+Shift+'` | `Ctrl+Shift+'` | Copy the reference to the clipboard, for chat panels |

- Both work only when the editor has focus.
- With no terminal open, `Cmd+'` copies the reference instead.

## Reference Format

| Selection | Output |
|-----------|--------|
| Multiple lines | `/abs/path#L10-20` |
| One line, or no selection | `/abs/path#L10` |
| Multiple cursors | One reference per cursor, separated by spaces |

- Symlinks resolve to the real path.
- A selection ending at column 0 of the next line does not count that line.

## Settings

| Setting | Default | Description |
|---------|---------|-------------|
| `cursorReference.rangeFormat` | `${path}#L${start}-${end}` | Format for a multi-line selection |
| `cursorReference.lineFormat` | `${path}#L${start}` | Format for one line or a cursor |
| `cursorReference.includeLineWithoutSelection` | `true` | Include the cursor line when nothing is selected |
| `cursorReference.focusTerminal` | `true` | Focus the terminal after sending |

## Development

`~/.agents/install.sh` packages and installs this extension when its `package.json` version is not installed. Bump the version after an edit.

After editing `icon.svg`, regenerate `icon.png`:

```sh
pnpm dlx @resvg/resvg-js-cli --fit-width 256 icon.svg icon.png
```
