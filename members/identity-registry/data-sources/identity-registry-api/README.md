# Mock Identity Registry API

A mock Identity Registry for the Farajaland demo: a REST API that returns a person's identity record by NIC. The exchange doesn't call it directly. The [Identity Registry Adapter](../identity-registry-adapter/README.md), its data integrator, serves its records to the exchange over GraphQL.

## Features

- REST API built with Ballerina
- An API key on every request (`X-API-KEY`)
- Mock data in `mock_data.json`, read on every request
- An [OpenAPI description](main_openapi.yaml)

## Running

With Docker, from this folder:

```bash
docker build -t farajaland/identity-registry-api:local .
docker run --rm -p 9090:9090 \
  -v "$PWD/Config.toml:/home/ballerina/Config.toml:ro" \
  farajaland/identity-registry-api:local
```

With [Ballerina](https://ballerina.io/downloads/), the distribution in `Ballerina.toml`:

```bash
bal run
```

The service reads its settings from `Config.toml` in its working directory, or from `BAL_CONFIG_VAR_<NAME>` environment variables, such as `BAL_CONFIG_VAR_MOCK_API_KEY`. The image contains `mock_data.json` but not `Config.toml`.

| Setting          | Default          | Meaning                                                                              |
| ---------------- | ---------------- | ------------------------------------------------------------------------------------ |
| `PORT`           | none             | The port the service listens on. Required: the service doesn't start without it.     |
| `MOCK_API_KEY`   | none             | The key callers send in `X-API-KEY`. Required: the service doesn't start without it. |
| `MOCK_DATA_PATH` | `mock_data.json` | The file the records come from.                                                      |

`Config.toml` sets `PORT` to `9090` and `MOCK_API_KEY` to `your-api-key`. In the Farajaland stack, `members/run-member-services.sh` mounts this folder's `Config.toml` and `mock_data.json` into the published image; see [Member services](../../../README.md).

## Endpoints

`GET /person/{nic}` returns the record of the person with that NIC. [`main_openapi.yaml`](main_openapi.yaml) describes it.

- **401** with an empty body: the `X-API-KEY` header is missing or wrong.
- **404** with an empty body: no person has that NIC.
- **500** with Ballerina's JSON error body: `mock_data.json` can't be read or doesn't match the record type.

## Example

```bash
curl -sS -H 'X-API-KEY: your-api-key' http://localhost:9090/person/FL-4829105736
```

```json
{"nic":"FL-4829105736", "fullName":"Suresh Fernando", "otherNames":"Suresh", "sex":"MALE", "dateOfBirth":"1995-12-01", "permanentAddress":"105 Main Street, Central City 10000", "profession":"Software Engineer", "photo":"https://example.com/photo.jpg"}
```

## Mock Data

`mock_data.json` lists the six sample people, whom the [Civil Registry](../../../civil-registry/data-sources/civil-registry-api/README.md#mock-data) also holds. The service reads the file on every request, so edits take effect without a restart.

| NIC             | Name            | Profession        |
| --------------- | --------------- | ----------------- |
| `FL-4829105736` | Suresh Fernando | Software Engineer |
| `FL-6081734925` | Gomesh Fernando | Pilot             |
| `FL-2954817360` | Naresh Fernando | Army Commander    |
| `FL-7316048259` | Ramesh Fernando | Civil Engineer    |
| `FL-3647209158` | Dinesh Fernando | Doctor            |
| `FL-9172563804` | Mahesh Fernando | Politician        |

## Tests

The service has no tests.

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
