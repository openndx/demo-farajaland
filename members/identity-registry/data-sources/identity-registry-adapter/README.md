# Identity Registry Adapter

The Identity Registry's data integrator for the Farajaland demo. The [Identity Registry API](../identity-registry-api/README.md) is a REST API, and OpenNDX queries providers over GraphQL. So this adapter serves one GraphQL lookup, `person(nic)`, and answers it from the REST API. The exchange's Orchestration Engine queries it as the provider `identity-registry-v1`.

## Features

- GraphQL API built with Ballerina, at `/`
- One query, `person(nic: ID!)`, answered by `GET /person/{nic}` on the Identity Registry API
- No key check on its own requests ([#94](https://github.com/openndx/demo-farajaland/issues/94))

## Running

With Docker, from this folder, against an Identity Registry API on port 9090 of the host:

```bash
docker build -t farajaland/identity-registry-adapter:local .
docker run --rm -p 9091:9091 \
  --add-host=host.docker.internal:host-gateway \
  -e BAL_CONFIG_VAR_SERVICEURL=http://host.docker.internal:9090 \
  -e BAL_CONFIG_VAR_CHOREOAPIKEY=your-api-key \
  farajaland/identity-registry-adapter:local
```

With [Ballerina](https://ballerina.io/downloads/), the distribution in `Ballerina.toml`, which reads `Config.toml` in this folder:

```bash
bal run
```

The adapter reads its settings from `Config.toml` in its working directory, or from `BAL_CONFIG_VAR_<NAME>` environment variables, with `<NAME>` in capitals. The image contains no `Config.toml`.

| Setting        | Default                                              | Meaning                                                                |
| -------------- | ---------------------------------------------------- | ---------------------------------------------------------------------- |
| `port`         | `9091`                                               | The port the adapter listens on.                                       |
| `serviceURL`   | The `CHOREO_MOCK_DRP_CONNECTION_SERVICEURL` variable | The URL of the Identity Registry API.                                  |
| `choreoApiKey` | The `CHOREO_MOCK_DRP_CONNECTION_APIKEY` variable     | The key the adapter sends to the Identity Registry API in `X-API-KEY`. |

`Config.toml` sets `serviceURL` to `http://localhost:9090` and `choreoApiKey` to `your-api-key`. In the Farajaland stack, `members/run-member-services.sh` sets them with `BAL_CONFIG_VAR_*` variables; see [Member services](../../../README.md).

## Endpoints

`POST /` is the GraphQL API. It allows browser requests from `http://localhost:5173` (CORS).

`person` returns `null`, with no error, when the Identity Registry API answers with an error or can't be reached: an unknown NIC, a wrong key or a stopped API all look the same. The adapter's log has the reason.

## GraphQL Schema

```graphql
type Query {
  person(nic: ID!): PersonData
}

type PersonData {
  nic: ID!
  fullName: String!
  otherNames: String!
  permanentAddress: String!
  profession: String!
  photo: String!
}
```

## Example

```bash
curl -sS http://localhost:9091/ \
  -H 'Content-Type: application/json' \
  --data '{"query": "query($nic: ID!) { person(nic: $nic) { nic fullName otherNames permanentAddress profession } }", "variables": {"nic": "FL-4829105736"}}'
```

```json
{"data":{"person":{"nic":"FL-4829105736", "fullName":"Suresh Fernando", "otherNames":"Suresh", "permanentAddress":"105 Main Street, Central City 10000", "profession":"Software Engineer"}}}
```

A NIC with no record returns `{"data":{"person":null}}`.

## Tests

```bash
bal test
```

The tests replace the Identity Registry API with a mock client, and check a found person and a missing one. CI runs them in the `ballerina/ballerina` image (`.github/workflows/ci.yml`).

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
