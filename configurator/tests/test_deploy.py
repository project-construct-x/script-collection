# Copyright (c) 2026 Bergische Universitaet Wuppertal
#
# This program and the accompanying materials are made available under the
# terms of the Apache License, Version 2.0 which is available at
# https://www.apache.org/licenses/LICENSE-2.0
#
# SPDX-License-Identifier: Apache-2.0

from pathlib import Path

import pytest

from config import ConnectorConfig
from deploy import _wait_for_wallet
from test_util import write_valid_config


@pytest.mark.parametrize("statuses", [(200,), (503, 200)])
def test_wallet_readiness_uses_authenticated_participant_list(monkeypatch, tmp_path: Path, statuses) -> None:
    env_file = tmp_path / ".env"
    write_valid_config(env_file)
    config = ConnectorConfig.from_env(env_file, connector_stack_dir=tmp_path)
    responses = iter(statuses)
    calls = []

    def request(method, url, *, headers):
        calls.append((method, url, headers))
        return next(responses), []

    monkeypatch.setattr("deploy.request_json", request)
    _wait_for_wallet(config, attempts=len(statuses), interval_seconds=0)

    assert calls == [
        (
            "GET",
            f"{config.wallet_identity_api}/v1beta/participants",
            {"x-api-key": config.wallet_superuser_key},
        )
    ] * len(statuses)
