# OpenNDX Farajaland – Setup Guide

This guide will help you set up and run the OpenNDX Farajaland reference implementation on your local machine.

The PDP, Consent Engine, Consent Portal and Orchestration Engine images are pinned
to OpenNDX **v0.7.0**. ThunderID is pinned to **1.1.1**, newer than the 1.0.1
that the OpenNDX v0.7.0 release uses.
The member services and the passport app run from images published to
`ghcr.io/openndx`; see [Member Images](#member-images).

## Prerequisites

Before you begin, ensure you have the following installed:

### Required Software

- **Docker** 20.10+ and **Docker Compose** 2.0+
  - [Install Docker Desktop](https://www.docker.com/products/docker-desktop/)
  - Ensure Docker daemon is running before proceeding

- **Git** for version control
  - [Install Git](https://git-scm.com/downloads)

- **jq** (JSON processor, required by init script)
  - macOS: `brew install jq`
  - Ubuntu/Debian: `sudo apt-get install jq`
  - Windows: Download from [stedolan/jq](https://stedolan.github.io/jq/download/)

### Optional Software (For Development)

The following are only required if you want to run and modify the data source services from source code:

- **Python** 3.11+ (for Civil Registry and Vehicle Registry data source development)
  - [Install Python](https://www.python.org/downloads/)
  - Recommended: Use `pyenv` or `conda` for version management

- **Ballerina** 2201.13.1 (for Identity Registry data source development; the
  pinned dependencies need 2201.13 or later)
  - [Install Ballerina](https://ballerina.io/downloads/)
  - Not needed to build the images: `./members/run-member-services.sh build`
    compiles the Ballerina services inside Docker

- **Node.js** 18+ (for client application development)
  - [Install Node.js](https://nodejs.org/)

### System Requirements

- **RAM**: Minimum 4GB available (8GB recommended)
- **Disk Space**: At least 10GB free
- **Ports**: Ensure the following host ports are available (see
  [Production Mapping](#production-mapping) for why each is open):
  - **Exchange**
    - `9081` - API gateway, the public entry point (`GATEWAY_PORT` in `ndx/.env`)
    - `9443` - API gateway's HTTPS listener, used when `GATEWAY_HTTPS_ENABLED` is
      true (`GATEWAY_HTTPS_PORT` in `ndx/.env`)
    - `9180` - API gateway's management API, on `127.0.0.1` only (`GATEWAY_ADMIN_PORT` in `ndx/.env`)
    - `3001` - Audit logs API, on `127.0.0.1` only (`AUDIT_SERVICE_PORT` in `ndx/.env`)
    - `8090` - FUDI (ThunderID), on `127.0.0.1` only
    - `5173` - Consent Portal (Frontend), on `127.0.0.1` only
  - **Member Services**, each set in `ndx/.env` (see [Member Images](#member-images))
    - `8080` - Civil Registry API (`CIVIL_REGISTRY_PORT`)
    - `9090` - Identity Registry API (`IDENTITY_REGISTRY_PORT`)
    - `9091` - Identity Registry Adapter (`IDENTITY_REGISTRY_ADAPTER_PORT`)
    - `3000` - Passport Application (Frontend) (`PASSPORT_APP_PORT`)

## Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/openndx/demo-farajaland.git
cd demo-farajaland
```

### 2. Hostname Resolution (No Action Needed)

No `/etc/hosts` changes are needed: [ThunderID's README](ndx/config/thunderid/README.md#how-it-runs)
explains why.

### 3. Make the Initialization Script Executable

```bash
chmod +x init.sh
```

### 4. Run the Initialization Script

The `init.sh` script automates the entire setup process:

```bash
./init.sh
```

**Settings:** `init.sh`, `members/run-member-services.sh` and Docker Compose
all read `ndx/.env`, so a credential changed there (for example
`ADMIN_CLI_SECRET`, `PASSPORT_CLIENT_SECRET` or `MOCK_USER_PASSWORD`) reaches
ThunderID, the OpenNDX services and the scripts alike, and so does a member
service's port (the `*_PORT` settings). A variable
set in your shell overrides `ndx/.env` for one run. Secrets
may contain characters such as `/`, `&` and `#`; quote a value that contains
` #`, which otherwise starts a comment. Avoid `$` (Docker Compose expands it)
and `"` or `\` (ThunderID inserts some secrets into quoted YAML).

> **Known ThunderID 1.1.1 issue:** the demo citizen can't sign in if
> `MOCK_USER_PASSWORD` contains `&`, `<`, `>`, `'` or `"`; see
> [ThunderID's README](ndx/config/thunderid/README.md#passwords-thunderid-111-cant-sign-in-with).

**Volume Cleanup Behavior:**

By default, the script removes Docker volumes when you stop it (Ctrl+C). This ensures a fresh start every time and prevents schema mismatch errors.

If you want to preserve data between runs for faster development, set `CLEAN_START=false`:

```bash
# Default: Volumes are removed on exit (recommended)
./init.sh

# Preserve volumes and data between runs
CLEAN_START=false ./init.sh
```

**When to preserve volumes:**
- During active development to keep test data
- When you need faster restarts without re-initializing the database

**When to remove volumes (default):**
- First-time setup
- After changing database schemas
- When encountering database-related errors

**What the script does:**

1. ✅ Checks if Docker is running
2. ✅ Starts NDX infrastructure services via Docker Compose:
   - API gateway (WSO2 API Platform), with its routes from
     `ndx/config/gateway/apis/` (see [API Gateway](#api-gateway))
   - PostgreSQL, with one database per service, set up by the one-shot
     `migrate` service (see [Database Migrations](#database-migrations))
   - Orchestration Engine
   - Consent Engine
   - Policy Decision Point
   - ThunderID (with the Consent Portal's SPA client, CORS and the
     Orchestration Engine's resource server provisioned automatically as part
     of its own startup - see `ndx/config/thunderid/bootstrap/`)
3. ✅ Waits for services to be healthy
4. ✅ Registers the Passport Application (a data-consumer app) and a demo
   citizen user - unlike the infra apps above, these happen as explicit
   runtime steps (minting an admin token and calling ThunderID's `/import`
   API), since onboarding a data-consumer application or a citizen is meant
   to happen after the exchange is already up, not as part of its own boot
   sequence (see `ndx/config/thunderid/data-consumers/` and
   `ndx/config/thunderid/demo-citizens/`)
5. ✅ Waits until the API gateway serves its routes
6. ✅ Starts member data source services:
   - Civil Registry API (Python/FastAPI)
   - Identity Registry Adapter (Ballerina)
7. ✅ Starts client applications:
   - Passport Application Frontend (http://localhost:3000)
   - Consent Portal Frontend (http://localhost:5173)
8. ✅ **Displays Passport Application credentials and next steps**

**The entire setup process is now fully automated - no manual steps required!**

### 5. Verify the Setup

The script prints the passport app's credentials and the demo citizen, starts
the member services, and ends with:

```
==========================================
All services started successfully!
==========================================

==========================================
Next Step: Test Passport Application
==========================================

Please open the passport application in your browser:
  URL: http://localhost:3000

Login with the following credentials:
  Username:   suresh
  Password:   Abc12#45

This will allow you to provide consent for the application.
==========================================

Press Ctrl+C to stop all services
All services are running. Monitoring...
```

**Important Notes:**

1. **Passport app credentials**: the passport app's client ID is `passport-app`
   and its secret is `PASSPORT_CLIENT_SECRET` from `ndx/.env`. A consumer app
   exchanges them for a token at the gateway's `http://localhost:9081/oauth2/token`.

2. **Automatically Created User**: The script automatically creates a mock user for testing:
   - **Username**: `suresh`, the citizen whose NIC is `FL-4829105736` (a NIC is
     `FL-` and 10 digits)
   - **Password**: `Abc12#45`

3. **Access Points**:
   - **Passport Application**: `http://localhost:3000` - Main application for testing consent flows
   - **Consent Portal**: `http://localhost:5173` - Standalone consent management interface
   - **API Gateway**: `http://localhost:9081/public/graphql` - Public GraphQL endpoint
     (POST, with a token; see [API Gateway](#api-gateway))
   - **Audit Logs API**: `http://localhost:3001/api/audit-logs` - Query audit logs,
     from this machine only. The audit service requires its API key,
     `ARGUS_API_KEY` from `ndx/.env`, in an `X-API-Key` header:
     `curl -H 'X-API-Key: test-audit-token' http://localhost:3001/api/audit-logs`

4. **Keep Running**: The script will continue running and monitoring services. Press `Ctrl+C` when you want to stop all services.

## End-to-End Upgrade Test

### Start the stack

From the repository root, start Docker Desktop, then run:

```bash
CLEAN_START=false ./init.sh
```

Keep this terminal running. `CLEAN_START=false` preserves data when you stop the
script. If you have volumes from an older installation, follow
[Upgrading an Existing Environment](#upgrading-an-existing-environment) first;
its reset command deletes local database data. Use a private browser window for
this test to avoid stale login sessions.

In another terminal, from the repository root:

```bash
docker compose -f ndx/compose.yml ps -a
curl -sS http://localhost:3000/api/health
```

Expected: the OpenNDX services are running and healthy, the two ThunderID init/setup
containers have exited with code 0, and the passport health endpoint returns
`"status":"ok"`.

Open `http://localhost:8090` to check that ThunderID is reachable.
Allow popups from `http://localhost:3000` so the passport app can open consent requests.

### Test the browser flow

1. Open `http://localhost:3000/login` directly. This is the demo applicant login:
   keep the prefilled FUDI value and OTP (`232323`), then click **Continue** and
   **Complete Login**. This simulated OTP flow selects the demo record identified
   by NIC `FL-4829105736`; it does not send an SMS.
2. On the application form, click **Load My Details**. With no approved consent,
   a Consent Portal popup should open. Personal details must remain unavailable
   until you approve.
3. Sign in to ThunderID from the Consent Portal using **suresh** / **Abc12#45**
   (unless you changed `MOCK_USER_PASSWORD`). This is separate from the mock
   applicant login above. Review the requested fields and click **Approve**.
4. The passport app should retry automatically and fill the form. Check surname
   **Fernando**, other names **Suresh**, address
   **105 Main Street, Central City 10000**, profession **Software Engineer**,
   date of birth **1995-12-01**, birth certificate **BR1995001**, and birthplace
   **Central General Hospital**.
   These combine Identity Registry and Civil Registry records for **Suresh Fernando**.
5. Open `http://localhost:5173/consents` in another tab, select the approved
   passport consent, and revoke it. Return to the passport app, reload the page,
   and click **Load My Details** again. It must request consent again, rather
   than fetching fresh data under the revoked grant. Previously rendered data
   is not erased by revocation.
6. Deny the new pending request. The app must not receive fresh provider data.
   Reload the passport page before starting a later request, which you can
   approve to restore access.

This verifies the exchange integration through the browser. Passport submission
and payment screens are demo UI flows, not additional OpenNDX service checks.

### Test the exchange through the passport API

This request uses the same fields as **Load My Details**, so switching between
browser and API tests does not change the consent's requested field set. The
passport backend obtains the OAuth token and calls the API gateway, OE, PDP, CE
and the providers for you.

```bash
NDX_TEST_REQUEST='{
  "query": "query GetPersonInfo($nic: String!) { personInfo(nic: $nic) { fullName name otherNames address profession dateOfBirth sex birthInfo { birthRegistrationNumber birthPlace district } } }",
  "variables": {"nic": "FL-4829105736"}
}'

curl -sS http://localhost:3000/api/graphql \
  -H 'Content-Type: application/json' \
  --data "$NDX_TEST_REQUEST" | jq .
```

Before approval, expect `errors[0].extensions.code` to be `CE_NOT_APPROVED`, with
an `extensions.consentPortalUrl`. Open that URL in the browser and approve as
`suresh`, then rerun the same command. Expect populated `data.personInfo` and no
GraphQL errors. After revocation, rerun it and expect `CE_NOT_APPROVED` again.
A GraphQL HTTP status of 200 alone does not mean success: inspect `errors`.

### Check authentication

The public GraphQL endpoint requires a bearer token. A request without one must
return **401**:

```bash
curl -sS -o /dev/null -w '%{http_code}\n' \
  http://localhost:9081/public/graphql \
  -H 'Content-Type: application/json' \
  --data "$NDX_TEST_REQUEST"
```

To call the exchange directly with the default demo client, request the OE's
audience (`OE_AUDIENCE` in `ndx/.env`) as the resource, and its scope, explicitly.
The token comes from the gateway's `/oauth2/token` route, the token endpoint
consumer apps use (the passport app calls it too). If you changed the secrets or
`OE_AUDIENCE` in `ndx/.env`, load them into your shell first with
`set -a; . ndx/.env; set +a`:

```bash
NDX_TEST_TOKEN=$(curl -sS http://localhost:9081/oauth2/token \
  -u "passport-app:${PASSPORT_CLIENT_SECRET:-1234}" \
  --data-urlencode 'grant_type=client_credentials' \
  --data-urlencode "resource=${OE_AUDIENCE:-http://api.openndx.local}" \
  --data-urlencode 'scope=getdata' | jq -er '.access_token')

curl -sS http://localhost:9081/public/graphql \
  -H "Authorization: Bearer $NDX_TEST_TOKEN" \
  -H 'Content-Type: application/json' \
  --data "$NDX_TEST_REQUEST" | jq .
```

Expected: the same consent/data behavior as the passport proxy. Use your
configured client secret if you changed it.

### Confirm consent and audit persistence

From the repository root:

```bash
docker compose -f ndx/compose.yml exec -T postgres \
  psql -U exchange -d ce_db -c \
  "SELECT owner_id, app_id, status, updated_at FROM consent_records ORDER BY updated_at DESC;"

docker compose -f ndx/compose.yml exec -T postgres \
  psql -U exchange -d audit_db -c \
  "SELECT count(*) AS audit_events FROM audit_logs;"
```

Expected: consent records for owner `FL-4829105736` and app `passport-app`,
with statuses matching your actions, and an audit count greater than zero that
increases as you make requests. Audit writes are asynchronous; allow a few seconds.
These commands use the checkout's default database user and database names.

If a step fails, inspect the relevant logs:

```bash
docker compose -f ndx/compose.yml logs --tail=100 \
  orchestration-engine consent-engine policy-decision-point thunderid audit-service
docker logs --tail=100 online-passport-app
```

For browser-only failures, check Developer Tools for popup blocking, stale HTTPS
login sessions, and failing requests. A successful API test with a failed browser flow
means the browser login/popup integration still needs investigation.

## Manual Setup (Alternative)

If you prefer to set up services manually or the `init.sh` script fails, follow these steps:

### Step 1: Start NDX Infrastructure

```bash
cd ndx

# Start all NDX services
docker compose up -d

# Wait for services to be ready (about 30 seconds)
sleep 30

# Check service status
docker compose ps
```

### Step 2: Configure FUDI Applications

Register the passport app and the demo citizen in ThunderID, as
[ThunderID's README](ndx/config/thunderid/README.md#what-initsh-imports) describes.
`./init.sh` does this for you.

### Step 3: Check the API Gateway

The gateway loads its routes from `config/gateway/apis/` when it starts, so
there is nothing to register. Check that it serves them:

```bash
curl -fsS http://localhost:9081/_gateway-health/ready
```

### Step 4: Start Member Services

```bash
cd members

# Make the script executable
chmod +x run-member-services.sh

# Start all member services
./run-member-services.sh all
```

Or start services individually:

**Civil Registry API:**
```bash
cd members/civil-registry/data-sources/civil-registry-api
python main.py  # listens on PORT, default 8080
```

**Identity Registry Adapter:**
```bash
cd members/identity-registry/data-sources/identity-registry-adapter
bal run
```

## Production Mapping

The stack opens to your network only what a production deployment makes public.
In production the public endpoints sit behind the deployer's domain and TLS;
here they are `localhost` ports.

| Component | In production | Here |
|---|---|---|
| Exchange API: the Orchestration Engine's `/public/graphql`, through the gateway | Public, for consumer apps | `http://localhost:9081/public/graphql`, all interfaces |
| Token endpoint: ThunderID's `/oauth2/token`, through the gateway | Public, for consumer apps (client credentials, token exchange) | `http://localhost:9081/oauth2/token`, all interfaces |
| Consent API: the Consent Engine's `/api/v1/consents`, through the gateway | Public, called by the Consent Portal in the citizen's browser | `http://localhost:9081/api/v1/consents`, all interfaces |
| Consent Portal | Public, for citizens | `http://localhost:5173`, this machine only |
| ThunderID sign-in (authorize, login, discovery, JWKS) | Public, for citizens signing in | `http://localhost:8090`, this machine only |
| ThunderID console and management APIs | Internal, for operators | `http://localhost:8090`, this machine only |
| API gateway's management API (read-only) | Internal, for operators | `http://localhost:9180`, this machine only |
| Audit logs API (`/api/audit-logs`, needs `X-API-Key`) | Internal, for operators | `http://localhost:3001`, this machine only; the audit service is due to be replaced |
| Orchestration Engine, PDP, Consent Engine, PostgreSQL | Internal | Docker network only; no host port |
| Identity Registry and Civil Registry | On each provider's own network, reached by the Orchestration Engine | `9090`, `9091` and `8080` by default |
| Passport app | The consumer's own deployment | `http://localhost:3000` by default |

The Consent Portal and ThunderID's sign-in are public in production but open
only to this machine here, because their URLs are `localhost` and work only in a
browser on this machine anyway. A deployment on a domain publishes them under
that domain. Consumer apps never use ThunderID's own port: the passport app,
which runs outside the exchange's Docker network like any consumer, gets its
token and sends its queries through the gateway on 9081.

## API Gateway

[The gateway's README](ndx/config/gateway/README.md) describes its services, routes,
settings and HTTPS listener, and what changes in production.

## Member Images

The member services run from published images, or from images built from this
checkout. [members/README.md](members/README.md) lists the images and their
settings in `ndx/.env`, and explains how to release a new version.

## Database Migrations

[ndx/migrations/README.md](ndx/migrations/README.md) describes the databases, the
`migrate` service, how to add a migration, and the demo grants.

## Troubleshooting

### Docker Issues

**Error: "Docker is not running"**
```bash
# Start Docker Desktop application
# Or start Docker daemon on Linux:
sudo systemctl start docker
```

**Error: "Port already in use"**
```bash
# Find and kill the process using the port (example for port 9081):
lsof -ti:9081 | xargs kill -9

# Or change the port in compose.yml
```

### Upgrading an Existing Environment

This checkout targets OpenNDX **v0.7.0** (`0.7.0` container tags). The upstream
release notes describe each step:

- [v0.5.0 release notes](https://github.com/openndx/openndx/releases/tag/v0.5.0),
  including its "Upgrading from v0.4.0" section
- [v0.6.0 release notes](https://github.com/openndx/openndx/releases/tag/v0.6.0)
- [v0.6.1 owner-claim hotfix](https://github.com/openndx/openndx/releases/tag/v0.6.1)
- [v0.7.0 release notes](https://github.com/openndx/openndx/releases/tag/v0.7.0)

This is a demo environment, so upgrades don't preserve data. To move any older
environment to v0.7.0, follow
[Upgrade from v0.6.1 to v0.7.0](#upgrade-from-v061-to-v070); it starts from
empty volumes.

Empty volumes don't update your own env files. If you start Compose with an env
file from before v0.6, such as `.env.local`, set
`OE_CONFIG_PATH=./config/openndx/oe.yaml` in it. The old `./fl-config.json` is
gone; OE v0.7.0 couldn't start with its settings anyway.

The demo runs PDP, Consent Engine, Orchestration Engine and Consent Portal.
Portal Backend, Admin Portal and Member Portal are not deployed by this stack.
The stack creates no Portal Backend tables.
If you deploy Portal Backend separately, the v0.5.0 release notes cover its
organization units, `members.ou_id` migration, management client and scopes, and
the v0.6.0 notes its move to YAML configuration.

#### Upgrade from v0.6.1 to v0.7.0

v0.7.0 changes the Policy Decision Point's tables, and a v0.6 database can't be
read by the new PDP. Start from empty volumes so the `migrate` service creates
the v0.7.0 tables and loads the demo data.

**What changes for this demo:**

- **PDP field policies.** Each field's `accessControlType` and `isOwner` become
  two flags, `requires_allowlist` and `requires_consent`. The `policy_metadata`
  table is now `field_policies`, and its `allow_list` JSON moves into an
  `access_grants` table. Every seeded field was `restricted` without `isOwner`,
  so all ten keep requiring both an allow-list grant and the citizen's consent.
  [`ndx/migrations/`](#database-migrations) creates the v0.7.0 tables and seeds
  these policies and the passport application's grants.
- **No configuration changes.** `ndx/config/openndx/{pdp,ce,oe}.yaml` already
  set `environment`, `logging` and the `targetArgType: "ID!"` mappings that OE
  now needs, because it sends mapped arguments to providers as GraphQL
  variables. Logs stay as text because `ndx/.env` sets `LOG_FORMAT=text`; the
  upstream default is now `json`. If you edit `oe.yaml`, keep `pdp.url` set: when
  it is empty, OE skips the allow-list and consent checks and returns every field.
- **Removed endpoints.** The PDP's `/debug` endpoints and its
  `/api/v1/policy/metadata` and `update-allowlist` APIs are replaced by
  `/api/v1/policy/fields` and `/api/v1/policy/grants`. Nothing in this repository
  calls them. CE's `/api/v1/health` and `/internal/api/v1/health` are gone too:
  point health checks at `/health`. CE still serves the `/internal/api/v1`
  consent API that OE uses.
- **Portal Backend and the portals.** These are still not deployed here. If you
  run Portal Backend separately, upgrade it together with the PDP, and add the
  `consent-bypass:read` and `consent-bypass:write` scopes to its ThunderID
  resources. Two known issues in v0.7.0 affect Portal Backend: updating an
  application's policy doesn't revoke fields that are left out
  ([openndx#775](https://github.com/openndx/openndx/issues/775)), and
  request bodies aren't validated
  ([openndx#776](https://github.com/openndx/openndx/issues/776)).
  Upstream no longer publishes Admin Portal or Member Portal images.

**Upgrade.** This deletes all local data, including ThunderID users, consents
and audit records. `CLEAN_START=true` only removes volumes when `init.sh` exits,
so remove an existing environment's volumes before starting:

```bash
cd ndx
docker compose down -v
docker compose pull policy-decision-point consent-engine orchestration-engine consent-portal
cd ..
./init.sh
```

Then sign out of the Consent Portal, or use a private browser window. `down -v`
deletes ThunderID's signing keys, so the Consent Engine rejects a token from the
old installation until you sign in again.

**Verify** `/health` for each service, then run the passport query from
[Test the exchange through the passport API](#test-the-exchange-through-the-passport-api) before consent, after
approval and after revocation. Expect `CE_NOT_APPROVED` before approval, then
data from both the Identity Registry and the Civil Registry with no `errors`. A
`PROVIDER_ERROR` usually means a provider rejected a mapped argument's variable
type. An application without a grant must still get `PDP_NOT_ALLOWED`.

**Roll back** by checking out `b447abb`, the last v0.6.1 commit, and starting
from empty volumes in the same way. That commit's seed data gives the passport
application allow-list entries that expired on 2026-11-25, so the PDP denies
every query with "Access expired" until you extend them. While `init.sh` is
running, from the repository root:

```bash
docker compose -f ndx/compose.yml exec -T postgres \
  psql -U exchange -d testdb2 -c \
  "UPDATE policy_metadata SET allow_list = jsonb_set(allow_list, '{passport-app,expires_at}', to_jsonb(now() + interval '1 year')) WHERE allow_list ? 'passport-app';"
```

### Service Health Check Failures

**PostgreSQL not ready:**
```bash
# Check PostgreSQL logs
cd ndx
docker compose logs postgres

# Restart PostgreSQL
docker compose restart postgres
```

**ThunderID timeout:**
```bash
# Check ThunderID logs (db-init and setup run once and exit; thunderid is the long-running server)
docker compose logs thunderid thunderid-setup thunderid-db-init

# Or allocate more memory to Docker (increase to 4GB+)
```

### Python/Ballerina Issues

**Python dependencies missing:**
```bash
cd members/civil-registry/data-sources/civil-registry-api
pip install -r requirements.txt
```

**Ballerina build errors:**
```bash
cd members/identity-registry/data-sources/identity-registry-adapter
bal clean
bal build
```

### Script Permission Errors

```bash
# Make all shell scripts executable
chmod +x init.sh
chmod +x members/run-member-services.sh
chmod +x members/civil-registry/data-sources/civil-registry-api/start.sh
```

### jq Command Not Found

**macOS:**
```bash
brew install jq
```

**Ubuntu/Debian:**
```bash
sudo apt-get update
sudo apt-get install jq
```

**Windows:**
Download from [stedolan/jq](https://stedolan.github.io/jq/download/) and add to PATH

## Stopping Services

### Using init.sh

If you started services with `./init.sh`, simply press `Ctrl+C` in the terminal where the script is running. The cleanup trap will automatically:

1. Stop all member services
2. Stop all Docker Compose services
3. Clean up resources (based on `CLEAN_START` setting)

**Volume Cleanup Behavior:**

- By default (`CLEAN_START=true`), volumes are removed to ensure a fresh start
- With `CLEAN_START=false`, volumes are preserved to keep your data between runs

```bash
# Example: Preserve data when stopping
CLEAN_START=false ./init.sh
# Then press Ctrl+C to stop - data will be preserved
```

### Manual Cleanup

If you need to stop services manually, run these from the repository root:

```bash
# Stop and remove the member service containers (the Identity Registry API and
# adapter, the Civil Registry API and the passport app), which run outside
# Docker Compose
./members/run-member-services.sh stop

# Stop Docker Compose services (preserve volumes)
(cd ndx && docker compose down)

# Or stop them and remove volumes (clean start)
(cd ndx && docker compose down -v)
```

### Complete Cleanup (Remove Data)

To remove all data and start fresh:

```bash
# Stop and remove all containers, networks, and volumes
cd ndx
docker compose down -v

# Or manually remove specific volume
docker volume rm ndx_pg_data

# This will delete all database data and OAuth2 applications
# You'll need to run init.sh again to recreate everything
```

**Note:** If you encounter schema mismatch errors (like "invalid UUID length"), it's usually because the database wasn't properly initialized. Use `docker compose down -v` to remove the old volume and start fresh.

## Next Steps

Once your setup is complete and verified:

1. **Explore the GraphQL API**: Check out the [API Documentation](README.md#api-documentation)
2. **Understand the Architecture**: Read about the [Technical Architecture](README.md#technical-architecture)
3. **Try the Business Workflow**: Follow [The Business Workflow](README.md#the-business-workflow) guide
4. **Add New Data Sources**: Learn how to [Add a New Data Source](README.md#adding-a-new-data-source)
5. **Develop Client Applications**: Build applications that consume federated data

## Getting Help

If you encounter issues not covered in this guide:

1. Check the [main README](README.md) for additional documentation
2. Review service logs: `docker compose logs <service-name>`
3. Open an issue on [GitHub Issues](https://github.com/openndx/demo-farajaland/issues)

## Configuration Files

Key configuration files you may need to modify:

- `ndx/compose.yml` - Infrastructure services configuration
- `ndx/config/openndx/{pdp,ce,oe}.yaml` - Backend service configuration
- `ndx/schema.graphql` - Unified GraphQL schema
- `ndx/.env` - Environment variables for NDX services
- `ndx/migrations/` - Database migrations and demo seed data, one folder per service
- `ndx/config/gateway/config.toml` - API gateway configuration
- `ndx/config/gateway/apis/` - API gateway routes, one file per backend
- `ndx/config/thunderid/deployment.yaml` - FUDI/ThunderID configuration
- `ndx/config/thunderid/bootstrap/02-admin-cli.yaml` - ThunderID ADMIN_CLI management client

## Advanced Configuration

### Enabling Additional Services

The `compose.yml` includes optional services that are disabled by default. To enable them, uncomment the service definition in `ndx/compose.yml` and restart:

```bash
cd ndx
docker compose up -d
```

### Custom Environment Variables

Create or modify `ndx/.env`:

```bash
OE_CONFIG_PATH=./config/openndx/oe.yaml
OE_SCHEMA_PATH=./schema.graphql
ENVIRONMENT=local
DB_USER=exchange
DB_PASSWORD=<your-password>
DB_SSLMODE=disable
```

### Production Deployment

For production deployments:

1. Enable TLS/SSL for all services
2. Change default passwords and secrets
3. Use proper secrets management (e.g., HashiCorp Vault)
4. Harden ThunderID configuration (rotate `ADMIN_PASSWORD`/`ADMIN_CLI_SECRET`, use a real SMTP server, use a CA-signed TLS certificate)
5. Set up monitoring and logging
6. Configure proper backup strategies
7. Set up the API gateway as [In production](ndx/config/gateway/README.md#in-production) describes

See the [Security & Privacy](README.md#security--privacy) section in the main README for production recommendations.
