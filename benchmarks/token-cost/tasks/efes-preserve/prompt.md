# Report preserved starter files correctly

Fix a regression in the Efes starter installer. When setup finds an existing regular project-owned file at a path where it would otherwise add a starter file, its bytes should be retained and its relative path should appear in `Preserved` only. A missing starter file should still be written and listed in `Added`. An incompatible item, such as a directory occupying a file path, should still be listed in `Conflicts` and left alone.

Update `scripts/Apply-Efes.ps1` and add a regression test to `tests/Test-Efes.ps1`. Limit changes to those two files. Run the existing starter suite and report the result.
