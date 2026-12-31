#!/usr/bin/env sh

# Checks and installs the tools listed in deps.json.
# Usage: ./deps.sh check [<name>...]
#        ./deps.sh install [--dry-run] [--system] <name>...
# Options can come before, between, or after the command and names.
# Each <name> is a tool or a group from deps.json.
# check: exits 1 if a tool is missing. Optional: provide <name> values to check
# only those entries.
# install: prints the commands, then asks before running them. Optional: provide
# --dry-run to print the commands only. Optional: provide --system to prefer the
# system package manager on a machine with sudo.
# Installs each tool with the first of these that has a package for it: mise,
# pnpm, the tool's install script, then pacman, apt, dnf, or brew. --system
# moves the system package manager to the front. Only the system package
# manager needs sudo. Tools with no package are listed with a download link.
# A tool's requires list names the tools its non-system installers need.

set -euf

root=$(cd -- "$(dirname -- "${0}")" && pwd -P)
manifest="${root}/deps.json"

# Installs jq with these before deps.json can be read. validate fails when they
# differ from the jq and mise entries in deps.json.
bootstrap_mise_script="curl -fsSL https://mise.run | sh"
bootstrap_jq_package="jq"

# PATH of the calling shell. deps.sh then adds ~/.local/bin and the mise shims to
# its own PATH, so it finds tools that install scripts and mise add before the
# shell activates them.
shell_path="${PATH}"
user_bin="${HOME}/.local/bin"
mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-${HOME}/.local/share}/mise}/shims"
PATH="${PATH}:${user_bin}:${mise_shims}"
# Runs from HOME so mise and its shims read no project config.
cd "${HOME}"

say() { printf '%s\n' "${*}"; }
die() {
  printf '%s\n' "${*}" >&2
  exit 2
}
usage() {
  say "Usage: deps.sh check [<tool|group>...]"
  say "       deps.sh install [--dry-run] [--system] <tool|group>..."
}
has() { command -v "${1}" >/dev/null 2>&1; }

# Prints each argument with a leading space, quoted when the shell would expand it.
quote() {
  for word do
    case "${word}" in
      *[!A-Za-z0-9@%+=:,./_-]*) printf " '%s'" "${word}" ;;
      *) printf ' %s' "${word}" ;;
    esac
  done
}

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

# Prints field ${2} of tool ${1}. A field can differ between macos and linux.
tool_os_field() {
  os=linux
  if [ "$(uname -s)" = "Darwin" ]; then os=macos; fi
  tool_field "${1}" "${2} | if type == \"object\" then .${os} else . end"
}

# Succeeds if any command or path in the bin list of tool ${1} exists.
# Optional: provide ${2} to search that PATH instead.
installed() {
  tool_field "${1}" ".bin[]" | (
    PATH="${2:-${PATH}}"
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
        | select($d.tools[.] | not) | "group \($g) lists unknown tool \(.)"),
      (.tools | to_entries[] | .key as $t | .value.requires[]?
        | select($d.tools[.] | not) | "\($t) requires unknown tool \(.)"),
      (if .tools.mise.script != $script then "tools.mise.script differs from bootstrap_mise_script in deps.sh" else empty end),
      (if [.tools.jq.packages[]] | any(. != $jq) then "tools.jq.packages differ from bootstrap_jq_package in deps.sh" else empty end)
    ' --arg script "${bootstrap_mise_script}" --arg jq "${bootstrap_jq_package}" "${manifest}")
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

# Adds tool ${1} to the system install list if the system package manager offers it.
plan_system() {
  if [ -z "${manager}" ]; then return 1; fi
  package=$(tool_field "${1}" ".packages.${manager}")
  if [ -z "${package}" ] || ! available "${package}"; then return 1; fi
  system_packages="${system_packages} ${package}"
}

# Adds tool ${1} to the first install list that has a package for it.
plan() {
  if "${prefer_system}" && plan_system "${1}"; then return; fi
  package=$(tool_os_field "${1}" ".packages.mise")
  if [ -n "${package}" ]; then
    mise_packages="${mise_packages} ${package}"
    mise_tools="${mise_tools} ${1}"
    pending="${pending} mise $(tool_field "${1}" ".requires[]?")"
    return
  fi
  package=$(tool_field "${1}" ".packages.pnpm")
  if [ -n "${package}" ]; then
    pnpm_packages="${pnpm_packages} ${package}"
    pending="${pending} node pnpm $(tool_field "${1}" ".requires[]?")"
    return
  fi
  if [ -n "$(tool_field "${1}" ".script")" ]; then
    requires=$(tool_field "${1}" ".requires[]?")
    if [ -n "${requires}" ]; then
      late_scripts="${late_scripts} ${1}"
      pending="${pending} ${requires}"
    else
      scripts="${scripts} ${1}"
    fi
    return
  fi
  if ! "${prefer_system}" && plan_system "${1}"; then return; fi
  manual="${manual} ${1}"
}

# Succeeds if a tool that tool ${1} requires cannot be installed in this run.
blocked() {
  for required in $(tool_field "${1}" ".requires[]?"); do
    case " ${manual} " in *" ${required} "*) return 0 ;; esac
    if ! "${mise_ready}"; then
      case " ${mise_tools} " in *" ${required} "*) return 0 ;; esac
    fi
  done
  return 1
}

