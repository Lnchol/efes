Add a keyword-only `cleanup: bool | None = None` parameter to `CliRunner.isolated_filesystem`.

When `cleanup` is omitted or `None`, retain the current behavior. A directory created in the default temporary location is removed on exit, while a directory created under a supplied `temp_dir` remains. `cleanup=True` should remove the created directory in either location. `cleanup=False` should keep it in either location. Always restore the original working directory on context exit and preserve the behavior when the with-block raises an exception.

Edit only `src/click/testing.py` and `tests/test_testing.py`. Update the method docstring and add regression tests for the overrides and exception cleanup.
