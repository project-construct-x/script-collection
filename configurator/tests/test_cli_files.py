# Copyright (c) 2026 Bergische Universitaet Wuppertal
#
# This program and the accompanying materials are made available under the
# terms of the Apache License, Version 2.0 which is available at
# https://www.apache.org/licenses/LICENSE-2.0
#
# SPDX-License-Identifier: Apache-2.0

from pathlib import Path

import pytest

from edc_cli import select_file


def test_upload_selection_ignores_git_placeholder(monkeypatch, tmp_path: Path, capsys) -> None:
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    (uploads / ".gitkeep").touch()
    source = uploads / "delivery-note.json"
    source.write_text("{}", encoding="utf-8")
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr("builtins.input", lambda prompt: "0")

    assert select_file(None) == source
    output = capsys.readouterr().out
    assert "[0] delivery-note.json" in output
    assert ".gitkeep" not in output


def test_upload_directory_with_only_placeholder_is_empty(monkeypatch, tmp_path: Path) -> None:
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    (uploads / ".gitkeep").touch()
    monkeypatch.chdir(tmp_path)

    with pytest.raises(ValueError, match="uploads directory is empty"):
        select_file(None)
