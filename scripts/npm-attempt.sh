#!/usr/bin/env bash
# Internal helper: always launched by run_with_source_fallback under GNU timeout.
set -Eeuo pipefail

# mise may exit on TERM while npm still cleans the shared prefix. Stay alive
# through timeout's grace period so its group KILL runs before another attempt.
# Exiting here would cancel that pending KILL and leave npm running unattended.
trap 'trap "" TERM; while :; do sleep 1; done' TERM
npm_install_checked "$@"
