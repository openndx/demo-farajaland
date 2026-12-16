# API Gateway

The exchange's public entry point is the
[WSO2 API Platform](https://github.com/wso2/api-platform) gateway
(`GATEWAY_IMAGE_TAG` in [`ndx/.env`](../../.env)), in three Compose services:

- `gateway-controller` loads the routes in [`apis/`](apis/) when it
  starts and configures the runtime. Its management API, on `127.0.0.1` at
  `GATEWAY_ADMIN_PORT`, only reads: it refuses changes with 405.
- `api-gateway`, the runtime (Envoy and a policy engine), serves the traffic on
  `GATEWAY_PORT`, on every network interface.
- `gateway-keys` writes, once per volume, the AES-256 key the controller
  encrypts its stored data with.

Both `gateway-controller` and `api-gateway` read [`config.toml`](config.toml).

## Routes

| Path                                                  | Methods                                                                     | Token                                          | Rate limit, a minute (`ndx/.env`)                                           | Backend              |
| ----------------------------------------------------- | --------------------------------------------------------------------------- | ---------------------------------------------- | --------------------------------------------------------------------------- | -------------------- |
| `/public/graphql`                                     | `POST`                                                                      | Issued for `OE_AUDIENCE`, with scope `getdata` | `GATEWAY_RATE_LIMIT_GRAPHQL` per consumer app (the token's `client_id`)     | Orchestration Engine |
| `/oauth2/token`                                       | `POST`                                                                      | None                                           | `GATEWAY_RATE_LIMIT_TOKEN`, shared by all callers                           | ThunderID            |
| `/api/v1/consents` and `/api/v1/consents/{consentId}` | `GET`, `PUT` on one consent, and `OPTIONS` for the browser's CORS preflight | Issued for `IDP_AUDIENCE`, the Consent Portal  | `GATEWAY_RATE_LIMIT_CONSENTS` per citizen (the token's `IDP_SUBJECT_CLAIM`) | Consent Engine       |

Any other path or method gets 404, and a path containing `%2F` or `%5C` gets 400. The gateway checks a token's signature against ThunderID's keys, and its
issuer, audience and expiry, then forwards it in `Authorization`; the
Orchestration Engine and the Consent Engine validate it again. From a browser,
only the Consent Portal's origin (`CONSENT_PORTAL_URL`) may call the consent
API. A route waits `GATEWAY_ROUTE_TIMEOUT_MS` for its backend, and a client has
10 seconds to send its request headers.

To change a route, edit its file and run `docker compose restart
gateway-controller` in `ndx/`. After changing a gateway setting in `ndx/.env`,
run `docker compose up -d gateway-controller api-gateway` there, or restart the
stack with `./init.sh`. If a route file is invalid, the controller stops;
`docker compose logs gateway-controller` says why. To list the loaded routes,
run this in Bash from the repository root. `scripts/settings.sh` reads each setting as `init.sh` does: from your shell if it's set there, otherwise from `ndx/.env`.

```bash
. scripts/settings.sh
setting GATEWAY_ADMIN_USERNAME admin
setting GATEWAY_ADMIN_PASSWORD ''
setting GATEWAY_ADMIN_PORT 9180
curl -u "${GATEWAY_ADMIN_USERNAME}:${GATEWAY_ADMIN_PASSWORD}" \
  "http://localhost:${GATEWAY_ADMIN_PORT}/api/management/v1/rest-apis"
```

Route files read settings with `{{ env "NAME" }}`, from `gateway-controller`'s
environment in `ndx/compose.yml`. This gateway version lets a route file read
any of the controller's variables, including `GATEWAY_ADMIN_PASSWORD`, so CI
fails when a route file reads a variable outside its list in
[`.github/workflows/ci.yml`](../../../.github/workflows/ci.yml).

The gateway doesn't see a caller's own network address: its rate limiter takes
the address from the first `X-Forwarded-For` entry, which a caller can set,
and Envoy doesn't add the address it sees. So the limits key on what a token
proves, and the token endpoint has one limit for all callers. Neither the
gateway nor OpenNDX 0.7.0's Orchestration Engine caps the size of a request
body or the depth and complexity of a GraphQL query.

## Settings

The gateway's settings are in the "API GATEWAY" section of [`ndx/.env`](../../.env), whose comments describe each one: the image tag, the host ports (`GATEWAY_PORT`, `GATEWAY_ADMIN_PORT`, `GATEWAY_HTTPS_PORT`), the credentials for the management API, HTTPS (`GATEWAY_HTTPS_ENABLED`, `GATEWAY_TLS_DIR`), the route timeout, the rate limits and the memory limits. The routes also read `OE_AUDIENCE`, `IDP_AUDIENCE`, `IDP_SUBJECT_CLAIM`, `IDP_PORT` and `CONSENT_PORTAL_URL` from the same file.

## HTTPS

To serve HTTPS on `GATEWAY_HTTPS_PORT` as well as HTTP on `GATEWAY_PORT`:

1. Put the certificate and its private key, PEM files named `listener.crt` and
   `listener.key` and readable by user 10001, in `GATEWAY_TLS_DIR` (by default
   `ndx/config/gateway/certs/`, where git ignores them).
2. Set `GATEWAY_HTTPS_ENABLED=true` in `ndx/.env` and restart the stack.

The listener accepts TLS 1.2, with forward-secret AEAD cipher suites only, and
TLS 1.3. If either file is missing, the controller logs `Failed to create
HTTPS listener`, the gateway serves nothing, and `init.sh` stops at its
readiness check.

## In production

- **TLS:** a certificate for the exchange's domain; HTTP closed to the
  internet or redirected to HTTPS; HSTS, which the `set-headers` policy can add.
- **Management API:** its password from a secret store, given to
  `gateway-controller` only.
- **Limits by caller address:** at a load balancer or firewall in front of the
  gateway, which sees the caller's address.
- **Several runtimes:** rate-limit counters in a shared Redis (`backend =
"redis"` under `policy_configurations.ratelimit_v1` in `config.toml`).
  WSO2 publishes a Helm chart for Kubernetes.
- **Request size and query cost:** limits in front of the gateway, or in the
  Orchestration Engine and the Consent Engine, since neither the gateway nor
  OpenNDX 0.7.0 sets them.
