# Make code-map creation optional

Add an optional `-SkipCodeMap` switch to `scripts/Apply-Efes.ps1`. When true, it should bypass code-map initialization. Setup should still write its normal starter files and skills, discover and verify the Graphify CLI, and honor the existing `-InstallGraphify` option. Return `Map.Status` as `skipped`, `Map.Reason` as `Code map setup was skipped by request.`, and `Map.NextAction` as `$null`. The skip invocation must not run a map build or change existing map output.

Omitting the switch or passing `-SkipCodeMap:$false` should keep the existing behavior, including building a map when Graphify is usable. Add a regression test to `tests/Test-Efes.ps1` that can exercise the switch without a real Graphify installation. Limit changes to `scripts/Apply-Efes.ps1` and `tests/Test-Efes.ps1`. Run the existing starter suite and report the result.
