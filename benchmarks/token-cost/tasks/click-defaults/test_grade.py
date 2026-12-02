import click
import pytest
from click.testing import CliRunner


@pytest.mark.parametrize(
    ("arguments", "env_value", "expected"),
    [
        ([], None, "0 DEFAULT_MAP\n"),
        ([], "23", "23 ENVIRONMENT\n"),
        (["--count", "42"], "23", "42 COMMANDLINE\n"),
    ],
)
def test_nested_default_map(arguments, env_value, expected):
    @click.group()
    def cli():
        pass

    @cli.group()
    def workflow():
        pass

    @workflow.command("make-plan")
    @click.option("--count", default=10, envvar="EFES_FIXTURE_COUNT")
    @click.pass_context
    def make_plan(ctx, count):
        click.echo(f"{count} {ctx.get_parameter_source('count').name}")

    result = CliRunner().invoke(
        cli,
        ["workflow", "make-plan", *arguments],
        default_map={
            "count": 90,
            "workflow": {
                "count": 80,
                "make-plan": {"count": 0},
                "other": {"count": 70},
            },
        },
        env={"EFES_FIXTURE_COUNT": env_value},
    )

    assert result.exit_code == 0, result.output
    assert result.output == expected


def test_context_respects_explicit_maps_and_ignores_unrelated_entries():
    parent_map = {"count": 80, "child": {"count": 2}, "sibling": {"count": 3}}

    with click.Context(click.Group("group"), default_map=parent_map) as parent:
        command = click.Command("child")
        inherited = click.Context(command, info_name="child", parent=parent)
        replaced = click.Context(
            command, info_name="child", parent=parent, default_map={"count": 1}
        )
        empty = click.Context(
            command, info_name="child", parent=parent, default_map={}
        )
        unlisted = click.Context(command, info_name="unlisted", parent=parent)
        unnamed = click.Context(command, parent=parent)

        assert inherited.lookup_default("count") == 2
        assert replaced.lookup_default("count") == 1
        assert empty.default_map == {}
        assert unlisted.default_map is None
        assert unnamed.default_map is None
        assert parent.default_map == {
            "count": 80, "child": {"count": 2}, "sibling": {"count": 3}
        }
