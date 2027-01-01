# Setting Up Farajaland

One script, `./init.sh`, starts the whole stack on one machine and keeps it running until you stop it: the citizens' identity provider, the exchange and the member services. The [walkthrough](WALKTHROUGH.md) then shows what it does.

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
2. **Starts FUDI**, the citizens' identity provider, in `fudi/`, and stops if FUDI isn't ready within 3 minutes ([FUDI](../fudi/README.md)).
3. **Starts the exchange** with `docker compose up -d` in `ndx/`. The one-shot `migrate` service prepares the databases first ([migrations](../ndx/migrations/README.md)).
4. **Waits for the exchange.** It waits 20 seconds, then for PostgreSQL and ThunderID:
   - for PostgreSQL, up to 30 seconds, then it carries on with a warning;
   - for ThunderID, up to 60 seconds, then it stops.
5. **Registers the passport app** in ThunderID ([ThunderID](../ndx/config/thunderid/README.md#what-initsh-imports)).
6. **Waits for the gateway** to serve its routes, up to 60 seconds, then stops ([API gateway](../ndx/config/gateway/README.md)).
7. **Starts the member services** ([member services](../members/README.md)).
8. **Prints what to do next**, then keeps running until you stop it.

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

[INFO] Sign in to the Consent Portal, through FUDI, with:
[INFO]   Username:   suresh
[INFO]   Password:   Abc12#45

[INFO] This will allow you to provide consent for the application.
[INFO] ==========================================

[WARNING] Press Ctrl+C to stop all services
[INFO] All services are running. Monitoring...
```

The username and password are a demo citizen's in FUDI, which has [others](../fudi/README.md#the-demo-citizens). The passport app's own sign-in is a mock that needs none. Earlier in its output, `init.sh` also prints the passport app's client ID and secret.

## Settings

The settings are in [`ndx/.env`](../ndx/.env), and FUDI's in [`fudi/.env`](../fudi/.env), whose comments describe each one. Docker Compose and the scripts read them, so a setting changed there, such as a secret or a member service's port, reaches every service that uses it. ThunderID's address is the exception: `IDP_PORT` and `IDP_BASE_URL` alone don't move ThunderID ([ThunderID](../ndx/config/thunderid/README.md#how-it-runs)).

A variable set in your shell overrides both files for one run. `THUNDERID_IMAGE_TAG`, `ADMIN_USERNAME`, `ADMIN_PASSWORD` and `DIRECT_AUTH_SECRET` are in both, so a value set in the shell changes both ThunderIDs.

These READMEs describe their part's settings:

- [the API gateway's](../ndx/config/gateway/README.md#settings);
- [ThunderID's](../ndx/config/thunderid/README.md);
- [FUDI's](../fudi/README.md#settings);
- [the member services'](../members/README.md#settings);
- [the demo grants'](../ndx/migrations/README.md#demo-field-policies-and-grants).

The secrets are local demo values. A secret may contain characters such as `/`, `&` and `#`, with some limits:

- Quote a value that contains a space followed by `#`, which otherwise starts a comment.
- Avoid `$`, which Docker Compose expands.
- Avoid `"` and `\`: ThunderID inserts some secrets into quoted YAML.
- ThunderID 1.1.2 can't sign the demo citizens in with some characters in their password ([FUDI](../fudi/README.md#passwords-thunderid-112-cant-sign-in-with)).

## Stop

Press Ctrl+C where `init.sh` runs. It stops the member services, then FUDI and the exchange.

`CLEAN_START` decides what happens to the data:

- With `CLEAN_START=true`, the default, `init.sh` stops FUDI and the exchange with `docker compose down -v`, which removes the volumes: the databases, both ThunderIDs' users and keys, and the consents and audit records.
- With any other value that isn't empty, it runs `docker compose down` and keeps them. An empty value counts as `true`.

`init.sh` reads `CLEAN_START` from the shell only, not from the `.env` files. It cleans up the same way however it stops, including after an error. To keep the data between runs:

```bash
CLEAN_START=false ./init.sh
```

To stop the stack without `init.sh`, from the repository root:

```bash
./members/run-member-services.sh stop
docker compose -f ndx/compose.yml down    # or down -v, to remove the volumes too
docker compose -f fudi/compose.yml down   # the same
```

## Upgrade

To run a checkout that pins other images, first stop `init.sh` if it runs; otherwise its cleanup runs against the new stack when it stops. Then start again from empty volumes:

```bash
docker compose -f ndx/compose.yml down -v && docker compose -f ndx/compose.yml pull
docker compose -f fudi/compose.yml down -v && docker compose -f fudi/compose.yml pull
./init.sh
```

Then sign out of the Consent Portal, or use a private browser window: removing the volumes also removes ThunderID's signing keys, so a token from before the upgrade is refused. [OpenNDX's release notes](https://github.com/openndx/openndx/releases) say what changed in each version.

## Troubleshooting

When `init.sh` stops at one of its readiness checks, its cleanup removes the containers, and their logs with them. So read the logs from another terminal while `init.sh` still waits; the command `init.sh` prints when it gives up finds no containers by then ([#94](https://github.com/openndx/demo-farajaland/issues/94)). FUDI is the exception: `init.sh` shows the end of its logs itself.

- **A port is in use.** `lsof -i :<port>` shows which process holds it. Change that port's setting in `ndx/.env`, where it has one; `IDP_PORT` alone doesn't move ThunderID's port, 8090 ([ThunderID](../ndx/config/thunderid/README.md#how-it-runs)), and FUDI's, 8091, has no setting ([FUDI](../fudi/README.md#settings)).
- **`FUDI did not start`.** The error is in the output above the message, or in the logs below it. `fudi-db-init` and `fudi-setup` run once and exit, and both must exit with code 0.
- **Signing in opens an address on port 8091 that doesn't load.** FUDI isn't running, for example because the exchange was started without `init.sh`. Start it with `docker compose -f fudi/compose.yml up -d --wait fudi`.
- **`ThunderID health check failed after 30 attempts`.** Read ThunderID's logs, while `init.sh` waits, with `docker compose -f ndx/compose.yml logs thunderid thunderid-setup thunderid-db-init`. `thunderid-db-init` and `thunderid-setup` run once and exit, and both must exit with code 0. ThunderID may need more memory than Docker has.
- **`API gateway is not ready after 30 attempts`.** Read the gateway's logs, while `init.sh` waits, with `docker compose -f ndx/compose.yml logs gateway-controller api-gateway`. An invalid route file, or HTTPS without its certificate, stops the gateway ([API gateway](../ndx/config/gateway/README.md)).
- **`PDP_NOT_ALLOWED` ("Access expired").** The demo grants have expired; [migrations](../ndx/migrations/README.md#demo-field-policies-and-grants) explains how to start over.
- **The Consent Portal doesn't open.** Allow pop-ups from <http://localhost:3000> in the browser.

## Running It for Real

This stack is a local demo. Its secrets are committed, it serves plain HTTP unless the gateway's HTTPS listener is turned on, and its member services publish their ports with no sign-in ([Architecture](ARCHITECTURE.md#what-is-exposed)). For a deployment:

- the gateway's [In production](../ndx/config/gateway/README.md#in-production) lists what to change at the gateway;
- FUDI stands in for the country's own digital identity provider, which ThunderID connects to instead, in [`08-fudi-login.yaml`](../ndx/config/thunderid/bootstrap/08-fudi-login.yaml);
- OpenNDX's [Helm chart](https://github.com/openndx/openndx/blob/v0.7.0/deploy/helm/openndx/README.md) installs its services on Kubernetes.
