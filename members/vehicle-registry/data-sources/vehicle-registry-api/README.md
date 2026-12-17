# Mock Vehicle Registry GraphQL Service

A mock Vehicle Registry for the Farajaland demo. It answers three GraphQL lookups:

- `vehicle(registrationNumber)`: one vehicle, or `null` if none is registered;
- `vehicleByChassisNumber(chassisNumber)`: one vehicle, or `null` if none is
  registered;
- `vehicles(ownerNic)`: every vehicle registered to an owner, or `[]`.

Each vehicle has its registration number, chassis number, make, model, year of
manufacture, class and owner's NIC.

The exchange doesn't route queries to it, and `members/run-member-services.sh`
doesn't run it. OpenNDX 0.7, which this stack runs, requires a NIC in every
query, so a lookup by registration or chassis number can't go through the
Orchestration Engine.

## Features

- GraphQL API built with FastAPI and Strawberry
- An API key on every GraphQL request (`X-API-Key`)
- Mock data in `mock_data.json`, re-read when the file changes
- Health check at `/health`

## Running

With Docker:

```bash
docker build -t farajaland/vehicle-registry-api:local .
docker run --rm -p 8084:8084 \
  -e VEHICLE_REGISTRY_API_KEY=demo-vehicle-registry-api-key \
  farajaland/vehicle-registry-api:local
```

With Python 3.11 or later:

```bash
pip install -r requirements.txt
VEHICLE_REGISTRY_API_KEY=demo-vehicle-registry-api-key python main.py
```

| Variable                   | Default | Meaning                                                                              |
| -------------------------- | ------- | ------------------------------------------------------------------------------------ |
| `VEHICLE_REGISTRY_API_KEY` | none    | The key callers send in `X-API-Key`. Required: the service doesn't start without it. |
| `PORT`                     | `8084`  | The port the service listens on.                                                     |

## Endpoints

- `POST /graphql`: the GraphQL API. A request without the right `X-API-Key`
  gets HTTP 401. Queries over GET and the GraphQL IDE are off.
- `GET /health`: needs no key and returns no data.

## GraphQL Schema

```graphql
type Query {
  """
  The vehicle with this registration number, or null if none is registered. Case and surrounding spaces are ignored.
  """
  vehicle(registrationNumber: String!): Vehicle

  """
  The vehicle with this chassis number, or null if none is registered. Case and surrounding spaces are ignored.
  """
  vehicleByChassisNumber(chassisNumber: String!): Vehicle

  """
  The vehicles registered to the owner with this NIC; empty if there are none.
  """
  vehicles(ownerNic: ID!): [Vehicle!]!
}

"""A registered vehicle."""
type Vehicle {
  """The number on the vehicle's plates, such as CEN-4821."""
  registrationNumber: String!

  """The 17-character vehicle identification number (VIN) on the chassis."""
  chassisNumber: String!
  make: String!
  model: String!
  yearOfManufacture: Int!
  vehicleClass: VehicleClass!

  """The NIC of the registered owner."""
  ownerNic: ID!
}

"""A vehicle class, such as B for a motor car."""
type VehicleClass {
  code: String!
  name: String!
}
```

## Examples

The vehicles registered to Suresh Fernando:

```bash
curl -sS http://localhost:8084/graphql \
  -H 'Content-Type: application/json' \
  -H 'X-API-Key: demo-vehicle-registry-api-key' \
  --data '{"query": "query($nic: ID!) { vehicles(ownerNic: $nic) { registrationNumber chassisNumber make model yearOfManufacture vehicleClass { code name } } }", "variables": {"nic": "FL-4829105736"}}'
```