# Plans each tool named by the arguments that is missing and not yet wanted.
need() {
  for tool do
    case " ${wanted} " in *" ${tool} "*) continue ;; esac
    if ! installed "${tool}"; then
      wanted="${wanted} ${tool}"
      plan "${tool}"
    fi
  done
}

# Package names contain no spaces.
# shellcheck disable=SC2086
mise_command() { say "MISE_EXPERIMENTAL=1 mise use -g$(quote ${mise_packages})"; }
pnpm_command() { say "pnpm add -g${pnpm_packages}"; }

# Runs the install script of each tool named by the arguments, and fails if one
# does not install its tool.
run_scripts() {
  for tool do
    sh -ec "$(tool_field "${tool}" ".script")"
    installed "${tool}" || die "The ${tool} install script did not install ${tool}."
  done
}

install() {
  tools=$(resolve "${@}")
  wanted=""
  scripts=""
  late_scripts=""
  mise_packages=""
  mise_tools=""
  pnpm_packages=""
  system_packages=""
  manual=""
  pending=""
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

  # Plans the tools that the planned installers and requires lists need, until
  # no new tool is added.
  while [ -n "${pending}" ]; do
    # Tool names contain no spaces.
    # shellcheck disable=SC2086
    set -- ${pending}
    pending=""
    need "${@}"
  done
  mise_ready=true
  case " ${manual} " in *" mise "*) mise_ready=false ;; esac
  pnpm_ready=true
  case " ${manual} " in *" pnpm "* | *" node "*) pnpm_ready=false ;; esac
  if ! "${mise_ready}"; then
    case " ${wanted} " in *" pnpm "* | *" node "*) pnpm_ready=false ;; esac
  fi

  if [ -n "${manual}" ]; then
    say "Install by hand:"
    for tool in ${manual}; do say "  ${tool}: $(tool_os_field "${tool}" ".url")"; done
  fi
  later=""
  if [ -n "${mise_packages}" ] && ! "${mise_ready}"; then
    later="${later}$(mise_command)
"
    mise_packages=""
  fi
  if [ -n "${pnpm_packages}" ] && ! "${pnpm_ready}"; then
    later="${later}$(pnpm_command)
"
    pnpm_packages=""
  fi
  ready_scripts=""
  for tool in ${late_scripts}; do
    if blocked "${tool}"; then
      later="${later}$(tool_field "${tool}" ".script")
