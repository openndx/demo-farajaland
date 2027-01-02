# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Lanka Software Foundation

# shellcheck shell=bash
# Reads settings from ndx/.env or fudi/.env, the files Docker Compose reads for
# the two stacks.
# Sourced by init.sh, members/run-member-services.sh and
# scripts/check-citizen-sign-in.sh, so a value changed in ndx/.env or fudi/.env
# reaches the containers and these scripts alike.
#
# Usage: . scripts/settings.sh; setting NAME default [env_file]
#
# setting sets NAME from the environment if it is set there, otherwise from
# env_file (ndx/.env unless one is given), otherwise to the given default. As in
# Docker Compose, a value in single or double quotes keeps everything between
# its quotes, and an unquoted value ends at " #" (an inline comment).

NDX_ENV_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/ndx/.env"

setting() {
    local name=$1 default=$2 env_file=${3:-$NDX_ENV_FILE} value=""
    if [ -n "${!name+x}" ]; then
        value=${!name}
    elif [ -f "$env_file" ]; then
        value=$(tr -d '\r' < "$env_file" | sed -n "s/^${name}=//p" | tail -n 1 |
            sed -E -e "s/^'([^']*)'.*\$/\\1/" -e 't' -e 's/^"([^"]*)".*$/\1/' -e 't' \
                -e 's/[[:space:]]+#.*$//' -e 's/[[:space:]]+$//')
    fi
    printf -v "$name" '%s' "${value:-$default}"
}
