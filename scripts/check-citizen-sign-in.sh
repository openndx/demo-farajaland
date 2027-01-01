#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2027 Lanka Software Foundation

# Signs a demo citizen in to the Consent Portal, through FUDI, and to the
# passport app, with the requests a browser sends. Checks the access token each
# of them gets: its issuer, the app it is for, and the citizen's NIC. CI runs
# this check.
#
# FUDI and the NDX's ThunderID must be running; the portal and the app aren't
# needed. Needs curl and jq.
#
# Usage: scripts/check-citizen-sign-in.sh [username nic]
#        The default is suresh FL-4829105736.

set -euo pipefail

if [ $# -ne 0 ] && [ $# -ne 2 ]; then
    echo "Usage: $0 [username nic]" >&2
    exit 2
fi
username=${1:-suresh}
nic=${2:-FL-4829105736}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/settings.sh"
setting IDP_BASE_URL http://localhost:8090
setting IDP_ISSUER http://localhost:8090
setting CONSENT_PORTAL_CLIENT_ID CONSENT_PORTAL_APP
setting CONSENT_PORTAL_URL http://localhost:5173
setting FUDI_URL http://localhost:8091
setting MOCK_USER_PASSWORD 'Abc12#45' "$SCRIPT_DIR/../fudi/.env"
setting PASSPORT_APP_URL http://localhost:3000 "$SCRIPT_DIR/../fudi/.env"
PASSPORT_APP_CLIENT_ID=PASSPORT_APP # fudi/bootstrap/passport-app-client.yaml

# The example pair from RFC 7636, appendix B. A fixed pair is enough for a check.
PKCE_VERIFIER=dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk
PKCE_CHALLENGE=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM

# start_step TEXT: says which step runs; fail repeats it.
start_step() {
    step=$1
    echo "$step"
}

fail() {
    echo "FAILED: $step: $1" >&2
    exit 1
}

# post URL JSON: sends JSON and prints the response.
post() {
    curl -sS --max-time 10 -H 'Content-Type: application/json' --data "$2" "$1" ||
        fail "no answer from $1"
}

# field RESPONSE FILTER: prints a field of a response, or fails if it isn't
# there. ThunderID answers a failed step with HTTP 200 too, so the missing field
# is what shows the failure. The message leaves out data, the page's layout.
field() {
    jq -er "$2" <<< "$1" ||
        fail "$(jq -c 'del(.data)' <<< "$1" 2> /dev/null || echo "$1")"
}

# param NAME URL: prints a query parameter of a URL.
param() {
    sed -n "s/.*[?&]$1=\([^&]*\).*/\1/p" <<< "$2"
}

# open_sign_in URL [curl options]: opens an authorization URL. ThunderID
# redirects to its sign-in page, with the ids of this sign-in in the address.
# Sets auth_id and execution_id.
open_sign_in() {
    local page
    page=$(curl -sS --max-time 10 -o /dev/null -w '%{redirect_url}' -G "$@") ||
        fail "no answer from $1"
    auth_id=$(param authId "$page")
    execution_id=$(param executionId "$page")
    if [ -z "$auth_id" ] || [ -z "$execution_id" ]; then
        fail "redirected to '$page'"
    fi
}

# start_sign_in BASE_URL CLIENT_ID REDIRECT_URI SCOPE: starts a sign-in as an app
# in the browser does.
start_sign_in() {
    open_sign_in "$1/oauth2/authorize" \
        --data-urlencode "client_id=$2" \
        --data-urlencode "redirect_uri=$3" \
        --data-urlencode "response_type=code" \
        --data-urlencode "scope=$4" \
        --data-urlencode "state=check" \
        --data-urlencode "nonce=check" \
        --data-urlencode "code_challenge=$PKCE_CHALLENGE" \
        --data-urlencode "code_challenge_method=S256"
}

# finish_sign_in BASE_URL AUTH_ID FLOW_RESPONSE: completes a sign-in whose flow
# is done, and prints the authorization code ThunderID gives the client. It runs
# in $(...), where set -e is off, so each step exits by itself.
finish_sign_in() {
    local assertion response address
    assertion=$(field "$3" .assertion) || exit 1
    response=$(post "$1/oauth2/auth/callback" \
        "$(jq -n --arg authId "$2" --arg assertion "$assertion" '$ARGS.named')") || exit 1
    address=$(field "$response" .redirect_uri) || exit 1
    param code "$address" | grep . || fail "no code in '$address'"
}

# sign_in_at_fudi: signs the citizen in on the FUDI page that open_sign_in
# opened. Sets code to the authorization code.
sign_in_at_fudi() {
    local response challenge button
    response=$(post "$FUDI_URL/flow/execute" \
        "$(jq -n --arg executionId "$execution_id" '$ARGS.named')")
    challenge=$(field "$response" .challengeToken)
    button=$(field "$response" '.data.actions[0].ref')
    response=$(post "$FUDI_URL/flow/execute" \
        "$(jq -n --arg executionId "$execution_id" --arg challengeToken "$challenge" \
            --arg action "$button" --arg username "$username" --arg password "$MOCK_USER_PASSWORD" \
            '{$executionId, $challengeToken, $action, inputs: {$username, $password}}')")
    code=$(finish_sign_in "$FUDI_URL" "$auth_id" "$response")
}

# check_token BASE_URL ISSUER CLIENT_ID REDIRECT_URI: exchanges the code for an
# access token, and checks its claims.
check_token() {
    local response claims expected
    response=$(curl -sS --max-time 10 "$1/oauth2/token" \
        --data-urlencode "grant_type=authorization_code" \
        --data-urlencode "client_id=$3" \
        --data-urlencode "redirect_uri=$4" \
        --data-urlencode "code=$code" \
        --data-urlencode "code_verifier=$PKCE_VERIFIER") ||
        fail "no answer from $1/oauth2/token"
    claims=$(field "$response" .access_token |
        jq -cR 'split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | @base64d | fromjson | {iss, aud, nic}')
    expected=$(jq -cn --arg iss "$2" --arg aud "$3" --arg nic "$nic" '$ARGS.named')
    if [ "$claims" != "$expected" ]; then
        fail "expected $expected, got $claims"
    fi
    echo "OK: $claims"
}

start_step "The NDX's ThunderID sends the citizen to FUDI"
start_sign_in "$IDP_BASE_URL" "$CONSENT_PORTAL_CLIENT_ID" "$CONSENT_PORTAL_URL" "openid profile email"
ndx_auth_id=$auth_id
ndx_execution_id=$execution_id
response=$(post "$IDP_BASE_URL/flow/execute" \
    "$(jq -n --arg executionId "$ndx_execution_id" '$ARGS.named')")
ndx_challenge=$(field "$response" .challengeToken)
fudi_address=$(field "$response" .data.redirectURL)

start_step "$username signs in at FUDI"
open_sign_in "$fudi_address"
sign_in_at_fudi

start_step "The NDX's ThunderID accepts FUDI's sign-in"
response=$(post "$IDP_BASE_URL/flow/execute" \
    "$(jq -n --arg executionId "$ndx_execution_id" --arg challengeToken "$ndx_challenge" --arg code "$code" \
        '{$executionId, $challengeToken, inputs: {$code}}')")
code=$(finish_sign_in "$IDP_BASE_URL" "$ndx_auth_id" "$response")

start_step "The portal gets a token with the citizen's NIC"
check_token "$IDP_BASE_URL" "$IDP_ISSUER" "$CONSENT_PORTAL_CLIENT_ID" "$CONSENT_PORTAL_URL"

start_step "$username signs in at FUDI for the passport app"
start_sign_in "$FUDI_URL" "$PASSPORT_APP_CLIENT_ID" "$PASSPORT_APP_URL/apply" "openid profile email nic"
sign_in_at_fudi

start_step "The passport app gets a token with the citizen's NIC"
check_token "$FUDI_URL" "$FUDI_URL" "$PASSPORT_APP_CLIENT_ID" "$PASSPORT_APP_URL/apply"
