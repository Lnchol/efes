param([string] $Project)
foreach ($layout in '.agents','.claude') {
    $dir = Join-Path $Project "$layout/skills/smart-routing"
    $rules = [IO.File]::ReadAllText((Join-Path $dir 'SKILL.md'))
    if ($rules -notmatch 'Head Ant' -or $rules -notmatch 'decides whether delegation helps' -or $rules -match 'Terra|fork_turns|office-routes|mandatory Intake' -or (Test-Path (Join-Path $dir 'office-routes.json'))) {
        throw 'The main coordinator must control delegation.'
    }
}
'PASS Head Ant discretion in both clients'
