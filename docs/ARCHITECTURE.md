# Architecture

How the Farajaland stack is put together: the services it runs, what each one exposes, and how a query is answered. OpenNDX's own services are described in [OpenNDX's documentation](https://github.com/openndx/openndx/blob/v0.7.0/README.md), at the version this stack runs.

## Components

![The local stack's services. One area holds the Farajaland NDX, with its services grouped by exposure. The passport app, the citizen's browser, the data providers and FUDI are outside it. Open on every interface: the API gateway runtime, on 9081 (HTTP) and 9443 (HTTPS when enabled). The passport app gets its token and sends its GraphQL queries there, and the citizen's browser calls the consent API there. The gateway forwards to the Orchestration Engine, the Consent Engine and ThunderID, and gets its routes from the gateway controller. Open on this machine only: ThunderID (8090), which takes the browser's sign-in request; the gateway controller (9180); the audit service (3001); and the Consent Portal (5173). No host port: the Orchestration Engine, Consent Engine, Policy Decision Point and PostgreSQL. The Orchestration Engine sends sub-queries to the data providers: the Identity Registry Adapter, a data integrator in front of the Identity Registry's REST API, and the Civil Registry, which serves GraphQL itself. FUDI (8091), also open on every interface, is the citizens' identity provider, a second ThunderID that holds their accounts. The browser signs in there, and ThunderID gets tokens and signing keys from it.](diagrams/deployment.svg)

The Farajaland NDX, or the exchange, is the full deployment that [`ndx/compose.yml`](../ndx/compose.yml) runs: OpenNDX, the API gateway in front of it, and the database and audit service it uses. Of its services, only the API gateway's ports are open to the network. The gateway sends `POST /public/graphql` to the Orchestration Engine, the consent API to the Consent Engine, and token requests to ThunderID. The Consent Portal, ThunderID, the audit service and the gateway controller have ports on this machine only, and the rest have none. The Orchestration Engine calls the data providers on their own ports, not through the gateway. The diagram shows the default ports from `ndx/.env`.

| Component                 | What it does here                                                                                                                                        | Docs                                                                                     |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| API gateway               | The exchange's public entry point. It checks tokens, and routes requests to the Orchestration Engine, the Consent Engine and ThunderID's token endpoint. | [README](../ndx/config/gateway/README.md)                                                |
| Orchestration Engine (OE) | Answers a consumer's GraphQL query: it checks access and consent, queries the providers and merges their answers                                         | [OpenNDX](https://github.com/openndx/openndx/blob/v0.7.0/cmd/oe/README.md)               |
| Policy Decision Point     | Decides, field by field, whether an application may read a field and whether the owner's consent is needed                                               | [OpenNDX](https://github.com/openndx/openndx/blob/v0.7.0/cmd/pdp/README.md)              |
| Consent Engine            | Keeps the consent records: it creates a pending one, and records the citizen's approval, denial or revocation                                            | [OpenNDX](https://github.com/openndx/openndx/blob/v0.7.0/cmd/ce/README.md)               |
| Consent Portal            | Where citizens sign in to approve, deny or revoke consent                                                                                                | [OpenNDX](https://github.com/openndx/openndx/blob/v0.7.0/portals/apps/consent/README.md) |
| ThunderID                 | The exchange's identity provider, which issues every token that the gateway and OpenNDX check                                                            | [README](../ndx/config/thunderid/README.md)                                              |
| FUDI                      | The citizens' identity provider, outside the exchange: a second ThunderID, which keeps their accounts apart from the exchange's clients and users        | [README](../fudi/README.md)                                                              |
| Audit service             | Stores the Orchestration Engine's audit records, and serves them at `/api/audit-logs` to callers with its `X-API-Key`                                    | [Argus](https://github.com/LSFLK/argus)                                                  |
| PostgreSQL and `migrate`  | A database each for the Policy Decision Point, the Consent Engine and the audit service; `migrate` creates them and loads the demo data                  | [README](../ndx/migrations/README.md)                                                    |
| Member services           | The data providers and the passport app, which run outside the exchange's Compose project                                                                | [README](../members/README.md)                                                           |

Each image's version is pinned in [`ndx/compose.yml`](../ndx/compose.yml), [`ndx/.env`](../ndx/.env) or [`fudi/.env`](../fudi/.env). The OpenNDX and audit service images are built for `linux/amd64` only, so on other platforms, such as Apple silicon, Docker emulates them.

## What Is Exposed

The exchange opens to the network only what a production deployment makes public. In production the public endpoints sit behind the deployer's domain and TLS; here they are `localhost` ports, at the defaults in `ndx/.env`. FUDI and the member services are outside the exchange, and open their ports on every interface ([why FUDI does](../fudi/README.md#how-it-runs)).

| Component                                                                       | In production                                                                                           | Here                                                                                                                             |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Exchange API: the Orchestration Engine's `/public/graphql`, through the gateway | Public, for consumer apps                                                                               | `http://localhost:9081/public/graphql`, all interfaces                                                                           |
| Token endpoint: ThunderID's `/oauth2/token`, through the gateway                | Public, for consumer apps                                                                               | `http://localhost:9081/oauth2/token`, all interfaces                                                                             |
| Consent API: the Consent Engine's `/api/v1/consents`, through the gateway       | Public, called by the Consent Portal in the citizen's browser                                           | `http://localhost:9081/api/v1/consents`, all interfaces                                                                          |
| Consent Portal                                                                  | Public, for citizens                                                                                    | `http://localhost:5173`, this machine only                                                                                       |
| ThunderID sign-in (authorize, login, discovery, JWKS)                           | Public, for citizens signing in                                                                         | `http://localhost:8090`, this machine only                                                                                       |
| ThunderID console and management APIs                                           | Internal, for operators                                                                                 | `http://localhost:8090`, this machine only                                                                                       |
| FUDI sign-in (authorize, login, discovery, JWKS)                                | Public, for citizens signing in; not part of the exchange                                               | `http://localhost:8091`, all interfaces                                                                                          |
| FUDI console and management APIs                                                | Internal, for FUDI's operators                                                                          | `http://localhost:8091`, all interfaces                                                                                          |
| API gateway's management API (read-only)                                        | Internal, for operators                                                                                 | `http://localhost:9180`, this machine only                                                                                       |
| Audit logs API (`/api/audit-logs`, needs `X-API-Key`)                           | Internal, for operators                                                                                 | `http://localhost:3001`, this machine only                                                                                       |
| Orchestration Engine, Policy Decision Point, Consent Engine, PostgreSQL         | Internal                                                                                                | Docker network only; no host port                                                                                                |
| Identity Registry API and adapter, Civil Registry API                           | On each provider's own network; the Orchestration Engine reaches the adapter and the Civil Registry API | Ports `9090`, `9091` and `8080`, all interfaces                                                                                  |
| Passport app                                                                    | The consumer's own deployment                                                                           | `http://localhost:3000`, all interfaces; its server has no sign-in ([#94](https://github.com/openndx/demo-farajaland/issues/94)) |

The Consent Portal and ThunderID's sign-in are public in production but open only to this machine here, because their URLs are `localhost` and work only in a browser on this machine anyway. A deployment on a domain publishes them under that domain. Consumer apps never use ThunderID's own port: the passport app, which runs outside the exchange's Docker network like any consumer, gets its token and sends its queries through the gateway.

## How a Query Is Answered

The passport app asks for a citizen's details twice. The first answer asks for consent; the second, after the citizen approves, has the data. [The walkthrough](WALKTHROUGH.md) goes through it in the browser.

```mermaid
sequenceDiagram
    accDescr: The passport app's server gets a token through the API gateway and sends its query there. The gateway checks the token and passes the query to the Orchestration Engine, which checks access and consent and answers CE_NOT_APPROVED with a consent portal URL. The app opens that URL in a new tab, where the citizen signs in through ThunderID, which sends them to FUDI, and approves in the Consent Portal, which calls the Consent Engine through the gateway and then tells the app. The app sends the query again, and the Orchestration Engine queries the providers in parallel and returns the merged data.
    autonumber
    participant App as Passport app
    participant GW as API gateway
    participant TID as ThunderID
    participant OE as Orchestration Engine
    participant Portal as Consent Portal
    participant P as Providers
    App->>GW: POST /oauth2/token<br/>(client credentials)
    GW->>TID: the token request
    TID-->>App: access token
    App->>GW: POST /public/graphql
    Note over GW: checks the token's signature,<br/>issuer, audience, expiry<br/>and getdata scope
    GW->>OE: the query
    Note over OE: asks the Policy Decision Point<br/>and the Consent Engine
    OE-->>App: CE_NOT_APPROVED,<br/>with consentPortalUrl
    App->>Portal: opens consentPortalUrl in a new tab
    Portal->>TID: the citizen signs in
    Note over TID: sends the citizen to FUDI,<br/>where their account is
    Portal->>GW: PUT /api/v1/consents/{consentId}<br/>(approve)
    Portal-->>App: consentGranted
    App->>GW: POST /public/graphql, again
    GW->>OE: the query
    OE->>P: one sub-query per provider, in parallel
    P-->>OE: provider data
    OE-->>App: merged data
```

1. **Token.** The passport app's server gets an access token with its client credentials, through the gateway's `/oauth2/token`.
2. **Query.** The server sends the query to `/public/graphql`. The gateway checks the token and passes the query to the Orchestration Engine.
3. **Access and consent.** The Orchestration Engine checks the token again. It asks the Policy Decision Point for a decision on each field, and the Consent Engine for the citizen's consent ([how the Orchestration Engine answers a query](https://github.com/openndx/openndx/blob/v0.7.0/cmd/oe/README.md#how-it-works)).
   - In this stack, every field needs both an access grant, which `passport-app` has, and the citizen's consent.
   - Without an approved consent, the Consent Engine creates a pending one.
   - The Orchestration Engine then answers with HTTP 200, `data` set to `null`, and a `CE_NOT_APPROVED` error that carries the consent's `consentPortalUrl`.
4. **Sign-in and decision.** The app opens that URL in a new tab, where the citizen signs in through ThunderID, with an authorization code and PKCE. ThunderID sends them on to FUDI ([how citizens sign in](../ndx/config/thunderid/README.md#how-citizens-sign-in)). The Consent Portal shows the request and sends the citizen's decision to the Consent Engine through the gateway's consent API. The Consent Engine takes the citizen from the token's `nic` claim, which must match the consent's owner.
5. **Retry and data.** The portal posts `consentGranted` to the app and closes the tab. The app sends the query again. This time the Orchestration Engine sends one sub-query each to the Identity Registry Adapter and the Civil Registry, in parallel, and merges their answers.

## Authentication

- **Consumer apps.** A consumer app gets a token from ThunderID with the client credentials grant, through the gateway, for the resource `OE_AUDIENCE` with the scope `getdata`.
  - The gateway accepts only such tokens on `/public/graphql`, and answers anything else with 401 ([routes](../ndx/config/gateway/README.md#routes)).
  - The Orchestration Engine checks the token again ([OpenNDX's token rules](https://github.com/openndx/openndx/blob/v0.7.0/cmd/oe/AUTHENTICATION.md)).
  - It takes the application's identity from the token's `client_id`. That must be `passport-app`, the application the demo grants are for.
- **Citizens.** A citizen signs in to the Consent Portal with their account in FUDI, through ThunderID ([how citizens sign in](../ndx/config/thunderid/README.md#how-citizens-sign-in)). The portal's token is ThunderID's. Its `nic` claim comes from FUDI, and the gateway's rate limit and the Consent Engine both read it.
- **Orchestration Engine to the providers** ([`oe.yaml`](../ndx/config/openndx/oe.yaml)):
  - **Civil Registry.** The Orchestration Engine gets a token from the Civil Registry's own token endpoint, with the client credentials in `CIVIL_REGISTRY_CLIENT_ID` and `CIVIL_REGISTRY_CLIENT_SECRET`.
  - **Identity Registry Adapter.** The Orchestration Engine sends `IDENTITY_REGISTRY_API_KEY` in a `Choreo-API-Key` header, which the adapter doesn't check ([#94](https://github.com/openndx/demo-farajaland/issues/94)). The adapter sends its own key to the Identity Registry API in `X-API-KEY`.

## Data and Policies

- **The consumer schema.** [`ndx/schema.graphql`](../ndx/schema.graphql) defines `personInfo(nic)`, and maps each of its fields to a provider's field with `@sourceInfo`:
  - `fullName`, `otherNames`, `address` and `profession` come from the Identity Registry (`identity-registry-v1`);
  - `name`, `dateOfBirth`, `sex` and `birthInfo` come from the Civil Registry (`civil-registry-v1`).
- **Field policies and grants.** The demo's field policies and access grants are in [`demo.sql`](../ndx/migrations/pdp/seed/demo.sql), which the [migrations](../ndx/migrations/README.md#demo-field-policies-and-grants) load. All ten fields need both an access grant and the citizen's consent. `passport-app`'s grants expire `DEMO_ACCESS_GRANT_TTL` after they're seeded.
- **Consent duration.** An approved consent lasts one hour: the Orchestration Engine asks for no duration, and an hour is the Consent Engine's default ([consent lifecycle](https://github.com/openndx/openndx/blob/v0.7.0/cmd/ce/CONSENT_LIFECYCLE.md)).
- **The Vehicle Registry** isn't connected to the exchange; [its README](../members/vehicle-registry/data-sources/vehicle-registry-api/README.md) says why.

## Data Integrators

OpenNDX queries every provider over GraphQL. The Civil Registry serves GraphQL itself. The Identity Registry has a REST API, so a data integrator, the [Identity Registry Adapter](../members/identity-registry/data-sources/identity-registry-adapter/README.md), serves GraphQL in front of it: it answers each `person` query with a `GET /person/{nic}` to the [Identity Registry API](../members/identity-registry/data-sources/identity-registry-api/README.md).

## Dependencies

| Dependency                                                                           | Used for                                                         | License            |
| ------------------------------------------------------------------------------------ | ---------------------------------------------------------------- | ------------------ |
| [OpenNDX](https://github.com/openndx/openndx)                                        | The Orchestration Engine, PDP, Consent Engine and Consent Portal | Apache-2.0         |
| [WSO2 API Platform](https://github.com/wso2/api-platform)                            | The API gateway                                                  | Apache-2.0         |
| [ThunderID](https://github.com/thunder-id/thunderid)                                 | The exchange's identity provider, and FUDI                       | Apache-2.0         |
| [Argus](https://github.com/LSFLK/argus)                                              | The audit service                                                | Apache-2.0         |
| [PostgreSQL](https://www.postgresql.org/)                                            | The databases                                                    | PostgreSQL License |
| [OpenNSW/tools](https://github.com/OpenNSW/tools)                                    | The `migrate` command                                            | Apache-2.0         |
| [Ballerina](https://ballerina.io/)                                                   | The Identity Registry API and its adapter                        | Apache-2.0         |
| [FastAPI](https://fastapi.tiangolo.com/) and [Strawberry](https://strawberry.rocks/) | The Civil Registry API and the Vehicle Registry API              | MIT                |
| [React](https://react.dev/) and [Express](https://expressjs.com/)                    | The passport app                                                 | MIT                |

## Standards

- [GraphQL](https://spec.graphql.org/) for the consumer's queries and the queries to the providers.
- [OAuth 2.0](https://www.rfc-editor.org/rfc/rfc6749.html):
  - the client credentials grant for consumer apps and for the Civil Registry;
  - the authorization code grant with [PKCE](https://www.rfc-editor.org/rfc/rfc7636.html) for the Consent Portal.
- [OpenID Connect](https://openid.net/specs/openid-connect-core-1_0.html) for the citizen's sign-in, from the Consent Portal to ThunderID, and from ThunderID to FUDI.
- [JSON Web Tokens](https://www.rfc-editor.org/rfc/rfc7519.html): ThunderID's and FUDI's, each checked against its issuer's [JSON Web Key Set](https://www.rfc-editor.org/rfc/rfc7517.html), and the Civil Registry's own, which it signs with a key it generates at startup.
- [OpenAPI 3.0](https://spec.openapis.org/oas/v3.0.3) for the Identity Registry API, in [`main_openapi.yaml`](../members/identity-registry/data-sources/identity-registry-api/main_openapi.yaml).
