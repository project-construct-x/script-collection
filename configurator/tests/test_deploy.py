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
from deploy import INFRASTRUCTURE_SERVICES, _wait_for_wallet, start_infrastructure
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


@pytest.mark.parametrize("custom_downloads", [False, True])
def test_infrastructure_creates_directories_before_docker(monkeypatch, tmp_path: Path, custom_downloads) -> None:
    env_file = tmp_path / ".env"
    write_valid_config(env_file)
    stack_dir = tmp_path / "connector"
    downloads_dir = tmp_path / "received" if custom_downloads else stack_dir / "downloads"
    config = ConnectorConfig.from_env(env_file, connector_stack_dir=stack_dir, downloads_dir=downloads_dir)
    calls = []

    def check_directories(selected_config, services):
        assert selected_config is config
        assert (stack_dir / "share").is_dir()
        assert (stack_dir / "uploads").is_dir()
        assert downloads_dir.is_dir()
        calls.append(services)

    monkeypatch.setattr("deploy.prepare_vault_seeds", lambda selected_config: None)
    monkeypatch.setattr("deploy._start_services", check_directories)

    start_infrastructure(config)

    assert calls == [INFRASTRUCTURE_SERVICES]
    assert not (tmp_path / "share").exists()


def test_infrastructure_preserves_existing_directory_contents(monkeypatch, tmp_path: Path) -> None:
    env_file = tmp_path / ".env"
    write_valid_config(env_file)
    config = ConnectorConfig.from_env(env_file, connector_stack_dir=tmp_path)
    for name in ("share", "uploads", "downloads"):
        directory = tmp_path / name
        directory.mkdir()
        (directory / "existing.txt").write_text(name, encoding="utf-8")
    monkeypatch.setattr("deploy.prepare_vault_seeds", lambda selected_config: None)
    monkeypatch.setattr("deploy._start_services", lambda selected_config, services: None)

    start_infrastructure(config)
    start_infrastructure(config)

    for name in ("share", "uploads", "downloads"):
        assert (tmp_path / name / "existing.txt").read_text(encoding="utf-8") == name


def test_infrastructure_rejects_file_in_place_of_directory_before_docker(monkeypatch, tmp_path: Path) -> None:
    env_file = tmp_path / ".env"
    write_valid_config(env_file)
    config = ConnectorConfig.from_env(env_file, connector_stack_dir=tmp_path)
    source = tmp_path / "share"
    source.write_text("keep this file", encoding="utf-8")
    calls = []
    monkeypatch.setattr("deploy.prepare_vault_seeds", lambda selected_config: calls.append("seeds"))
    monkeypatch.setattr("deploy._start_services", lambda selected_config, services: calls.append("docker"))

    with pytest.raises(FileExistsError):
        start_infrastructure(config)

    assert calls == []
    assert source.read_text(encoding="utf-8") == "keep this file"
