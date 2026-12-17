# SPDX-License-Identifier: Apache-2.0
# Copyright (c) 2026 Lanka Software Foundation

import logging

import pytest

import main
from mock_data import load_mock_data

SURESH = "FL-4829105736"
BY_NIC = "query($nic: ID!) { getPersonInfo(nic: $nic) { brNo name } }"


def run(query, variables=None):
    return main.schema.execute_sync(query, variable_values=variables)


def test_mock_data_loads():
    # load_mock_data() builds every record, so a missing or renamed key fails.
    nics = [record.nic for record in load_mock_data()["birth"]]
    assert SURESH in nics


def test_get_person_info_returns_the_registration_and_prints_no_nic(capsys):
    result = run(BY_NIC, {"nic": SURESH})
    assert result.errors is None
    assert result.data == {"getPersonInfo": {"brNo": "BR1995001", "name": "Suresh Fernando"}}
    assert SURESH not in capsys.readouterr().out


# Each request carries a NIC, and the service rejects it.
@pytest.mark.parametrize(
    ("query", "variables"),
    [
        ('{ getPersonInfo(nic: "FL-4829105736") { colour } }', None),  # a field that doesn't exist
        ('{ getPersonInfo(nic: "FL-4829105736" { name } }', None),  # a syntax error
        (BY_NIC, {"nic": {"nic": SURESH}}),  # a variable of the wrong type
    ],
)
def test_a_rejected_request_stays_out_of_the_logs(caplog, query, variables):
    caplog.set_level(logging.DEBUG)
    result = run(query, variables)
    assert result.errors
    assert SURESH not in caplog.text


def test_a_resolver_failure_is_logged_without_its_message(caplog, monkeypatch):
    def fail():
        raise RuntimeError(f"no registration for {SURESH}")

    monkeypatch.setattr(main, "load_mock_data", fail)
    caplog.set_level(logging.DEBUG)
    result = run(BY_NIC, {"nic": SURESH})
    assert result.data == {"getPersonInfo": None}
    records = [r for r in caplog.records if r.name == main.logger.name]
    assert [r.levelno for r in records] == [logging.ERROR]
    assert records[0].getMessage().startswith("Resolving getPersonInfo raised RuntimeError\n")
    assert SURESH not in caplog.text
