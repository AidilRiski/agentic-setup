#!/usr/bin/env sh

# Checks and installs the tools listed in deps.json.
# Usage: ./deps.sh check [<name>...]
#        ./deps.sh install [--dry-run] <name>...
# Each <name> is a tool or a group from deps.json.
# check: exits 1 if a tool is missing. Optional: provide <name> values to check
# only those entries.
# install: prints the commands, then asks before running them. Optional: provide
# --dry-run to print the commands only.
# Uses pacman, apt, dnf, or brew, then pnpm for tools the system package manager
# does not have. Tools with no package are listed with a download link.

set -eu

root=$(cd -- "$(dirname -- "${0}")" && pwd -P)
manifest="${root}/deps.json"

say() { printf '%s\n' "${*}"; }
die() {
  printf '%s\n' "${*}" >&2
  exit 2
}
usage() {
  say "Usage: deps.sh check [<tool|group>...]"
  say "       deps.sh install [--dry-run] <tool|group>..."
}
has() { command -v "${1}" >/dev/null 2>&1; }

detect_manager() {
  if [ "$(uname -s)" = "Darwin" ]; then
    if has brew; then echo brew; fi
  elif has pacman; then echo pacman
  elif has apt-get; then echo apt
  elif has dnf; then echo dnf
  elif has brew; then echo brew
  fi
}

# Prints the install command for the detected system package manager.
manager_command() {
  sudo="sudo "
  if [ "$(id -u)" = 0 ]; then sudo=""; fi
  case "${manager}" in
    pacman) echo "${sudo}pacman -S --needed" ;;
    apt) echo "${sudo}apt-get install" ;;
    dnf) echo "${sudo}dnf install" ;;
    brew) echo "brew install" ;;
  esac
}

# Succeeds if the system package manager offers package ${1}.
available() {
  case "${manager}" in
    pacman) pacman -Si -- "${1}" >/dev/null 2>&1 ;;
    apt) apt-cache show "${1}" 2>/dev/null | grep -q . ;;
    dnf) dnf -q info "${1}" >/dev/null 2>&1 ;;
    brew) true ;;
    *) false ;;
  esac
}

# Asks before running the printed commands. Fails unless the answer is yes.
confirm() {
  printf 'Run these? [y/N] '
  answer=""
  read -r answer || say ""
  case "${answer}" in
    y | Y | yes | YES) ;;
    *)
      say "Nothing installed."
      return 1
      ;;
  esac
}

tool_field() { jq -r --arg t "${1}" ".tools[\$t]${2} // empty" "${manifest}"; }

# Prints the download link of tool ${1}. A link can differ between macos and linux.
tool_url() {
  os=linux
  if [ "$(uname -s)" = "Darwin" ]; then os=macos; fi
  tool_field "${1}" ".url | if type == \"object\" then .${os} else . end"
}

# Succeeds if any command or path in the bin list of tool ${1} exists.
installed() {
  tool_field "${1}" ".bin[]" | (
    while IFS= read -r bin; do
      if has "${bin}"; then exit 0; fi
    done
    exit 1
  )
}

