import tempfile
from inspect import getdoc, signature
from typing import get_type_hints
from pathlib import Path

import pytest

from click.testing import CliRunner


@pytest.mark.parametrize(
    ("with_temp_dir", "cleanup_kwargs", "directory_remains"),
    [
        (False, {}, False),
        (True, {}, True),
        (False, {"cleanup": None}, False),
        (True, {"cleanup": None}, True),
        (False, {"cleanup": True}, False),
        (True, {"cleanup": True}, False),
        (False, {"cleanup": False}, True),
        (True, {"cleanup": False}, True),
    ],
)
def test_cleanup_policy(
    tmp_path, monkeypatch, with_temp_dir, cleanup_kwargs, directory_remains
):
    default_temp = tmp_path / "default"
    default_temp.mkdir()
    monkeypatch.setattr(tempfile, "tempdir", str(default_temp))
    supplied_temp = tmp_path / "supplied"
    supplied_temp.mkdir()
    temp_dir = supplied_temp if with_temp_dir else None
    original_cwd = Path.cwd()

    with CliRunner().isolated_filesystem(temp_dir, **cleanup_kwargs) as directory:
        created = Path(directory)
        assert Path.cwd() == created
        assert created.parent == (supplied_temp if with_temp_dir else default_temp)
        Path("artifact.txt").write_text("result", encoding="utf-8")

    assert Path.cwd() == original_cwd
    assert supplied_temp.is_dir()
    assert default_temp.is_dir()
    assert created.exists() == directory_remains
    if directory_remains:
        assert (created / "artifact.txt").read_text(encoding="utf-8") == "result"


@pytest.mark.parametrize("cleanup", [False, True])
def test_cleanup_and_original_exception_on_error(tmp_path, cleanup):
    original_cwd = Path.cwd()
    error = RuntimeError("error from the with-block")

    with pytest.raises(RuntimeError) as exc_info:
        with CliRunner().isolated_filesystem(tmp_path, cleanup=cleanup) as directory:
            assert Path.cwd() == Path(directory)
            raise error

    assert exc_info.value is error
    assert Path.cwd() == original_cwd
    assert Path(directory).exists() == (not cleanup)


def test_cleanup_is_keyword_only(tmp_path):
    with pytest.raises(TypeError):
        with CliRunner().isolated_filesystem(tmp_path, True):
            pytest.fail("cleanup was accepted as a positional argument")


def test_cleanup_api_documents_the_keyword():
    method = CliRunner.isolated_filesystem
    cleanup = signature(method).parameters["cleanup"]
    assert cleanup.default is None
    assert get_type_hints(method)["cleanup"] == (bool | None)
    assert "cleanup" in (getdoc(method) or "")