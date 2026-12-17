# Setting Up Farajaland

One script, `./init.sh`, starts the whole stack on one machine and keeps it running until you stop it: the exchange, its identity provider and the member services. The [walkthrough](WALKTHROUGH.md) then shows what it does.

## Prerequisites

- **Docker with Compose v2** ([install](https://docs.docker.com/get-docker/)), running. The running stack uses about 1 GB of memory. On a machine that isn't `linux/amd64`, such as one with Apple silicon, Docker emulates the OpenNDX and audit service images, so they start more slowly.
- **Bash, curl and jq**. `init.sh` checks for Docker, Docker Compose v2 and jq, and stops if one is missing.
- **Free host ports**: the ones [Architecture](ARCHITECTURE.md#what-is-exposed) lists, at their defaults.

Working on a member service needs its own tools too; [CONTRIBUTING.md](../CONTRIBUTING.md#prerequisites) lists them.

## Start

```bash
git clone https://github.com/openndx/demo-farajaland.git
cd demo-farajaland
./init.sh
```

`init.sh` takes no arguments. It:

1. **Checks the tools.** Docker must be running, and Docker Compose v2 and jq installed.
2. **Starts the exchange** with `docker compose up -d` in `ndx/`. The one-shot `migrate` service prepares the databases first ([migrations](../ndx/migrations/README.md)).
3. **Waits for the exchange.** It waits 20 seconds, then for PostgreSQL and ThunderID:
   - for PostgreSQL, up to 30 seconds, then it carries on with a warning;
   - for ThunderID, up to 60 seconds, then it stops.
4. **Registers the passport app and the demo citizen** in ThunderID ([ThunderID](../ndx/config/thunderid/README.md#what-initsh-imports)).
5. **Waits for the gateway** to serve its routes, up to 60 seconds, then stops ([API gateway](../ndx/config/gateway/README.md)).
6. **Starts the member services** ([member services](../members/README.md)).
7. **Prints what to do next**, then keeps running until you stop it.

It ends with:

```text
[SUCCESS] ==========================================
[SUCCESS] All services started successfully!
[SUCCESS] ==========================================


[INFO] ==========================================
[INFO] Next Step: Test Passport Application
[INFO] ==========================================

[INFO] Please open the passport application in your browser:
[INFO]   URL: http://localhost:3000

[INFO] Login with the following credentials:
[INFO]   Username:   suresh
[INFO]   Password:   Abc12#45

[INFO] This will allow you to provide consent for the application.
[INFO] ==========================================

[WARNING] Press Ctrl+C to stop all services
[INFO] All services are running. Monitoring...
```

The username and password are the demo citizen's, for the Consent Portal. The passport app's own sign-in is a mock that needs none ([#94](https://github.com/openndx/demo-farajaland/issues/94)). Earlier in its output, `init.sh` also prints the passport app's client ID and secret.

## Settings

Every setting is in [`ndx/.env`](../ndx/.env), whose comments describe each one. Docker Compose, `init.sh` and `members/run-member-services.sh` all read it, so a setting changed there, such as a secret or a member service's port, reaches every service that uses it. ThunderID's address is the exception: `IDP_PORT` and `IDP_BASE_URL` alone don't move ThunderID ([ThunderID](../ndx/config/thunderid/README.md#how-it-runs)). A variable set in your shell overrides `ndx/.env` for one run.

These READMEs describe their part's settings:

- [the API gateway's](../ndx/config/gateway/README.md#settings);
- [ThunderID's](../ndx/config/thunderid/README.md);
- [the member services'](../members/README.md#settings);
- [the demo grants'](../ndx/migrations/README.md#demo-field-policies-and-grants).

The secrets are local demo values. A secret may contain characters such as `/`, `&` and `#`, with some limits:

- Quote a value that contains a space followed by `#`, which otherwise starts a comment.
- Avoid `$`, which Docker Compose expands.
- Avoid `"` and `\`: ThunderID inserts some secrets into quoted YAML.
- ThunderID 1.1.1 can't sign the demo citizen in with some characters in its password ([ThunderID](../ndx/config/thunderid/README.md#passwords-thunderid-111-cant-sign-in-with)).

## Stop

Press Ctrl+C where `init.sh` runs. It stops the member services, then the exchange.

`CLEAN_START` decides what happens to the data:

- With `CLEAN_START=true`, the default, `init.sh` stops the exchange with `docker compose down -v`, which removes the volumes: the databases, ThunderID's users and keys, and the consents and audit records.
- With any other value that isn't empty, it runs `docker compose down` and keeps them. An empty value counts as `true`.

`init.sh` reads `CLEAN_START` from the shell only, not from `ndx/.env`. It cleans up the same way however it stops, including after an error. To keep the data between runs:

```bash
CLEAN_START=false ./init.sh
```

To stop the stack without `init.sh`, from the repository root:

```bash
./members/run-member-services.sh stop
(cd ndx && docker compose down)       # or down -v, to remove the volumes too
```

## Upgrade

To run a checkout that pins other OpenNDX images, first stop `init.sh` if it runs; otherwise its cleanup runs against the new stack when it stops. Then start again from empty volumes:

```bash
(cd ndx && docker compose down -v && docker compose pull)
./init.sh
```

Then sign out of the Consent Portal, or use a private browser window: removing the volumes also removes ThunderID's signing keys, so a token from before the upgrade is refused. [OpenNDX's release notes](https://github.com/openndx/openndx/releases) say what changed in each version.

## Troubleshooting

When `init.sh` stops at one of its readiness checks, its cleanup removes the containers, and their logs with them. So read the logs from another terminal while `init.sh` still waits; the command `init.sh` prints when it gives up finds no containers by then ([#94](https://github.com/openndx/demo-farajaland/issues/94)).

- **A port is in use.** `lsof -i :<port>` shows which process holds it. Change that port's setting in `ndx/.env`, where it has one; `IDP_PORT` alone doesn't move ThunderID's port, 8090 ([ThunderID](../ndx/config/thunderid/README.md#how-it-runs)).
- **`ThunderID health check failed after 30 attempts`.** Read ThunderID's logs, while `init.sh` waits, with `docker compose -f ndx/compose.yml logs thunderid thunderid-setup thunderid-db-init`. `thunderid-db-init` and `thunderid-setup` run once and exit, and both must exit with code 0. ThunderID may need more memory than Docker has.
- **`API gateway is not ready after 30 attempts`.** Read the gateway's logs, while `init.sh` waits, with `docker compose -f ndx/compose.yml logs gateway-controller api-gateway`. An invalid route file, or HTTPS without its certificate, stops the gateway ([API gateway](../ndx/config/gateway/README.md)).
- **`PDP_NOT_ALLOWED` ("Access expired").** The demo grants have expired; [migrations](../ndx/migrations/README.md#demo-field-policies-and-grants) explains how to start over.
- **The Consent Portal doesn't open.** Allow pop-ups from <http://localhost:3000> in the browser.

## Running It for Real

This stack is a local demo. Its secrets are committed, it serves plain HTTP unless the gateway's HTTPS listener is turned on, and its member services publish their ports with no sign-in ([Architecture](ARCHITECTURE.md#what-is-exposed)). For a deployment:

- the gateway's [In production](../ndx/config/gateway/README.md#in-production) lists what to change at the gateway;
- OpenNDX's [Helm chart](https://github.com/openndx/openndx/blob/v0.7.0/deploy/helm/openndx/README.md) installs its services on Kubernetes.