validate() {
  problems=$(jq -r '
    . as $d
    | (.groups | keys[] | select($d.tools[.]) | "\(.) is both a tool and a group"),
      (.groups | to_entries[] | .key as $g | .value[]
        | select($d.tools[.] | not) | "group \($g) lists unknown tool \(.)")' "${manifest}")
  if [ -n "${problems}" ]; then die "deps.json: ${problems}"; fi
}

# Prints each tool named by the arguments once, with groups expanded.
resolve() {
  for name in "${@}"; do
    jq -e --arg n "${name}" '.tools[$n] or .groups[$n]' "${manifest}" >/dev/null \
      || die "Unknown tool or group: ${name}. Run deps.sh check to list them."
  done
  for name in "${@}"; do
    jq -r --arg n "${name}" '.groups[$n] // [$n] | .[]' "${manifest}"
  done | awk '!seen[$0]++'
}

check() {
  if [ "${#}" -eq 0 ]; then
    # Group names contain no spaces.
    # shellcheck disable=SC2046
    set -- $(jq -r '.groups | keys_unsorted[]' "${manifest}")
  fi
  resolve "${@}" >/dev/null
  missing=""
  for name in "${@}"; do
    line=""
    complete=true
    for tool in $(resolve "${name}"); do
      if installed "${tool}"; then
        line="${line}  ok ${tool}"
      else
        line="${line}  MISSING ${tool}"
        complete=false
      fi
    done
    printf '%-12s%s\n' "${name}" "${line}"
    if ! "${complete}"; then missing="${missing} ${name}"; fi
  done
  if [ -n "${missing}" ]; then
    say "Install: ${root}/deps.sh install${missing}"
    return 1
  fi
}

# Adds tool ${1} to the system, pnpm, or manual list.
plan() {
  package=""
  if [ -n "${manager}" ]; then package=$(tool_field "${1}" ".packages.${manager}"); fi
  if [ -n "${package}" ] && available "${package}"; then
    system_packages="${system_packages} ${package}"
    return
  fi
  package=$(tool_field "${1}" ".packages.pnpm")
  if [ -n "${package}" ]; then
    pnpm_packages="${pnpm_packages} ${package}"
  else
    manual="${manual} ${1}"
  fi
}

install() {
  tools=$(resolve "${@}")
  wanted=""
  system_packages=""
  pnpm_packages=""
  manual=""
  for tool in ${tools}; do
    if installed "${tool}"; then
      say "ok ${tool}"
    else
      wanted="${wanted} ${tool}"
      plan "${tool}"
    fi
  done
  if [ -z "${wanted}" ]; then
    say "Nothing to install."
    return
  fi

  # pnpm packages need pnpm and node, so add them when they are missing.
  if [ -n "${pnpm_packages}" ]; then
    for tool in node pnpm; do
      case " ${wanted} " in *" ${tool} "*) continue ;; esac
      if ! installed "${tool}"; then
        wanted="${wanted} ${tool}"
        plan "${tool}"
      fi
    done
  fi
  pnpm_ready=true
  case " ${manual} " in *" pnpm "* | *" node "*) pnpm_ready=false ;; esac

  if [ -n "${manual}" ]; then
    say "Install by hand:"
    for tool in ${manual}; do say "  ${tool}: $(tool_url "${tool}")"; done
  fi
  if [ -n "${pnpm_packages}" ] && ! "${pnpm_ready}"; then
    say "Then run:"
    say "  pnpm add -g${pnpm_packages}"
    pnpm_packages=""
  fi
  if [ -z "${system_packages}${pnpm_packages}" ]; then return 1; fi

  say "Commands:"
  if [ -n "${system_packages}" ]; then say "  $(manager_command)${system_packages}"; fi
  if [ -n "${pnpm_packages}" ]; then say "  pnpm add -g${pnpm_packages}"; fi
  if "${dry_run}"; then return; fi
  confirm || return 1

  # Package names contain no spaces, so word splitting is safe.
  # shellcheck disable=SC2046,SC2086
  if [ -n "${system_packages}" ]; then $(manager_command) ${system_packages}; fi
  # shellcheck disable=SC2086
  if [ -n "${pnpm_packages}" ]; then pnpm add -g ${pnpm_packages}; fi

  failed=""
  for tool in ${wanted}; do
    if ! installed "${tool}"; then failed="${failed} ${tool}"; fi
  done
  if [ -n "${failed}" ]; then
    say "Still missing:${failed}"
    return 1
  fi
  say "Installed:${wanted}"
}

action="${1:-}"
case "${action}" in
  check | install) shift ;;
  -h | --help | help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

dry_run=false
if [ "${action}" = install ] && [ "${1:-}" = "--dry-run" ]; then
  dry_run=true
  shift
fi
for arg in "${@}"; do
  case "${arg}" in -*) die "Unknown option: ${arg}" ;; esac
done
if [ "${action}" = install ] && [ "${#}" -eq 0 ]; then
  usage >&2
  exit 2
fi

manager=$(detect_manager)

# deps.json cannot be read without jq, so jq is installed first.
if ! has jq; then
  if [ "${action}" = check ]; then die "Missing jq, which reads deps.json. Run: ${root}/deps.sh install jq"; fi
  if [ -z "${manager}" ]; then die "Install jq by hand first: https://jqlang.org/download/"; fi
  say "jq is needed to read deps.json. Commands:"
  say "  $(manager_command) jq"
  if "${dry_run}"; then exit 0; fi
  confirm || exit 1
  # shellcheck disable=SC2046
  $(manager_command) jq
fi

validate
"${action}" "${@}"
