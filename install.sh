#!/usr/bin/env sh

# Installs the shared agent setup on this device. Clones vendored skills at the
# pins in vendor.lock, links local skills, ensures .worktrees/ is globally
# ignored by git, and wires every installed harness (Claude Code, OpenCode,
# Antigravity CLI, and Codex), plus VS Code settings for harness terminal tabs
# and the extensions in harnesses/vscode/extensions/. Bump an extension's
# package.json version to reinstall it.
# Usage: ./install.sh [--dry-run]
# Optional: provide --dry-run to print each action without changing anything.
# Requires git and jq. Optional: provide pnpm to install the VS Code
# extensions. Ends with a list of missing tools from deps.json, and deps.sh
# installs them. Applies local/identities.json with identity.sh if it exists.
# Safe to rerun. Rerun after editing AGENTS.md or local/.
# Replaced files are kept as <file>.bak-<timestamp>.

set -eu

export GIT_TERMINAL_PROMPT=0
unset GIT_ASKPASS

dry_run=false
for arg do
  case "${arg}" in
    --dry-run) dry_run=true ;;
    -h | --help)
      printf '%s\n' "Usage: ./install.sh [--dry-run]"
      exit 0
      ;;
    *)
      printf '%s\n' "Unknown argument: ${arg}" "Usage: ./install.sh [--dry-run]" >&2
      exit 2
      ;;
  esac
done

for cmd in git jq; do
  command -v "${cmd}" >/dev/null 2>&1 || {
    echo "Missing dependency: ${cmd}. Run: $(dirname -- "${0}")/deps.sh install core" >&2
    exit 1
  }
done

root=$(cd -- "$(dirname -- "${0}")" && pwd -P)
ts=$(date +%Y%m%d%H%M%S)

# Path written into harness rule files. Uses ~ when installed at ~/.agents.
if [ "${root}" = "$(cd -- "${HOME}" && pwd -P)/.agents" ]; then
  ref='~/.agents'
else
  ref="${root}"
fi
adhd="vendor/i-have-adhd/skills/i-have-adhd/SKILL.md"

say() { printf '%s\n' "${*}"; }

run() {
  if "${dry_run}"; then
    say "  [dry-run] ${*}"
  else
    "${@}"
  fi
}

has() { command -v "${1}" >/dev/null 2>&1 || [ -d "${2}" ]; }

# Moves an existing path aside before it is replaced.
backup() {
  run mv -- "${1}" "${1}.bak-${ts}"
  say "  backed up ${1} -> ${1}.bak-${ts}"
}

# Creates a symlink at ${2} pointing to ${1}.
link() {
  if [ -L "${2}" ] && [ "$(readlink -- "${2}")" = "${1}" ]; then
    say "  ok ${2}"
    return
  fi
  if [ -e "${2}" ] || [ -L "${2}" ]; then
    backup "${2}"
  fi
  run mkdir -p -- "$(dirname -- "${2}")"
  run ln -s -- "${1}" "${2}"
  say "  linked ${2} -> ${1}"
}

# Writes content ${2} to file ${1} when it differs.
write_file() {
  if [ -f "${1}" ] && [ ! -L "${1}" ] && [ "$(cat -- "${1}")" = "${2}" ]; then
    say "  ok ${1}"
    return
  fi
  if [ -e "${1}" ] || [ -L "${1}" ]; then
    backup "${1}"
  fi
  if "${dry_run}"; then
    say "  [dry-run] write ${1}:"
    printf '%s\n' "${2}" | sed 's/^/    | /'
    return
  fi
  mkdir -p -- "$(dirname -- "${1}")"
  printf '%s\n' "${2}" >"${1}"
  say "  wrote ${1}"
}

# Writes JSON ${2} to file ${1} when it differs. Keeps a copy of the old file.
write_json() {
  if [ -f "${1}" ] && [ "$(jq -S . "${1}")" = "$(printf '%s' "${2}" | jq -S .)" ]; then
    say "  ok ${1}"
    return
  fi
  if [ -f "${1}" ]; then
    run cp -p -- "${1}" "${1}.bak-${ts}"
    say "  backed up ${1} -> ${1}.bak-${ts}"
  fi
  if "${dry_run}"; then
    say "  [dry-run] write ${1}"
    return
  fi
  mkdir -p -- "$(dirname -- "${1}")"
  printf '%s\n' "${2}" >"${1}"
  say "  wrote ${1}"
}

