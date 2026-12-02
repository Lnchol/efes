Fix the regression where nested Click commands ignore defaults supplied through a group's `default_map`.

A child context should inherit the parent map entry keyed by its registered command name when the child has no map of its own. This should work across multiple levels of groups. A sibling's entry or a group's own option defaults should never become the child's defaults. Keep existing parameter precedence so the command line and environment override mapped defaults, and preserve explicit child maps, including an empty map.

Edit only `src/click/core.py` and `tests/test_defaults.py`. Add a regression test that exercises the nested defaults through `CliRunner`.
