#!/usr/bin/env sh

# Sets the git identity of each repository from its remote host, using
# local/identities.json.
# Usage: ./identity.sh install [--dry-run]
#        ./identity.sh check [<dir>]
# install: applies local/identities.json to the global git config when it
# differs, and prints ok otherwise. Safe to rerun. If the file is missing, asks
# for each identity in a terminal and writes it first. Optional: provide
# --dry-run to print the result without writing anything.
# check: exits 1 if the identity or signing setup of the repository in <dir> does
# not match its remote host. Optional: provide <dir> to check a repository other
# than the current folder. Prints no identity details.

set -eu

root=$(cd -- "$(dirname -- "${0}")" && pwd -P)
config="${root}/local/identities.json"
identities_dir="${XDG_CONFIG_HOME:-${HOME}/.config}/git/identities"
global_config="${GIT_CONFIG_GLOBAL:-${HOME}/.gitconfig}"
backup="${global_config}.identity-backup"

say() { printf '%s\n' "${*}"; }
die() {
  printf '%s\n' "${*}" >&2
  exit 2
}
usage() {
  say "Usage: identity.sh install [--dry-run]"
  say "       identity.sh check [<dir>]"
}
has() { command -v "${1}" >/dev/null 2>&1; }
mismatch() {
  printf '%s\n' "Identity mismatch. Ask the user before you commit, tag, or push." >&2
  exit 1
}

# Prints the answer to prompt ${1}, or default ${2} when the answer is empty.
ask() {
  if [ -n "${2}" ]; then
    printf '%s [%s]: ' "${1}" "${2}" >&2
  else
    printf '%s: ' "${1}" >&2
  fi
  answer=""
  read -r answer || die "No answer. Nothing written."
  printf '%s\n' "${answer:-${2}}"
}

# Prints the answer to prompt ${1}, asking again until it is not empty.
ask_required() {
  while :; do
    value=$(ask "${1}" "${2}")
    if [ -n "${value}" ]; then break; fi
    say "This value is required." >&2
  done
  printf '%s\n' "${value}"
}

field() { jq -r --arg l "${1}" ".identities[\$l]${2} // empty" "${config}"; }
labels() { jq -r '.identities | keys_unsorted[]' "${config}"; }

