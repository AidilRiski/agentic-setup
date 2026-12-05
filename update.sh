#!/usr/bin/env sh

# Bumps pins in vendor.lock to the HEAD of each upstream default branch.
# Usage: ./update.sh [<name>...]
# Optional: provide one or more <name> values to update only those entries.
# Review the change with `git diff vendor.lock`, then run install.sh to check out the new pins.

set -eu

export GIT_TERMINAL_PROMPT=0
unset GIT_ASKPASS

root=$(cd -- "$(dirname -- "${0}")" && pwd)
lock="${root}/vendor.lock"
only=" ${*} "
tmp=$(mktemp "${lock}.XXXXXX")
trap 'rm -f -- "${tmp}"' EXIT

while IFS= read -r line || [ -n "${line}" ]; do
  case "${line}" in
    '' | '#'*)
      printf '%s\n' "${line}" >>"${tmp}"
      continue
      ;;
  esac

  # Fields: <name> <git-url> <commit-sha> [<sparse-path>]
  read -r name url sha _ <<EOF
${line}
EOF

  if [ "${only}" != "  " ] && ! printf '%s' "${only}" | grep -q " ${name} "; then
    printf '%s\n' "${line}" >>"${tmp}"
    continue
  fi

  latest=$(git ls-remote "${url}" HEAD | cut -f1)
  if [ -z "${latest}" ]; then
    echo "${name}: could not read HEAD from ${url}" >&2
    exit 1
  fi

  if [ "${sha}" = "${latest}" ]; then
    echo "${name}: up to date ($(printf '%.7s' "${sha}"))"
    printf '%s\n' "${line}" >>"${tmp}"
  else
    echo "${name}: $(printf '%.7s' "${sha}") -> $(printf '%.7s' "${latest}")"
    printf '%s\n' "${line}" | sed "s/${sha}/${latest}/" >>"${tmp}"
  fi
done <"${lock}"

cat -- "${tmp}" >"${lock}"