# Prints the settings for live file ${1}, built from tracked fragment ${2} and
# local fragment ${3}. Missing files count as {}. Objects merge recursively.
# Arrays from both fragments are joined, and the result replaces the same array
# in the live file. {{HOME}} in fragment strings becomes this device's home folder.
merge_settings() {
  for file in "${1}" "${2}" "${3}"; do
    if [ -f "${file}" ]; then
      cat -- "${file}"
    else
      printf '{}\n'
    fi
  done | jq -s --arg home "${HOME}" '
    def join($a; $b):
      if ($a | type) == "object" and ($b | type) == "object" then
        reduce ($b | keys_unsorted[]) as $k ($a; .[$k] = join($a[$k]; $b[$k]))
      elif ($a | type) == "array" and ($b | type) == "array" then
        reduce ($a + $b)[] as $x ([]; if any(.[]; . == $x) then . else . + [$x] end)
      else $b end;
    def home: walk(if type == "string" then gsub("\\{\\{HOME\\}\\}"; $home) else . end);
    .[0] * (join(.[1]; .[2]) | home)'
}

say "Vendored skills (vendor.lock)"
while read -r name url sha sparse <&3; do
  case "${name}" in '' | '#'*) continue ;; esac
  dir="${root}/vendor/${name}"
  fresh=false
  if [ ! -d "${dir}/.git" ]; then
    run git clone --quiet --filter=blob:none --no-checkout -- "${url}" "${dir}" </dev/null
    fresh=true
    if "${dry_run}"; then
      continue
    fi
  fi
  if [ -n "${sparse:-}" ]; then
    run git -C "${dir}" sparse-checkout set -- "${sparse}" </dev/null
  fi
  if ! git -C "${dir}" cat-file -e "${sha}^{commit}" 2>/dev/null; then
    run git -C "${dir}" fetch --quiet --filter=blob:none origin "${sha}" </dev/null
  fi
  if "${fresh}" || [ "$(git -C "${dir}" rev-parse HEAD)" != "${sha}" ]; then
    run git -C "${dir}" -c advice.detachedHead=false checkout --quiet --detach "${sha}" </dev/null
    say "  ${name}: checked out $(printf '%.7s' "${sha}")"
  else
    say "  ${name}: ok ($(printf '%.7s' "${sha}"))"
  fi
done 3<"${root}/vendor.lock"