```json
{"data": {"vehicles": [
  {"registrationNumber": "CEN-4821", "chassisNumber": "FY2DV1MCXCE0819U9", "make": "Toyota", "model": "Corolla", "yearOfManufacture": 2019, "vehicleClass": {"code": "B", "name": "Motor car"}},
  {"registrationNumber": "CEN-7305", "chassisNumber": "SH25ATSNMZGSCG5SF", "make": "Honda", "model": "CB500X", "yearOfManufacture": 2021, "vehicleClass": {"code": "A", "name": "Motorcycle"}}
]}}
```

One vehicle by its registration number, with its owner's NIC:

```bash
curl -sS http://localhost:8084/graphql \
  -H 'Content-Type: application/json' \
  -H 'X-API-Key: demo-vehicle-registry-api-key' \
  --data '{"query": "query($number: String!) { vehicle(registrationNumber: $number) { chassisNumber make model ownerNic } }", "variables": {"number": "CEN-4821"}}'
```

```json
{"data": {"vehicle": {"chassisNumber": "FY2DV1MCXCE0819U9", "make": "Toyota", "model": "Corolla", "ownerNic": "FL-4829105736"}}}
```

One vehicle by its chassis number:

```bash
curl -sS http://localhost:8084/graphql \
  -H 'Content-Type: application/json' \
  -H 'X-API-Key: demo-vehicle-registry-api-key' \
  --data '{"query": "query($number: String!) { vehicleByChassisNumber(chassisNumber: $number) { registrationNumber make model ownerNic } }", "variables": {"number": "FY2DV1MCXCE0819U9"}}'
```

```json
{"data": {"vehicleByChassisNumber": {"registrationNumber": "CEN-4821", "make": "Toyota", "model": "Corolla", "ownerNic": "FL-4829105736"}}}
```

A number that isn't registered gives `null`. With `AAAAAAAAAAAAAAAAA` as the
chassis number, the same request returns:

```json
{"data": {"vehicleByChassisNumber": null}}
```

## Mock Data

`mock_data.json` lists each vehicle with its owner's NIC. The owners are the
sample people in the Identity and Civil Registries' mock data:

| Registration number | Chassis number      | Vehicle             | Class                   | Owner                             |
| ------------------- | ------------------- | ------------------- | ----------------------- | --------------------------------- |
| `CEN-4821`          | `FY2DV1MCXCE0819U9` | Toyota Corolla 2019 | B, Motor car            | Suresh Fernando (`FL-4829105736`) |
| `CEN-7305`          | `SH25ATSNMZGSCG5SF` | Honda CB500X 2021   | A, Motorcycle           | Suresh Fernando (`FL-4829105736`) |
| `NOR-1187`          | `W2A8FY19D4284C7N2` | Nissan Leaf 2022    | B, Motor car            | Gomesh Fernando (`FL-6081734925`) |
| `SOU-6402`          | `0TT708PDM7UEG5NEB` | Isuzu D-Max 2017    | C1, Light goods vehicle | Naresh Fernando (`FL-2954817360`) |
| `WES-2958`          | `AMBC21U2MMXUWH847` | Suzuki Swift 2020   | B, Motor car            | Dinesh Fernando (`FL-3647209158`) |
| `HAR-5530`          | `2VWVM6SWGE9VMHVEH` | Toyota HiAce 2015   | D1, Minibus             | Mahesh Fernando (`FL-9172563804`) |

Ramesh Fernando (`FL-7316048259`) owns no vehicle.

Registration numbers are three letters and four digits. Chassis numbers are
fictional: 17 characters from the VIN alphabet in ISO 3779, which is digits and
capital letters except I, O and Q. Neither looks like a NIC. Edits to
`mock_data.json` take effect without a restart. If an edited file can't be
loaded, the service keeps the last good data and logs a warning.

## Tests

```bash
pip install -r requirements-dev.txt
pytest
```

The tests send each lookup in the form the Orchestration Engine sends, and
check the API key, the three lookups, the mock data, and that the schema in
this README matches the code. They also check that the logs hold no NIC or
registration number: a rejected request isn't logged, and a failing resolver
is logged by field and exception type only.

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
