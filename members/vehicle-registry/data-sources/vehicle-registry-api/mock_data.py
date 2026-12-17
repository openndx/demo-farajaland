# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Lanka Software Foundation

"""The mock vehicle registrations in mock_data.json, and their GraphQL types."""

import json
import logging
import os
from dataclasses import dataclass
from pathlib import Path

import strawberry

logger = logging.getLogger(__name__)


@strawberry.type(description="A vehicle class, such as B for a motor car.")
class VehicleClass:
    code: str
    name: str


@strawberry.type(description="A registered vehicle.")
class Vehicle:
    registration_number: str = strawberry.field(description="The number on the vehicle's plates, such as CEN-4821.")
    chassis_number: str = strawberry.field(
        description="The 17-character vehicle identification number (VIN) on the chassis."
    )
    make: str
    model: str
    year_of_manufacture: int
    vehicle_class: VehicleClass
    owner_nic: strawberry.ID = strawberry.field(description="The NIC of the registered owner.")


def normalize_number(value: str) -> str:
    """Registration and chassis numbers match regardless of case and surrounding spaces."""
    return value.strip().upper()


@dataclass(frozen=True)
class Registrations:
    """The vehicles, indexed by owner NIC, by registration number and by chassis number."""

    by_owner: dict[str, list[Vehicle]]
    by_registration_number: dict[str, Vehicle]
    by_chassis_number: dict[str, Vehicle]


def _index(vehicles: dict[str, Vehicle], number: str, vehicle: Vehicle, kind: str) -> None:
    key = normalize_number(number)
    if key in vehicles:
        raise ValueError(f"{kind} {number} is used twice")
    vehicles[key] = vehicle


def parse(raw: dict) -> Registrations:
    """Builds the indexes from mock_data.json's content. A missing key, or a
    registration or chassis number used twice, raises an error."""
    by_owner: dict[str, list[Vehicle]] = {}
    by_registration_number: dict[str, Vehicle] = {}
    by_chassis_number: dict[str, Vehicle] = {}
    for record in raw["vehicles"]:
        vehicle = Vehicle(
            registration_number=record["registration_number"],
            chassis_number=record["chassis_number"],
            make=record["make"],
            model=record["model"],
            year_of_manufacture=record["year_of_manufacture"],
            vehicle_class=VehicleClass(
                code=record["vehicle_class"]["code"],
                name=record["vehicle_class"]["name"],
            ),
            owner_nic=strawberry.ID(record["owner_nic"]),
        )
        _index(by_registration_number, vehicle.registration_number, vehicle, "registration number")
        _index(by_chassis_number, vehicle.chassis_number, vehicle, "chassis number")
        by_owner.setdefault(vehicle.owner_nic, []).append(vehicle)
    return Registrations(by_owner, by_registration_number, by_chassis_number)


class VehicleStore:
    """Serves the vehicles in a JSON file and re-reads it when it changes.

    The file is read when the store is created, so bad data stops the service
    from starting. Afterwards, a changed modification time reloads it. If the
    changed file can't be loaded, the last good data stays in use until the
    file changes again.
    """

    def __init__(self, path: Path):
        self._path = path
        self._mtime = os.stat(path).st_mtime_ns
        self._registrations = self._load()

    def _load(self) -> Registrations:
        with open(self._path, encoding="utf-8") as f:
            return parse(json.load(f))

    def _current(self) -> Registrations:
        try:
            mtime = os.stat(self._path).st_mtime_ns
        except OSError as err:
            logger.warning("Keeping the last good vehicle data: %s", err)
            return self._registrations
        if mtime != self._mtime:
            self._mtime = mtime
            try:
                self._registrations = self._load()
            except (OSError, ValueError, KeyError, TypeError) as err:
                logger.warning("Keeping the last good vehicle data: %s could not be loaded: %s", self._path, err)
        return self._registrations

    def owned_by(self, nic: str) -> list[Vehicle]:
        """The vehicles registered to the owner with this NIC, in file order."""
        return self._current().by_owner.get(nic, [])

    def find_by_registration_number(self, number: str) -> Vehicle | None:
        """The vehicle with this registration number, or None."""
        return self._current().by_registration_number.get(normalize_number(number))

    def find_by_chassis_number(self, number: str) -> Vehicle | None:
        """The vehicle with this chassis number, or None."""
        return self._current().by_chassis_number.get(normalize_number(number))