say "Local skills (local/skills)"
for dir in "${root}"/local/skills/*/; do
  [ -d "${dir}" ] || continue
  name=$(basename -- "${dir}")
  target="${root}/skills/${name}"
  if [ -e "${target}" ] && [ ! -L "${target}" ]; then
    say "  skipped ${name}: a tracked skill already uses this name"
    continue
  fi
  link "../local/skills/${name}" "${target}"
  exclude="${root}/.git/info/exclude"
  if [ -f "${exclude}" ] && ! grep -qxF "/skills/${name}" "${exclude}"; then
    run sh -c 'printf "%s\n" "${1}" >>"${2}"' _ "/skills/${name}" "${exclude}"
    say "  excluded /skills/${name} from git"
  fi
done

say "Global gitignore (.worktrees/)"
git_ignore=$(git config --global --get core.excludesfile 2>/dev/null || true)
if [ -z "${git_ignore}" ]; then
  git_ignore="${XDG_CONFIG_HOME:-${HOME}/.config}/git/ignore"
else
  case "${git_ignore}" in
    '~/'*) git_ignore="${HOME}/${git_ignore#\~/}" ;;
  esac
fi
if [ -f "${git_ignore}" ] && grep -qxF ".worktrees/" "${git_ignore}"; then
  say "  ok ${git_ignore}"
elif "${dry_run}"; then
  say "  [dry-run] append .worktrees/ to ${git_ignore}"
else
  mkdir -p -- "$(dirname -- "${git_ignore}")"
  if [ -s "${git_ignore}" ] && [ -n "$(tail -c 1 -- "${git_ignore}")" ]; then
    printf '\n' >>"${git_ignore}"
  fi
  printf '%s\n' ".worktrees/" >>"${git_ignore}"
  say "  added .worktrees/ to ${git_ignore}"
fi

if has claude "${HOME}/.claude"; then
  say "Claude Code (~/.claude)"
  rules="@${ref}/AGENTS.md
@${ref}/harnesses/claude-code/instructions.md
@${ref}/${adhd}"
  for file in local/AGENTS.md local/harnesses/claude-code/instructions.md; do
    if [ -f "${root}/${file}" ]; then
      rules="${rules}
@${ref}/${file}"
    fi
  done
  write_file "${HOME}/.claude/CLAUDE.md" "${rules}"
  link "${root}/skills" "${HOME}/.claude/skills"
  live="${HOME}/.claude/settings.json"
  write_json "${live}" "$(merge_settings "${live}" \
    "${root}/harnesses/claude-code/settings.json" \
    "${root}/local/harnesses/claude-code/settings.json")"
fi

if has opencode "${HOME}/.config/opencode"; then
  say "OpenCode (~/.config/opencode)"
  link "${root}/AGENTS.md" "${HOME}/.config/opencode/AGENTS.md"
  instructions=$(jq -n --arg a "${ref}/${adhd}" '[$a]')
  if [ -f "${root}/local/AGENTS.md" ]; then
    instructions=$(printf '%s' "${instructions}" | jq --arg l "${ref}/local/AGENTS.md" '. + [$l]')
  fi
  for name in opencode cli; do
    live="${HOME}/.config/opencode/${name}.json"
    if [ "${name}" = "cli" ] && [ ! -f "${live}" ] && [ ! -f "${root}/harnesses/opencode/cli.json" ] \
      && [ ! -f "${root}/local/harnesses/opencode/cli.json" ]; then
      continue
    fi
    merged=$(merge_settings "${live}" \
      "${root}/harnesses/opencode/${name}.json" \
      "${root}/local/harnesses/opencode/${name}.json")
    if [ "${name}" = "opencode" ]; then
      merged=$(printf '%s' "${merged}" | jq --argjson i "${instructions}" '.instructions = $i')
    fi
    write_json "${live}" "${merged}"
  done
fi

if has agy "${HOME}/.gemini"; then
  say "Antigravity CLI (~/.gemini)"
  rules="@[Shared rules](${ref}/AGENTS.md)"
  if [ -f "${root}/local/AGENTS.md" ]; then
    rules="${rules}
@[Local rules](${ref}/local/AGENTS.md)"
  fi
  write_file "${HOME}/.gemini/AGENTS.md" "${rules}"
  write_file "${HOME}/.gemini/config/rules/i-have-adhd.md" "---
trigger: always_on
description: \"ADHD-friendly output rules (i-have-adhd), always active.\"
---

@[i-have-adhd](${ref}/${adhd})"
  link "${root}/skills" "${HOME}/.gemini/config/skills"
  live="${HOME}/.gemini/antigravity-cli/settings.json"
  write_json "${live}" "$(merge_settings "${live}" \
    "${root}/harnesses/agy/settings.json" \
    "${root}/local/harnesses/agy/settings.json")"
fi

if has codex "${HOME}/.codex"; then
  say "Codex (~/.codex)"
  # Codex cannot import files, so its AGENTS.md is a generated copy.
  rules="<!-- Generated by ${ref}/install.sh. Edit the sources, then rerun install.sh. -->

$(cat -- "${root}/AGENTS.md")"
  if [ -f "${root}/${adhd}" ]; then
    rules="${rules}

$(awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm' "${root}/${adhd}")"
  else
    say "  skipped i-have-adhd: ${adhd} not found"
  fi
  if [ -f "${root}/local/AGENTS.md" ]; then
    rules="${rules}

$(cat -- "${root}/local/AGENTS.md")"
  fi
  write_file "${HOME}/.codex/AGENTS.md" "${rules}"
fi

case "$(uname -s)" in
  Darwin) vscode_base="${HOME}/Library/Application Support" ;;
  *) vscode_base="${XDG_CONFIG_HOME:-${HOME}/.config}" ;;
esac
# User settings folders of each VS Code build on this device: Microsoft's build
# (Code), the open-source build that Arch-based distributions ship as code
# (Code - OSS), and VSCodium.
vscode_dirs=""
for build in "Code" "Code - OSS" "VSCodium"; do
  if [ -d "${vscode_base}/${build}/User" ]; then
    vscode_dirs="${vscode_dirs}${vscode_base}/${build}/User
"
  fi
done
if [ -n "${vscode_dirs}" ] || command -v code >/dev/null 2>&1; then
  if [ -z "${vscode_dirs}" ]; then
    say "VS Code"
    say "  skipped settings: no user settings folder found. Open VS Code once, then rerun."
  fi
  while IFS= read -r vscode; do
    [ -n "${vscode}" ] || continue
    say "VS Code (${vscode})"
    live="${vscode}/settings.json"
    # VS Code allows comments and trailing commas, which jq cannot parse.
    if [ -f "${live}" ] && ! jq -e . "${live}" >/dev/null 2>&1; then
      say "  skipped ${live}: not plain JSON (comments or trailing commas)."
      say "  Merge harnesses/vscode/settings.json into it by hand."
    else
      write_json "${live}" "$(merge_settings "${live}" \
        "${root}/harnesses/vscode/settings.json" \
        "${root}/local/harnesses/vscode/settings.json")"
    fi
  done <<EOF
${vscode_dirs}
EOF

  say "VS Code extensions"
  # Packages and installs each extension in harnesses/vscode/extensions/ when
  # its package.json version is not installed.
  installed=""
  if command -v code >/dev/null 2>&1; then
    installed="$(code --list-extensions --show-versions 2>/dev/null || true)"
  fi
  for ext_dir in "${root}"/harnesses/vscode/extensions/*/; do
    [ -f "${ext_dir}package.json" ] || continue
    ext_id="$(jq -r '.publisher + "." + .name + "@" + .version' "${ext_dir}package.json")"
    if ! command -v code >/dev/null 2>&1; then
      say "  skipped ${ext_id}: the code CLI is not on PATH"
    elif printf '%s\n' "${installed}" | grep -qixF "${ext_id}"; then
      say "  ok ${ext_id}"
    elif ! command -v pnpm >/dev/null 2>&1; then
      say "  skipped ${ext_id}: pnpm is needed to package it"
    elif "${dry_run}"; then
      say "  [dry-run] package and install ${ext_id}"
    else
      tmp="$(mktemp -d)"
      if (cd -- "${ext_dir}" && pnpm dlx --allow-build='@vscode/vsce-sign,keytar' \
        @vscode/vsce@3 package --no-dependencies \
        --skip-license --allow-missing-repository --out "${tmp}/ext.vsix") >"${tmp}/log" 2>&1 \
        && code --install-extension "${tmp}/ext.vsix" --force >>"${tmp}/log" 2>&1; then
        say "  installed ${ext_id}"
      else
        sed 's/^/    | /' "${tmp}/log"
        say "  failed to install ${ext_id}"
      fi
      rm -rf -- "${tmp}"
    fi
  done
fi

mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-${HOME}/.local/share}/mise}/shims"
if has paseo "${HOME}/.paseo" || [ -x "${mise_shims}/paseo" ]; then
  say "Paseo (~/.paseo)"
  live="${HOME}/.paseo/config.json"
  write_json "${live}" "$(merge_settings "${live}" \
    "${root}/tools/paseo/config.json" \
    "${root}/local/tools/paseo/config.json")"
fi

say "Git identities (local/identities.json)"
if [ -f "${root}/local/identities.json" ] && "${dry_run}"; then
  "${root}/identity.sh" install --dry-run || say "  failed. Fix local/identities.json, then run identity.sh install"
elif [ -f "${root}/local/identities.json" ]; then
  "${root}/identity.sh" install || say "  failed. Fix local/identities.json, then run identity.sh install"
else
  say "  not set up. Run: ${root}/identity.sh install"
fi

say "Dependencies (deps.json)"
"${root}/deps.sh" check || true

say "Done. Start a new session in each harness to load the changes."
