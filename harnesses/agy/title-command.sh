#!/bin/bash
set -euo pipefail

title=$(jq -r '.conversation_title // empty' 2>/dev/null || true)
if [ -n "${title}" ]; then
  printf 'AGY | %s\n' "${title}"
else
  printf 'AGY | new\n'
fi
