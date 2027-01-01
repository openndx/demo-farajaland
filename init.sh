#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Lanka Software Foundation

# Master script to run FUDI, the NDX infrastructure and the member services
# Usage: ./init.sh
#
# Environment Variables:
#   CLEAN_START - Controls volume cleanup behavior (default: true)
#                 true:  Removes Docker volumes on exit (fresh start every time)
#                 false: Preserves Docker volumes (faster restarts, keeps data)
#
# Examples:
#   ./init.sh                    # Default: Clean volumes on exit
#   CLEAN_START=false ./init.sh  # Preserve data between runs

set -e

echo "=== Starting script at $(date) ==="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Directories
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NDX_DIR="${SCRIPT_DIR}/ndx"
FUDI_DIR="${SCRIPT_DIR}/fudi"
MEMBERS_DIR="${SCRIPT_DIR}/members"

# Settings shared with Docker Compose, read from ndx/.env or fudi/.env (a
# variable set in the shell overrides them). The secrets must match what Compose
# gives ThunderID and the OpenNDX services, so this script must not keep its own
# copies.
. "${SCRIPT_DIR}/scripts/settings.sh"
setting IDP_PORT 8090
setting IDP_ISSUER "http://localhost:${IDP_PORT}"
setting DB_USER exchange
setting CONSENT_PORTAL_URL http://localhost:5173
setting ADMIN_CLI_SECRET 1234
setting PASSPORT_CLIENT_SECRET 1234
setting FUDI_URL http://localhost:8091
setting MOCK_USER_PASSWORD 'Abc12#45' "${FUDI_DIR}/.env"
setting PASSPORT_APP_PORT 3000
setting GATEWAY_PORT 9081
setting GATEWAY_ADMIN_PORT 9180

# Function to print colored messages
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Function to log errors with context
log_error() {
    local line_number=$1
    local command=$2
    local exit_code=$3
    print_error "Command failed at line $line_number with exit code $exit_code"
    print_error "Failed command: $command"
    print_error "Error occurred at $(date)"
}

# Function to cleanup on exit
cleanup() {
    local exit_code=$?

    # Preventing infinite loop when exiting by disabling traps.
    trap - INT TERM EXIT

    # Exit codes 130 (SIGINT/Ctrl+C) and 143 (SIGTERM) are normal user-initiated stops
    if [ $exit_code -ne 0 ] && [ $exit_code -ne 130 ] && [ $exit_code -ne 143 ]; then
        print_error "Script failed with exit code: $exit_code"
    fi

    print_info "Stopping all services..."

    # run-member-services.sh starts the member services with `docker run`,
    # outside Compose, so `docker compose down` below leaves them running.
    # A failure here must not skip the Compose teardown.
    print_info "Stopping member services..."
    bash "$MEMBERS_DIR/run-member-services.sh" stop ||
        print_warning "Could not stop the member services. Run ./members/run-member-services.sh stop"

    # Remove volumes based on CLEAN_START environment variable
    # Set CLEAN_START=false to preserve data between runs
    local compose_down=(docker compose down)
    if [ "${CLEAN_START:-true}" = "true" ]; then
        print_info "Removing volumes (set CLEAN_START=false to preserve data)..."
        compose_down+=(-v)
    else
        print_info "Preserving volumes..."
    fi

    # Stop docker compose services. A failure to stop FUDI must not leave the
    # NDX running.
    print_info "Stopping FUDI..."
    (cd "$FUDI_DIR" && "${compose_down[@]}") ||
        print_warning "Could not stop FUDI. Run docker compose down in $FUDI_DIR"
    print_info "Stopping NDX infrastructure services..."
    cd "$NDX_DIR"
    "${compose_down[@]}"

    print_success "All services stopped"
    exit $exit_code
}

# Set trap to cleanup on exit and capture errors
trap cleanup INT TERM EXIT
trap 'log_error ${LINENO} "$BASH_COMMAND" $?' ERR

# Check if docker is running
if ! docker info > /dev/null 2>&1; then
    print_error "Docker is not running. Please start Docker and try again."
    exit 1
fi

