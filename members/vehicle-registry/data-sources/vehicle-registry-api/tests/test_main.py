# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Lanka Software Foundation

import json
import logging
import os
import re

import pytest
from fastapi.testclient import TestClient

import main
from mock_data import VehicleStore, parse

API_KEY = "test-key"

SURESH = "FL-4829105736"
RAMESH = "FL-7316048259"
# The six sample people, as in the Identity and Civil Registries' mock data.
SAMPLE_NICS = {
    SURESH,
    "FL-6081734925",
    "FL-2954817360",
    RAMESH,
    "FL-3647209158",
    "FL-9172563804",
}

# Each lookup's operation, in the form the Orchestration Engine sends.
BY_OWNER = """
query Queryvehicle_registry_v1($ownerNic: ID!) {
  vehicles(ownerNic: $ownerNic) {
    registrationNumber chassisNumber make model yearOfManufacture vehicleClass { name code } ownerNic
  }
}"""
BY_REGISTRATION_NUMBER = """
query Queryvehicle_registry_v1($registrationNumber: String!) {
  vehicle(registrationNumber: $registrationNumber) {
    registrationNumber chassisNumber make model yearOfManufacture vehicleClass { name code } ownerNic
  }
}"""
BY_CHASSIS_NUMBER = """
query Queryvehicle_registry_v1($chassisNumber: String!) {
  vehicleByChassisNumber(chassisNumber: $chassisNumber) {
    registrationNumber chassisNumber make model yearOfManufacture vehicleClass { name code } ownerNic
  }
}"""

COROLLA = {
    "registrationNumber": "CEN-4821",
    "chassisNumber": "FY2DV1MCXCE0819U9",
    "make": "Toyota",
    "model": "Corolla",
    "yearOfManufacture": 2019,
    "vehicleClass": {"name": "Motor car", "code": "B"},
    "ownerNic": SURESH,
}
MOTORCYCLE = {
    "registrationNumber": "CEN-7305",
    "chassisNumber": "SH25ATSNMZGSCG5SF",
    "make": "Honda",
    "model": "CB500X",
    "yearOfManufacture": 2021,
    "vehicleClass": {"name": "Motorcycle", "code": "A"},
    "ownerNic": SURESH,
}


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setenv(main.API_KEY_SETTING, API_KEY)
    return TestClient(main.create_app())


def graphql(client, query, variables, api_key=API_KEY):
    headers = {} if api_key is None else {"X-API-Key": api_key}
    return client.post("/graphql", json={"query": query, "variables": variables}, headers=headers)


@pytest.mark.parametrize("api_key", [None, "wrong-key"])
def test_graphql_needs_the_api_key(client, api_key):
    response = graphql(client, BY_OWNER, {"ownerNic": SURESH}, api_key=api_key)
    assert response.status_code == 401


