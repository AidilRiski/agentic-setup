#!/bin/bash
GREEN=$'\033[1;32m'
BLUE=$'\033[1;34m'
YELLOW=$'\033[0;33m'
GRAY=$'\033[0;37m'
RESET=$'\033[0m'

MAX_DIR_LEN=30
MAX_BRANCH_LEN=30

find_tty() {
    local pid=$$ tty=""
    while [ -n "${pid}" ] && [ "${pid}" -gt 1 ]; do
        tty=$(ps -o tty= -p "${pid}" 2>/dev/null | tr -d ' ')
        if [ -n "${tty}" ] && [ "${tty}" != "??" ] && [ -w "/dev/${tty}" ]; then
            printf '/dev/%s\n' "${tty}"
            return 0
        fi
        pid=$(ps -o ppid= -p "${pid}" 2>/dev/null | tr -d ' ')
    done
    return 1
}

input=$(cat)
cwd=$(echo "${input}" | jq -r '.workspace.current_dir // empty')
[ -z "${cwd}" ] && cwd=$(echo "${input}" | jq -r '.cwd // empty')
model=$(echo "${input}" | jq -r '.model.display_name // empty')
used_pct=$(echo "${input}" | jq -r '.context_window.used_percentage // empty')
in_tokens=$(echo "${input}" | jq -r '.context_window.total_input_tokens // 0')
out_tokens=$(echo "${input}" | jq -r '.context_window.total_output_tokens // 0')
cost_usd=$(echo "${input}" | jq -r '.cost.total_cost_usd // 0')
session_id=$(echo "${input}" | jq -r '.session_id // "default"')
transcript=$(echo "${input}" | jq -r '.transcript_path // empty')

SGD_RATE=1.29
cost_sgd=$(echo "${cost_usd} * ${SGD_RATE}" | bc -l)

# Per-turn cost tracking via state file
state_file="/tmp/claude_cost_state_${session_id}"
prompt_count=0
session_title=""
if [ -n "${transcript}" ] && [ -f "${transcript}" ]; then
    prompt_count=$(jq -s '[.[] | select(.type == "user" or .message.role == "user")] | length' "${transcript}" 2>/dev/null)
    [ -z "${prompt_count}" ] && prompt_count=0
    session_title=$(jq -rs '
      ([.[] | select(.type == "custom-title") | .customTitle] | last)
      // ([.[] | select(.type == "ai-title") | .aiTitle] | last)
      // empty
    ' "${transcript}" 2>/dev/null | tr -d '\r\n')
fi

# Set terminal tab title via parent PTY (customTitle takes precedence over aiTitle)
tty_dev=$(find_tty || true)
if [ -n "${tty_dev}" ]; then
    printf '\033]0;CC | %s\007' "${session_title:-new}" > "${tty_dev}" 2>/dev/null || true
fi

last_prompt_count=0 last_baseline=0 last_delta=0
if [ -f "${state_file}" ]; then
    read -r last_prompt_count last_baseline last_delta < "${state_file}"
fi

if [ "${prompt_count}" -gt "${last_prompt_count}" ]; then
    last_delta=$(echo "${cost_usd} - ${last_baseline}" | bc -l)
    last_baseline=${cost_usd}
    last_prompt_count=${prompt_count}
    echo "${last_prompt_count} ${last_baseline} ${last_delta}" > "${state_file}"
fi

delta_sgd=$(echo "${last_delta} * ${SGD_RATE}" | bc -l)

# Shorten home directory, then truncate if too long
if [[ "${cwd}" == "${HOME}"* ]]; then
    short_dir="~${cwd#${HOME}}"
else
    short_dir="${cwd}"
fi

if [ ${#short_dir} -gt ${MAX_DIR_LEN} ]; then
    IFS='/' read -ra parts <<< "${short_dir}"
    n=${#parts[@]}
    if [ ${n} -gt 3 ]; then
        short_dir="${parts[0]}/…/${parts[$((n-2))]}/${parts[$((n-1))]}"
    fi
fi

if [ ${#short_dir} -gt ${MAX_DIR_LEN} ]; then
    keep_start=$(( (MAX_DIR_LEN - 1) / 2 ))
    keep_end=$(( MAX_DIR_LEN - 1 - keep_start ))
    short_dir="${short_dir:0:${keep_start}}…${short_dir: -${keep_end}}"
fi

# Git branch
git_branch=""
if [ -n "${cwd}" ]; then
    branch=$(git -C "${cwd}" --no-optional-locks branch --show-current 2>/dev/null)
    if [ -n "${branch}" ]; then
        if [ ${#branch} -gt ${MAX_BRANCH_LEN} ]; then
            keep_start=$(( (MAX_BRANCH_LEN - 1) / 2 ))
            keep_end=$(( MAX_BRANCH_LEN - 1 - keep_start ))
            branch="${branch:0:${keep_start}}…${branch: -${keep_end}}"
        fi
        git_branch=" ${YELLOW}‹${branch}›${RESET}"
    fi
fi

# Build output — bira-inspired: user@host  ~/dir  ‹branch›  | model  ctx:%
user_host="$(whoami)@$(hostname -s)"
output="${GREEN}${user_host}${RESET} ${BLUE}${short_dir}${RESET}${git_branch}"

if [ -n "${model}" ]; then
    output="${output} ${GRAY}│ ${model}${RESET}"
fi

if [ -n "${used_pct}" ]; then
    output="${output} ctx:$(printf '%.0f' "${used_pct}")%"
fi

output="${output} ${GRAY}S\$$(printf '%.2f' "${cost_sgd}")${RESET}"
output="${output} ${GRAY}(+S\$$(printf '%.4f' "${delta_sgd}"))${RESET}"

echo "${output}"
