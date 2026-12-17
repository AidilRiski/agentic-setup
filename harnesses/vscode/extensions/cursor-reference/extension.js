const fs = require("fs");
const vscode = require("vscode");

function realPath(uri) {
  try {
    return fs.realpathSync(uri.fsPath);
  } catch {
    return uri.fsPath;
  }
}

function fill(template, vars) {
  return template.replace(/\$\{(\w+)\}/g, (m, k) => (k in vars ? String(vars[k]) : m));
}

function buildReferenceString() {
  const editor = vscode.window.activeTextEditor;
  if (!editor || editor.document.uri.scheme !== "file") {
    vscode.window.showWarningMessage("Cursor Reference: no saved file is active.");
    return undefined;
  }
  const cfg = vscode.workspace.getConfiguration("cursorReference");
  const path = realPath(editor.document.uri);

  const refs = editor.selections.map((sel) => {
    const start = sel.start.line + 1;
    // A selection ending at column 0 does not include that line.
    let end = sel.end.line + 1;
    if (!sel.isEmpty && sel.end.character === 0 && sel.end.line > sel.start.line) end -= 1;

    if (sel.isEmpty && !cfg.get("includeLineWithoutSelection")) return path;
    if (start === end) return fill(cfg.get("lineFormat"), { path, start });
    return fill(cfg.get("rangeFormat"), { path, start, end });
  });

  return [...new Set(refs)].join(" ");
}

function activate(context) {
  context.subscriptions.push(
    vscode.commands.registerCommand("cursorReference.sendToTerminal", async () => {
      const ref = buildReferenceString();
      if (!ref) return;
      const term = vscode.window.activeTerminal;
      if (!term) {
        await vscode.env.clipboard.writeText(ref);
        vscode.window.showInformationMessage(`Cursor Reference: no terminal open, copied ${ref}`);
        return;
      }
      // false = do not press Enter, so the reference lands in the input.
      term.sendText(`${ref} `, false);
      if (vscode.workspace.getConfiguration("cursorReference").get("focusTerminal")) term.show(false);
    }),
    vscode.commands.registerCommand("cursorReference.copy", async () => {
      const ref = buildReferenceString();
      if (!ref) return;
      await vscode.env.clipboard.writeText(ref);
      vscode.window.setStatusBarMessage(`Copied ${ref}`, 2000);
    })
  );
}

module.exports = { activate, deactivate() {} };