def test_health_needs_no_key(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"


@pytest.mark.parametrize("value", [None, ""])
def test_app_needs_an_api_key(monkeypatch, value):
    if value is None:
        monkeypatch.delenv(main.API_KEY_SETTING, raising=False)
    else:
        monkeypatch.setenv(main.API_KEY_SETTING, value)
    with pytest.raises(RuntimeError, match=main.API_KEY_SETTING):
        main.create_app()


def test_vehicles_lists_everything_the_owner_has(client):
    response = graphql(client, BY_OWNER, {"ownerNic": SURESH})
    assert response.status_code == 200
    assert response.json() == {"data": {"vehicles": [COROLLA, MOTORCYCLE]}}


@pytest.mark.parametrize("nic", [RAMESH, "FL-0000000000"])
def test_vehicles_is_empty_for_an_owner_with_none(client, nic):
    response = graphql(client, BY_OWNER, {"ownerNic": nic})
    assert response.json() == {"data": {"vehicles": []}}


def test_owner_nic_is_an_id(client):
    # The exchange maps its String! nic to ID!, so its argMapping needs targetArgType: "ID!".
    query = BY_OWNER.replace("$ownerNic: ID!", "$ownerNic: String!")
    errors = graphql(client, query, {"ownerNic": SURESH}).json()["errors"]
    assert "ID!" in errors[0]["message"]


@pytest.mark.parametrize("number", ["CEN-4821", " cen-4821 "])
def test_vehicle_finds_one_by_registration_number(client, number):
    response = graphql(client, BY_REGISTRATION_NUMBER, {"registrationNumber": number})
    assert response.json() == {"data": {"vehicle": COROLLA}}


# The chassis number doesn't match: each lookup searches its own numbers.
@pytest.mark.parametrize("number", ["ABC-0000", "", "FY2DV1MCXCE0819U9"])
def test_vehicle_is_null_for_an_unknown_registration_number(client, number):
    response = graphql(client, BY_REGISTRATION_NUMBER, {"registrationNumber": number})
    assert response.json() == {"data": {"vehicle": None}}


@pytest.mark.parametrize("number", ["FY2DV1MCXCE0819U9", " fy2dv1mcxce0819u9 "])
def test_vehicle_by_chassis_number_finds_one(client, number):
    response = graphql(client, BY_CHASSIS_NUMBER, {"chassisNumber": number})
    assert response.json() == {"data": {"vehicleByChassisNumber": COROLLA}}


# The registration number doesn't match: each lookup searches its own numbers.
@pytest.mark.parametrize("number", ["AAAAAAAAAAAAAAAAA", "", "CEN-4821"])
def test_vehicle_by_chassis_number_is_null_for_an_unknown_number(client, number):
    response = graphql(client, BY_CHASSIS_NUMBER, {"chassisNumber": number})
    assert response.json() == {"data": {"vehicleByChassisNumber": None}}


# Each request carries a NIC or a plate, and the service rejects it.
@pytest.mark.parametrize(
    ("query", "variables"),
    [
        ('{ vehicles(ownerNic: "FL-4829105736") { colour } }', None),  # a field that doesn't exist
        ('{ vehicle(registrationNumber: "CEN-4821" { make } }', None),  # a syntax error
        (BY_OWNER, {"ownerNic": {"nic": SURESH}}),  # a variable of the wrong type
    ],
)
def test_a_rejected_request_stays_out_of_the_logs(client, caplog, query, variables):
    caplog.set_level(logging.DEBUG)
    response = graphql(client, query, variables)
    assert response.json()["errors"]
    assert SURESH not in caplog.text
    assert "CEN-4821" not in caplog.text


def test_a_resolver_failure_is_logged_without_its_message(client, caplog, monkeypatch):
    def fail(self, nic):
        raise RuntimeError(f"no vehicles for {nic}")

    monkeypatch.setattr(VehicleStore, "owned_by", fail)
    caplog.set_level(logging.DEBUG)
    response = graphql(client, BY_OWNER, {"ownerNic": SURESH})
    assert response.json()["data"] is None
    records = [r for r in caplog.records if r.name == main.logger.name]
    assert [r.levelno for r in records] == [logging.ERROR]
    assert records[0].getMessage().startswith("Resolving vehicles raised RuntimeError\n")
    assert SURESH not in caplog.text


def test_readme_shows_the_schema():
    readme = main.DATA_PATH.with_name("README.md").read_text(encoding="utf-8")
    block = re.search(r"## GraphQL Schema\n\n```graphql\n(.*?)```", readme, re.DOTALL)
    assert block, "README.md needs a graphql block under ## GraphQL Schema"
    assert block.group(1).strip() == main.schema.as_str().strip()


def test_mock_data_is_consistent():
    VehicleStore(main.DATA_PATH)  # every record loads
    records = json.loads(main.DATA_PATH.read_text(encoding="utf-8"))["vehicles"]
    numbers = [r["registration_number"] for r in records]
    assert len(numbers) == len(set(numbers)), "registration numbers must be unique"
    for number in numbers:
        # Three letters and four digits, so a number never looks like a NIC.
        assert re.fullmatch(r"[A-Z]{3}-[0-9]{4}", number), number
    chassis_numbers = [r["chassis_number"] for r in records]
    assert len(chassis_numbers) == len(set(chassis_numbers)), "chassis numbers must be unique"
    for number in chassis_numbers:
        # 17 characters from the VIN alphabet in ISO 3779: digits, and capital letters except I, O and Q.
        assert re.fullmatch(r"[A-HJ-NPR-Z0-9]{17}", number), number
    owners = {r["owner_nic"] for r in records}
    assert owners <= SAMPLE_NICS, owners - SAMPLE_NICS
    assert sum(r["owner_nic"] == SURESH for r in records) >= 2, "Suresh shows the list case"
    assert SAMPLE_NICS - owners, "someone should own no vehicle, for the empty case"


def write(path, vehicles, mtime_ns):
    path.write_text(json.dumps({"vehicles": vehicles}), encoding="utf-8")
    os.utime(path, ns=(mtime_ns, mtime_ns))


def record(number, make, chassis_number="AAAAAAAAAAAAAAAAA"):
    return {
        "registration_number": number,
        "chassis_number": chassis_number,
        "owner_nic": SURESH,
        "make": make,
        "model": "Model",
        "year_of_manufacture": 2020,
        "vehicle_class": {"code": "B", "name": "Motor car"},
    }


# The second number differs from the first only in case and spaces.
@pytest.mark.parametrize(
    ("second", "kind"),
    [
        (record(" one-0001 ", "Honda", chassis_number="BBBBBBBBBBBBBBBBB"), "registration number"),
        (record("TWO-0002", "Honda", chassis_number=" aaaaaaaaaaaaaaaaa "), "chassis number"),
    ],
)
def test_parse_rejects_a_number_used_twice(second, kind):
    first = record("ONE-0001", "Toyota")
    with pytest.raises(ValueError, match=f"^{kind} .* is used twice$"):
        parse({"vehicles": [first, second]})


def test_store_reloads_a_changed_file_and_keeps_the_last_good_data(tmp_path):
    path = tmp_path / "mock_data.json"
    write(path, [record("ONE-0001", "Toyota")], 1_000_000_000)
    store = VehicleStore(path)
    assert store.find_by_registration_number("ONE-0001").make == "Toyota"

    write(path, [record("ONE-0001", "Honda")], 2_000_000_000)
    assert store.find_by_registration_number("ONE-0001").make == "Honda"
    assert store.find_by_chassis_number("AAAAAAAAAAAAAAAAA").make == "Honda"

    path.write_text("{ not json", encoding="utf-8")
    os.utime(path, ns=(3_000_000_000, 3_000_000_000))
    assert store.find_by_registration_number("ONE-0001").make == "Honda"
    assert [v.make for v in store.owned_by(SURESH)] == ["Honda"]