# Check that Docker Compose v2 (`docker compose`) is available
if ! docker compose version > /dev/null 2>&1; then
    print_error "Docker Compose v2 ('docker compose') is not installed."
    echo "  - Docker Desktop includes it"
    echo "  - Linux: install the Compose plugin, see https://docs.docker.com/compose/install/linux/"
    exit 1
fi

# Check Whether jq is installed
if ! command -v jq &> /dev/null; then
    print_error "Error: 'jq' is not installed."
    print_error "This script requires jq to parse JSON responses."
    echo "  - macOS: brew install jq"
    echo "  - Ubuntu: sudo apt-get install jq"
    exit 1
fi

# Known ThunderID 1.1.2 issue: it HTML-escapes the password typed at sign-in
# (& becomes &amp;) but stores a password it imports as given, so the demo
# citizens cannot sign in if MOCK_USER_PASSWORD contains & < > ' or ". The
# password itself is fine, so warn rather than refuse it.
warn_mock_user_password() {
    case "$MOCK_USER_PASSWORD" in
        *[\&\<\>\'\"]*)
            print_warning "MOCK_USER_PASSWORD contains & < > ' or \". Because of a ThunderID 1.1.2 issue, the demo citizens cannot sign in with it (see fudi/README.md)."
            ;;
    esac
}
warn_mock_user_password

print_info "Starting OpenNDX Farajaland - All Services"
print_info "==========================================="
echo ""

# Show cleanup behavior
if [ "${CLEAN_START:-true}" = "true" ]; then
    print_info "Volume cleanup: Enabled (set CLEAN_START=false to preserve data)"
else
    print_info "Volume cleanup: Disabled (data will be preserved between runs)"
fi
echo ""


# Initialize Variables. init.sh runs on the host, so it reaches ThunderID at the
# published localhost:8090 port - no /etc/hosts entry and no host-IP detection are
# needed for this local-only stack.
export IDP_PORT
THUNDERID_URL=localhost:${IDP_PORT}

# FUDI holds the citizens' accounts and is not part of the NDX, so it has a
# Compose stack of its own. Its setup imports the demo citizens.
print_info "Starting FUDI, the citizens' identity provider (docker compose)..."
cd "$FUDI_DIR"
if ! docker compose up -d --wait --wait-timeout 180 fudi; then
    # Shown here because cleanup() removes the containers, and their logs.
    print_error "FUDI did not start. The end of its logs:"
    docker compose logs --tail 40
    exit 1
fi
print_success "FUDI is ready at $FUDI_URL"
echo ""

# Start NDX infrastructure services
print_info "Starting NDX infrastructure services (docker compose)..."
cd "$NDX_DIR"

if [ ! -f "compose.yml" ]; then
    print_error "compose.yml not found in ndx directory"
    exit 1
fi

# Start docker compose in detached mode
docker compose up -d

if [ $? -ne 0 ]; then
    print_error "Failed to start docker compose services"
    exit 1
fi

print_success "NDX infrastructure services started"
echo ""
print_info "Running services:"
print_info "  - API Gateway (ports ${GATEWAY_PORT}, ${GATEWAY_ADMIN_PORT})"
print_info "  - Policy Decision Point (port 8082)"
print_info "  - Consent Engine (port 8081)"
print_info "  - Orchestration Engine (port 4000)"
print_info "  - PostgreSQL (port 5432)"
echo ""

# Wait for infrastructure services to be ready
print_info "Waiting for infrastructure services to be ready..."
sleep 20

# Check if postgres is ready
print_info "Checking PostgreSQL health..."
for i in {1..30}; do
    if docker compose exec -T postgres pg_isready -U "$DB_USER" > /dev/null 2>&1; then
        print_success "PostgreSQL is ready"
        break
    fi
    if [ $i -eq 30 ]; then
        print_warning "PostgreSQL health check timeout, continuing anyway..."
    fi
    sleep 1
done

print_info "Checking ThunderID health..."

for i in $(seq 1 30); do
    # ThunderID's own convention: any HTTP response (including 401) means the
    # server is up - don't exit on curl failure, just retry.
    if STATUS_CODE=$(curl -o /dev/null -s -w "%{http_code}" --connect-timeout 5 --max-time 10 \
        http://"$THUNDERID_URL"/ 2>/dev/null); then

        if [ -n "$STATUS_CODE" ] && [ "$STATUS_CODE" != "000" ]; then
            print_success "ThunderID is ready (HTTP $STATUS_CODE)"
            break
        else
            print_info "ThunderID responded with HTTP $STATUS_CODE, retrying... ($i/30)"
        fi
    else
        print_info "ThunderID not reachable yet, retrying... ($i/30)"
    fi

    if [ "$i" -eq 30 ]; then
        print_error "ThunderID health check failed after 30 attempts"
        print_error "Please check if the ThunderID containers are running properly:"
        print_error "  docker compose -f $NDX_DIR/compose.yml logs thunderid thunderid-setup thunderid-db-init"
        print_error ""
        print_error "The script will now exit. Please resolve the issue and try again."
        exit 1
    fi

    sleep 2
done

# The Consent Portal client, CORS, the OE resource server, the Citizen user type
# and the sign-in through FUDI are infrastructure - provisioned declaratively at
# startup by thunderid-setup's in-process bootstrap
# (config/thunderid/bootstrap/*.yaml, see compose.yml). Nothing left for this
# script to POST for those; the client id below just has to agree with those
# files (see ndx/.env).
PORTAL_CLIENT_ID="CONSENT_PORTAL_APP"

print_success "ThunderID infra apps, CORS, and the OE resource server were already provisioned by thunderid-setup"
print_info "Consent Portal Client ID: $PORTAL_CLIENT_ID"
echo ""

# The passport app, by contrast, is a data-consumer application, not exchange
# infrastructure - in a real deployment it would be onboarded at runtime,
# after the exchange is already up, through whatever registration flow the
# exchange operator exposes. We register it the same way here: mint a
# system-scoped management token from admin-cli (created by
# config/thunderid/bootstrap/02-admin-cli.yaml), then POST its declarative
# resource file to ThunderID's authenticated /import API - the same
# import mechanism thunderid-setup itself uses internally, just invoked
# explicitly and after the fact rather than at boot. This is a convenience so
# trying the passport app doesn't require hand-crafting a REST payload; it is
# not a stand-in for the real (manual, admin-console/API) onboarding flow.
print_info "Registering the Passport Application data-consumer app..."
M2M_CLIENT_ID="passport-app"
M2M_CLIENT_SECRET="$PASSPORT_CLIENT_SECRET"

# The image-shipped "System" resource server's identifier (see
# config/thunderid/bootstrap/02-admin-cli.yaml's resourceServerId) - since 1.0.1,
# ThunderID requires client_credentials token requests to name a target resource
# explicitly via `resource`, unlike 0.48. This built-in resource's identifier
# is fixed at https://localhost:8090/mcp even when ThunderID serves HTTP;
# it is an OAuth audience string, not a URL this script connects to.
SYSTEM_RESOURCE_SERVER="https://localhost:8090/mcp"
ADMIN_TOKEN_RESPONSE=$(curl --silent -X POST http://"$THUNDERID_URL"/oauth2/token \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -u "ADMIN_CLI:$ADMIN_CLI_SECRET" \
  --data-urlencode "grant_type=client_credentials" \
  --data-urlencode "scope=system" \
  --data-urlencode "resource=${SYSTEM_RESOURCE_SERVER}")
ADMIN_TOKEN=$(echo "$ADMIN_TOKEN_RESPONSE" | jq -r '.access_token')

if [ "$ADMIN_TOKEN" = "null" ] || [ -z "$ADMIN_TOKEN" ]; then
    print_error "Failed to mint admin-cli management token"
    print_error "Response was: $ADMIN_TOKEN_RESPONSE"
    exit 1
fi

# Resolves a {{ .PLACEHOLDER }} template var by literal substitution (this
# file is imported directly via /import, which - unlike thunderid-setup's own
# bootstrap - does not apply SubstituteEnvironmentVariables), then POSTs the
# result to ThunderID's /import API using the admin token minted above.
thunderid_import_resource() {
    local LABEL="$1" YAML_FILE="$2" PLACEHOLDER="$3" VALUE="$4"
    local RESOLVED YAML_VALUE IMPORT_PAYLOAD IMPORT_RESPONSE IMPORT_FAILED

    # Insert the value as literal text, so a secret may contain any character
    # (sed would treat / and & specially). The placeholders sit inside
    # double-quoted YAML strings, so backslashes and double quotes are escaped.
    YAML_VALUE=${VALUE//\\/\\\\}
    YAML_VALUE=${YAML_VALUE//\"/\\\"}
    RESOLVED=$(cat "$YAML_FILE")
    RESOLVED=${RESOLVED//"$PLACEHOLDER"/"$YAML_VALUE"}
    IMPORT_PAYLOAD=$(jq -n --arg content "$RESOLVED" \
      '{content: $content, options: {upsert: true, continueOnError: false, target: "runtime"}}')
    IMPORT_RESPONSE=$(curl --silent -X POST http://"$THUNDERID_URL"/import \
      -H "Authorization: Bearer $ADMIN_TOKEN" \
      -H "Content-Type: application/json" \
      --data "$IMPORT_PAYLOAD")
    IMPORT_FAILED=$(echo "$IMPORT_RESPONSE" | jq -r '.summary.failed // "unknown"')

    if [ "$IMPORT_FAILED" = "0" ]; then
        print_success "${LABEL} registered successfully"
    else
        print_error "Failed to register ${LABEL} (HTTP response below)"
        print_error "Response: $IMPORT_RESPONSE"
        exit 1
    fi
}

thunderid_import_resource "Passport Application" \
    "$NDX_DIR/config/thunderid/data-consumers/passport-application.yaml" \
    "{{ .PASSPORT_CLIENT_SECRET }}" "$M2M_CLIENT_SECRET"
print_info "Passport Application Client ID: $M2M_CLIENT_ID"
echo ""

# The API gateway loads its routes from config/gateway/apis/ when it starts
# (see ndx/config/gateway/README.md). Wait until it serves them.
print_info "Checking API gateway readiness..."
for i in $(seq 1 30); do
    if curl -fsS -o /dev/null --connect-timeout 5 --max-time 10 \
        "http://localhost:${GATEWAY_PORT}/_gateway-health/ready" 2>/dev/null; then
        print_success "API gateway is ready on port ${GATEWAY_PORT}"
        break
    fi
    if [ "$i" -eq 30 ]; then
        print_error "API gateway is not ready after 30 attempts. Check its logs:"
        print_error "  docker compose -f $NDX_DIR/compose.yml logs gateway-controller api-gateway"
        exit 1
    fi
    sleep 2
done
echo ""


print_success "=========================================="
print_success "M2M Application Credentials"
print_success "=========================================="
print_info "Application Name: Passport Application"
print_info "Client ID:        $M2M_CLIENT_ID"
print_info "Client Secret:    $M2M_CLIENT_SECRET"
print_success "=========================================="
echo ""
print_info "Demo citizen in FUDI - Username: suresh"
print_info "Demo citizen in FUDI - Password: $MOCK_USER_PASSWORD"
print_info "More demo citizens, with the same password: fudi/bootstrap/demo-citizens.yaml"
warn_mock_user_password
echo ""

# Start member services
print_info "Starting member data source services..."
cd "$MEMBERS_DIR"

if [ ! -f "run-member-services.sh" ]; then
    print_error "run-member-services.sh not found in members directory"
    exit 1
fi

if [ ! -x "run-member-services.sh" ]; then
    print_info "Making run-member-services.sh executable..."
    chmod +x run-member-services.sh
fi

# Export M2M credentials for use by run-member-services.sh
export M2M_CLIENT_ID
export M2M_CLIENT_SECRET

# Run member services
./run-member-services.sh all

print_success "=========================================="
print_success "All services started successfully!"
print_success "=========================================="
echo ""

# Prompt user to access the passport application
echo ""
print_info "=========================================="
print_info "Next Step: Test Passport Application"
print_info "=========================================="
echo ""
print_info "Please open the passport application in your browser:"
print_info "  URL: http://localhost:${PASSPORT_APP_PORT}"
echo ""
print_info "Sign in to the Consent Portal, through FUDI, with:"
print_info "  Username:   suresh"
print_info "  Password:   $MOCK_USER_PASSWORD"
echo ""
print_info "This will allow you to provide consent for the application."
print_info "=========================================="
echo ""
print_warning "Press Ctrl+C to stop all services"

# Keep script running until interrupted
print_info "All services are running. Monitoring..."
while true; do
    sleep 60
done
