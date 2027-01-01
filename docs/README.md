# Farajaland Documentation

Farajaland runs OpenNDX for a fictional country. A citizen's passport application fills itself in with data from two registries, once the citizen gives consent. If you're new, start with [setting up](SETUP.md), then follow the [walkthrough](WALKTHROUGH.md).

## Get Started

- [Setting up Farajaland](SETUP.md): start the stack with one script, change its settings, stop it, and fix common problems.
- [Walkthrough](WALKTHROUGH.md): a passport application with consent, in the browser and through the API.

## Run Farajaland

- [API gateway](../ndx/config/gateway/README.md): its routes, settings and HTTPS listener, and what changes in production.
- [ThunderID](../ndx/config/thunderid/README.md): the exchange's identity provider, the clients it holds, and how citizens sign in.
- [FUDI](../fudi/README.md): the citizens' identity provider, the demo citizens, and the sign-in page.
- [Database migrations](../ndx/migrations/README.md): the databases, and the demo field policies and grants.
- [Member services](../members/README.md): running the member services, and releasing their images.

## Understand Farajaland

- [Architecture](ARCHITECTURE.md): the components, what is exposed, how a query is answered, authentication, and the data and policies.
- OpenNDX v0.7.0, the version this stack runs:
  - [how the Orchestration Engine answers a query](https://github.com/openndx/openndx/blob/v0.7.0/cmd/oe/README.md#how-it-works);
  - [the policy model](https://github.com/openndx/openndx/blob/v0.7.0/cmd/pdp/POLICY_MODEL.md);
  - [the consent lifecycle](https://github.com/openndx/openndx/blob/v0.7.0/cmd/ce/CONSENT_LIFECYCLE.md).

## Reference

| Member service            | Overview                                                                                | API                                                                                                            |
| ------------------------- | --------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| Identity Registry API     | [README](../members/identity-registry/data-sources/identity-registry-api/README.md)     | [OpenAPI](../members/identity-registry/data-sources/identity-registry-api/main_openapi.yaml)                   |
| Identity Registry Adapter | [README](../members/identity-registry/data-sources/identity-registry-adapter/README.md) | [GraphQL schema](../members/identity-registry/data-sources/identity-registry-adapter/README.md#graphql-schema) |
| Civil Registry API        | [README](../members/civil-registry/data-sources/civil-registry-api/README.md)           | [GraphQL schema](../members/civil-registry/data-sources/civil-registry-api/README.md#graphql-schema)           |
| Vehicle Registry API      | [README](../members/vehicle-registry/data-sources/vehicle-registry-api/README.md)       | [GraphQL schema](../members/vehicle-registry/data-sources/vehicle-registry-api/README.md#graphql-schema)       |
| Online passport app       | [README](../members/immigration/applications/online-passport-app/README.md)             | [Endpoints](../members/immigration/applications/online-passport-app/README.md#endpoints)                       |

- [The consumer schema](../ndx/schema.graphql) maps each field the exchange serves to a provider's field.
- The settings, [the exchange's](../ndx/.env) and [FUDI's](../fudi/.env), have a comment on each one.

## Contribute

- [Contributing guide](../CONTRIBUTING.md): the Contributor License Agreement, the rules for code and docs, the tests, and pull requests.
- [Guidance for AI coding agents](../AGENTS.md)
- [Code of Conduct](../CODE_OF_CONDUCT.md)
- [Security policy](../SECURITY.md)