validate() {
  if [ ! -f "${config}" ]; then die "Missing ${config}. Run: ${root}/identity.sh install"; fi
  problems=$(jq -r '
    if (.identities | type) != "object" or (.identities | length) == 0 then
      "identities must be an object with at least one identity"
    else
      (.identities | to_entries[] | .key as $l | .value
        | (if ($l | test("^[A-Za-z0-9_-]+$") | not) then "\($l): use only letters, digits, -, and _ in a label" else empty end),
          (if (.hosts | type) != "array" or (.hosts | length) == 0 then "\($l): hosts must list at least one host" else empty end),
          (if (.name // "") == "" then "\($l): name is empty" else empty end),
          (if (.email // "") == "" then "\($l): email is empty" else empty end)),
      ([.identities[].hosts[]] | group_by(.) | map(select(length > 1) | .[0]) | .[]
        | "host \(.) is in more than one identity"),
      (if .default != null and .identities[.default] == null then "default \(.default) is not an identity" else empty end)
    end' "${config}" 2>/dev/null) || die "${config} is not valid JSON."
  if [ -n "${problems}" ]; then die "${config}: ${problems}"; fi
}

# Asks for each identity and writes local/identities.json.
init() {
  if [ ! -t 0 ]; then die "Missing ${config}. Run ${root}/identity.sh install in a terminal to create it."; fi
  say "No ${config} yet. Enter each identity. Press Enter to accept a suggestion."
  suggest_name=$(git config --global user.name || true)
  suggest_email=$(git config --global user.email || true)
  suggest_key=$(git config --global user.signingkey || true)
  identities='{}'
  first=""
  while :; do
    label=$(ask_required "Label (e.g., personal, work)" "")
    hosts=$(ask_required "Remote hosts, separated by spaces (e.g., github.com)" "")
    name=$(ask_required "user.name" "${suggest_name}")
    email=$(ask_required "user.email" "${suggest_email}")
    key=$(ask "SSH signing key (a .pub path), or - for no signing" "${suggest_key:--}")
    identities=$(printf '%s' "${identities}" | jq --arg l "${label}" --arg h "${hosts}" \
      --arg n "${name}" --arg e "${email}" --arg k "${key}" '.[$l] = {
        hosts: ($h | split(" ") | map(select(. != ""))),
        name: $n,
        email: $e,
        signingkey: (if $k == "-" or $k == "" then null else $k end)
      }')
    if [ -z "${first}" ]; then first="${label}"; fi
    suggest_name=""
    suggest_email=""
    suggest_key=""
    case $(ask "Add another identity? [y/N]" "") in y | Y | yes) ;; *) break ;; esac
  done
  default=null
  case $(ask "Refuse commits in repositories whose host matches no identity? [Y/n]" "") in
    n | N | no) default=$(ask "Label to use for those repositories" "${first}") ;;
  esac
  json=$(printf '%s' "${identities}" | jq --arg d "${default}" \
    '{default: (if $d == "null" then null else $d end), identities: .}')
  say "${json}"
  case $(ask "Write this to ${config}? [y/N]" "") in y | Y | yes) ;; *) die "Nothing written." ;; esac
  mkdir -p -- "${root}/local"
  (umask 077 && say "${json}" >"${config}.new")
  mv -- "${config}.new" "${config}"
  if ! (validate); then
    mv -- "${config}" "${config}.rejected"
    die "Saved the rejected answers to ${config}.rejected. Fix them, rename the file to ${config}, and run install again."
  fi
}

# Prints the host of remote URL ${1}, or nothing for a local path.
host_of() {
  case "${1}" in
    *://*)
      rest=${1#*://}
      rest=${rest#*@}
      say "${rest%%[:/]*}"
      ;;
    /* | .*) ;;
    *:*)
      rest=${1#*@}
      say "${rest%%:*}"
      ;;
  esac
}

# Writes the global git config and identity files for local/identities.json into
# folder ${1}. Include paths point to the live identities folder.
stage() {
  staged_config="${1}/gitconfig"
  staged_dir="${1}/identities"
  if [ -f "${global_config}" ]; then cp -- "${global_config}" "${staged_config}"; else : >"${staged_config}"; fi
  mkdir -p -- "${staged_dir}"

  # Removes the includes and keys from an earlier run, then writes them again.
  git config -f "${staged_config}" --get-regexp '^include(if\..*)?\.path$' 2>/dev/null | while read -r key value; do
    case "${value}" in
      "${identities_dir}"/*) git config -f "${staged_config}" --unset-all --fixed-value "${key}" "${value}" ;;
    esac
  done
  for key in user.name user.email user.signingkey user.useConfigOnly gpg.format commit.gpgsign tag.gpgsign; do
    git config -f "${staged_config}" --unset-all "${key}" || true
  done

  default=$(jq -r '.default // empty' "${config}")
  if [ -n "${default}" ]; then
    git config -f "${staged_config}" --add include.path "${identities_dir}/${default}.gitconfig"
  else
    git config -f "${staged_config}" user.useConfigOnly true
  fi
  for label in $(labels); do
    file="${staged_dir}/${label}.gitconfig"
    printf '%s\n' "# Written by identity.sh from local/identities.json. Edit that file, then run identity.sh install." >"${file}"
    git config -f "${file}" user.name "$(field "${label}" .name)"
    git config -f "${file}" user.email "$(field "${label}" .email)"
    key=$(field "${label}" .signingkey)
    if [ -n "${key}" ]; then
      git config -f "${file}" user.signingkey "${key}"
      git config -f "${file}" gpg.format ssh
      git config -f "${file}" commit.gpgsign true
      git config -f "${file}" tag.gpgsign true
    else
      git config -f "${file}" commit.gpgsign false
      git config -f "${file}" tag.gpgsign false
    fi
    for host in $(field "${label}" '.hosts[]'); do
      for pattern in "https://${host}/**" "https://*@${host}/**" "*@${host}:*" "*@${host}:*/**" \
        "ssh://*@${host}/**" "ssh://*@${host}:*/**"; do
        git config -f "${staged_config}" --add "includeIf.hasconfig:remote.*.url:${pattern}.path" \
          "${identities_dir}/${label}.gitconfig"
      done
    done
  done
}

# Applies local/identities.json when it differs from the live git config.
# Optional: provide --dry-run as ${1} to print the result without writing.
apply() {
  validate
  tmp=$(mktemp -d)
  stage "${tmp}"
  if cmp -s "${tmp}/gitconfig" "${global_config}" && diff -r "${tmp}/identities" "${identities_dir}" >/dev/null 2>&1; then
    rm -rf -- "${tmp}"
    say "  ok ${global_config}"
    say "  ok ${identities_dir}"
    return
  fi
  if [ "${1:-}" = "--dry-run" ]; then
    rm -rf -- "${tmp}"
    say "  [dry-run] update ${global_config} and ${identities_dir}"
    return
  fi
  if [ ! -e "${backup}" ] && [ -f "${global_config}" ]; then
    cp -- "${global_config}" "${backup}"
    say "  backed up ${global_config} -> ${backup}"
  fi
  # Writes through cat so a symlinked config keeps its link and permissions.
  cat -- "${tmp}/gitconfig" >"${global_config}"
  rm -rf -- "${identities_dir}"
  mkdir -p -- "$(dirname -- "${identities_dir}")"
  cp -R -- "${tmp}/identities" "${identities_dir}"
  rm -rf -- "${tmp}"
  say "  updated ${global_config} and ${identities_dir}"
  if [ -n "${default}" ]; then
    say "  repositories with no matching host use ${default}"
  else
    say "  git refuses to commit in repositories with no matching host"
  fi
}

check() {
  dir="${1:-.}"
  validate
  git -C "${dir}" rev-parse --git-dir >/dev/null 2>&1 || die "Not a git repository: ${dir}"
  label=""
  for url in $(git -C "${dir}" remote -v | awk '{ print $2 }' | sort -u); do
    host=$(host_of "${url}")
    if [ -z "${host}" ]; then continue; fi
    match=$(jq -r --arg h "${host}" '.identities | to_entries[] | select(.value.hosts | index($h)) | .key' "${config}")
    if [ -z "${match}" ]; then continue; fi
    if [ -n "${label}" ] && [ "${label}" != "${match}" ]; then mismatch; fi
    label="${match}"
  done
  if [ -z "${label}" ]; then label=$(jq -r '.default // empty' "${config}"); fi
  if [ -z "${label}" ]; then mismatch; fi

  if [ "$(git -C "${dir}" config user.name || true)" != "$(field "${label}" .name)" ]; then mismatch; fi
  if [ "$(git -C "${dir}" config user.email || true)" != "$(field "${label}" .email)" ]; then mismatch; fi
  key=$(field "${label}" .signingkey)
  signing=$(git -C "${dir}" config --type=bool commit.gpgsign || echo false)
  if [ -n "${key}" ]; then
    if [ "${signing}" != true ] || [ "$(git -C "${dir}" config user.signingkey || true)" != "${key}" ]; then mismatch; fi
  elif [ "${signing}" = true ]; then
    mismatch
  fi
  say "Identity ok."
}

case "${1:-}" in
  install | check) ;;
  -h | --help | help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
has jq || die "Missing jq, which reads local/identities.json. Run: ${root}/deps.sh install jq"
has git || die "Missing git. Run: ${root}/deps.sh install git"

case "${1}" in
  install)
    case "${2:-}" in
      "" | --dry-run) ;;
      *) die "Unknown option: ${2}" ;;
    esac
    if [ ! -f "${config}" ] && [ "${2:-}" = "--dry-run" ]; then
      say "  [dry-run] ask for each identity in a terminal, then write ${config}"
      say "  [dry-run] apply ${config} to ${global_config} and ${identities_dir}"
      exit 0
    fi
    if [ ! -f "${config}" ]; then init; fi
    apply "${2:-}"
    ;;
  check)
    shift
    check "${@}"
    ;;
esac