"
    else
      ready_scripts="${ready_scripts} ${tool}"
    fi
  done
  late_scripts="${ready_scripts}"
  if [ -n "${later}" ]; then
    say "Then run:"
    say "${later}" | sed '/^$/d; s/^/  /'
  fi
  if [ -z "${scripts}${mise_packages}${pnpm_packages}${late_scripts}${system_packages}" ]; then return 1; fi

  say "Commands:"
  if [ -n "${system_packages}" ]; then say "  $(manager_command)${system_packages}"; fi
  for tool in ${scripts}; do say "  $(tool_field "${tool}" ".script")"; done
  if [ -n "${mise_packages}" ]; then say "  $(mise_command)"; fi
  if [ -n "${pnpm_packages}" ]; then say "  $(pnpm_command)"; fi
  for tool in ${late_scripts}; do say "  $(tool_field "${tool}" ".script")"; done
  if "${dry_run}"; then return; fi
  confirm || return 1

  # Package names contain no spaces, and set -f stops glob expansion, so word
  # splitting is safe.
  # shellcheck disable=SC2046,SC2086
  if [ -n "${system_packages}" ]; then $(manager_command) ${system_packages}; fi
  # Scripts with a requires list run after mise and pnpm, which install what
  # they require.
  # shellcheck disable=SC2086
  run_scripts ${scripts}
  # shellcheck disable=SC2086
  if [ -n "${mise_packages}" ]; then MISE_EXPERIMENTAL=1 mise use -g ${mise_packages}; fi
  # shellcheck disable=SC2086
  if [ -n "${pnpm_packages}" ]; then pnpm add -g ${pnpm_packages}; fi
  # shellcheck disable=SC2086
  run_scripts ${late_scripts}

  failed=""
  hidden=""
  for tool in ${wanted}; do
    if ! installed "${tool}"; then
      failed="${failed} ${tool}"
    elif ! installed "${tool}" "${shell_path}"; then
      hidden="${hidden} ${tool}"
    fi
  done
  if [ -n "${hidden}" ]; then
    say "Not on your PATH yet:${hidden}. Add ${user_bin} to PATH and activate mise in your shell: https://mise.jdx.dev/getting-started.html"
  fi
  if [ -n "${failed}" ]; then
    say "Still missing:${failed}"
    return 1
  fi
  say "Installed:${wanted}"
}

action=""
names=""
dry_run=false
prefer_system=false
for arg do
  case "${arg}" in
    --dry-run) dry_run=true ;;
    --system) prefer_system=true ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*) die "Unknown option: ${arg}" ;;
    *)
      if [ -z "${action}" ]; then
        action="${arg}"
      else
        names="${names} ${arg}"
      fi
      ;;
  esac
done
case "${action}" in
  check)
    if "${dry_run}" || "${prefer_system}"; then die "--dry-run and --system are only for install."; fi
    ;;
  install)
    if [ -z "${names}" ]; then
      usage >&2
      exit 2
    fi
    ;;
  help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
# Tool and group names contain no spaces, and set -f stops glob expansion.
# shellcheck disable=SC2086
set -- ${names}

manager=$(detect_manager)

# deps.json cannot be read without jq, so jq is installed first.
if ! has jq; then
  if [ "${action}" = check ]; then die "Missing jq, which reads deps.json. Run: ${root}/deps.sh install jq"; fi
  if "${prefer_system}" && [ -n "${manager}" ]; then
    jq_commands="$(manager_command) ${bootstrap_jq_package}"
  elif has mise; then
    jq_commands="mise use -g ${bootstrap_jq_package}"
  elif has curl; then
    jq_commands="${bootstrap_mise_script}
mise use -g ${bootstrap_jq_package}"
  elif [ -n "${manager}" ]; then
    jq_commands="$(manager_command) ${bootstrap_jq_package}"
  else
    die "Install mise first, then run this again: https://mise.jdx.dev/installing-mise.html"
  fi
  say "jq is needed to read deps.json. Commands:"
  say "${jq_commands}" | sed 's/^/  /'
  if "${dry_run}"; then exit 0; fi
  confirm || exit 1
  sh -ec "${jq_commands}"
  has jq || die "jq is still missing."
fi

validate
"${action}" ${1+"${@}"}
