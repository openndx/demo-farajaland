# Mock Civil Registry GraphQL Service

A mock Civil Registry for the Farajaland demo. It answers one GraphQL lookup: `getPersonInfo(nic)` returns a person's birth registration, or `null` if none is registered. The exchange's Orchestration Engine queries it as the provider `civil-registry-v1`, with a token from this service's own token endpoint.

## Features

- GraphQL API built with FastAPI and Strawberry; the GraphQL IDE is off
- OAuth 2.0 client credentials: every GraphQL request needs a Bearer token
- Mock data in `mock_data.json`, re-read when the file changes
- Health check at `/health`

## Running

With Docker:

```bash
docker build -t farajaland/civil-registry-api:local .
docker run --rm -p 8080:8080 \
  -v "$PWD/mock_data.json:/app/mock_data.json:ro" \
  farajaland/civil-registry-api:local
```

The image contains a copy of `mock_data.json`; mounting this folder's copy over it lets edits reach the running service.

With Python 3.11, the image's version:

```bash
pip install -r requirements.txt
python main.py
```

`python main.py` reloads the service when a file changes. `start.sh` installs the requirements and then runs `main.py`. At startup the service writes its OpenAPI description to `openapi.json` in its working directory.

| Variable | Default | Meaning                          |
| -------- | ------- | -------------------------------- |
| `PORT`   | `8080`  | The port the service listens on. |

In the Farajaland stack, `members/run-member-services.sh` runs the published image; see [Member services](../../../README.md).

## Endpoints

- `POST /oauth/token`: a token for a registered client.
  - The client ID and secret go in an `Authorization: Basic` header, and `grant_type=client_credentials` in the form body.
  - Wrong credentials get HTTP 401, `{"detail":"Invalid client credentials"}`.
  - Another grant type gets HTTP 400.
- `POST /graphql`: the GraphQL API, with the token in `Authorization: Bearer`.
  - A request without a token gets HTTP 403, `{"detail":"Not authenticated"}`.
  - An expired token gets HTTP 401, `{"detail":"Token has expired"}`.
  - A malformed token, or one issued before the service restarted, gets HTTP 500 ([#94](https://github.com/openndx/demo-farajaland/issues/94)).
- `GET /health`, `GET /`, `GET /docs`, `GET /redoc` and `GET /openapi.json` need no token. `/docs` and `/redoc` describe the REST endpoints only; the GraphQL schema is below.

## Clients and Tokens

The service accepts these clients, which `oauth2.py` lists ([#94](https://github.com/openndx/demo-farajaland/issues/94)):

| Client ID      | Secret           | Used by                                                                                                                          |
| -------------- | ---------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `test_client`  | `test_secret`    | The Orchestration Engine, as `CIVIL_REGISTRY_CLIENT_ID` and `CIVIL_REGISTRY_CLIENT_SECRET` in [`ndx/.env`](../../../../ndx/.env) |
| `client_app_2` | `secret_key_456` | Nothing in this repository                                                                                                       |

A token is an HS256 JWT, valid for 60 minutes. The service signs tokens with a key it generates at startup, and keeps the tokens it issued in memory. So a restart invalidates every token.

## GraphQL Schema

The schema, as the service reports it. Strawberry's federation support adds `_service`.

```graphql
"""Date (isoformat)"""
scalar Date

type Father {
  name: String!
  nic: String!
  birthDate: Date!
  birthPlace: String!
  race: String!
}

type Informant {
  signature: String!
  fullName: String!
  residence: String!
  relationshipToBaby: String!
  nic: String!
}

type Mother {
  name: String!
  nic: String!
  birthDate: Date!
  birthPlace: String!
  race: String!
  ageAtBirth: Int!
}

type PersonData {
  id: Int!
  brNo: String!
  nic: ID!
  district: String!
  division: String!
  birthDate: Date!
  birthPlace: String!
  name: String!
  sex: String!
  areParentsMarried: Boolean!
  isGrandfatherBornInCountry: Boolean!
  father: Father!
  mother: Mother!
  dateOfRegistration: Date!
  registrarSignature: String!
  informant: Informant!
}

type Query {
  _service: _Service!

  """Get person information by NIC"""
  healthCheck: String!

  """Get person information by NIC"""
  getPersonInfo(nic: ID!): PersonData
}

scalar _Any

type _Service {
  sdl: String!
}
```

`healthCheck` returns `Healthy - Authenticated as: <client ID>`.

## Examples

Get a token, then the birth registration of Suresh Fernando:

```bash
TOKEN=$(curl -sS -u test_client:test_secret -d grant_type=client_credentials \
  http://localhost:8080/oauth/token | jq -r .access_token)

curl -sS http://localhost:8080/graphql \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  --data '{"query": "query($nic: ID!) { getPersonInfo(nic: $nic) { brNo name sex birthDate birthPlace district } }", "variables": {"nic": "FL-4829105736"}}'
```

```json
{"data": {"getPersonInfo": {"brNo": "BR1995001", "name": "Suresh Fernando", "sex": "Male", "birthDate": "1995-12-01", "birthPlace": "Central General Hospital", "district": "Central"}}}
```

A NIC with no registration returns `{"data": {"getPersonInfo": null}}`.

## Mock Data

`mock_data.json` lists each birth registration under `birth`. These are the sample people, whom the Identity Registry's mock data also holds:

| NIC             | Name            | District |
| --------------- | --------------- | -------- |
| `FL-4829105736` | Suresh Fernando | Central  |
| `FL-6081734925` | Gomesh Fernando | Northern |
| `FL-2954817360` | Naresh Fernando | Southern |
| `FL-7316048259` | Ramesh Fernando | Eastern  |
| `FL-3647209158` | Dinesh Fernando | Western  |
| `FL-9172563804` | Mahesh Fernando | Harbor   |

The service reads the file again when its modification time is later than at its last load, so edits take effect without a restart. A copy restored with an older modification time isn't read until the service restarts. If an edited file can't be loaded, the service keeps serving the last data it loaded.

## Tests

```bash
pip install -r requirements-dev.txt
pytest
```

The tests check that `mock_data.json` loads, the lookup by NIC, and that the
logs hold no NIC: neither a lookup nor a rejected request writes one, and a
failing resolver is logged by field and exception type only.

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
