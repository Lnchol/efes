# Smart Version Control and Self-Update

One bootstrap entry point ([scripts/Apply-Efes.ps1](../../scripts/Apply-Efes.ps1), backed by [scripts/EfesUpdate.ps1](../../scripts/EfesUpdate.ps1)) handles fresh installs, dry-run/plan checks, safe incremental updates from EFES's canonical upstream (`https://github.com/Lnchol/efes.git`), legacy adoption, and transactional rollback without touching the host project's Git history or source code.

## Release metadata and installed manifest

- **Upstream release descriptor ([efes-release.json](../../efes-release.json), `schemaVersion: 1`):** Declares EFES's own `version`, canonical `repository`, `minHostManifestSchema` / `maxHostManifestSchema`, `breaking` flag, and channels (`stable` -> `vX.Y.Z` SemVer tags excluding prereleases; `main` -> `refs/heads/main`). Keeps EFES's version strictly separate from the host project's Git version.
- **Host installed manifest (`docs/efes/manifest.json`, `schemaVersion: 1`, Git-tracked):** Records `upstream` (`repository`, `channel`, `ref`, `version`, `commit`), `profile` (`projectIntent`, `founderEnabled`, `excludedComponents`), and `components` (per-component `ownership`, `version`, and `files` baseline hashes). Text hashes normalize CRLF to LF. Other payloads use exact SHA-256 hashes.
- **Legacy installs without a manifest:** Conservatively matches existing files against known stock hashes. Unrecognized files are classified `unknown` and preserved byte-for-byte without guessing ownership.

## Commands

These are installer and updater commands for a reviewed local checkout. The `v1.0.0` tag predates the Windows Codex one-paste workflow. For one-paste setup use the [approved-commit runbook](project-bootstrap.md). The approved path rejects floating `stable` and `main` channels.

```powershell
# Fresh install (local checkout, offline by default)
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Goal '<goal>' -ProjectIntent commercial_product

# Preview the legacy stable channel (no project writes)
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Channel stable -DryRun

# Check a reviewed tag and require the approved commit
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Ref '<reviewed-tag>' -ExpectedCommit '<approved-full-commit>' -Mode Check

# Exclude specific components persistently in docs/efes/manifest.json
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -ExcludeComponents 'skill:remotion-best-practices'
```

## 7-state component diff and 3-way policy

| State | Meaning | Action during `-Mode Apply` |
| --- | --- | --- |
| `missing` | Component not installed locally | Install automatically |
| `outdated` | `local == base` (or known legacy stock) and `base != upstream` | Update automatically with transactional backup |
| `current` | `local == upstream` | No-op (zero writes) |
| `locally_modified` | `local != base` and `base != upstream` | Pause & preserve byte-for-byte; report in `Conflicts` and `UpdatePlan` |
| `incompatible` | `schemaVersion` out of bounds or `breaking: true` without `-AllowBreaking` | Block update cleanly with zero writes |
| `obsolete` | Managed component in `base` manifest removed upstream | Pause; never auto-delete without explicit confirmation |
| `unknown` | Pre-existing file with no manifest entry and unrecognized hash | Preserve byte-for-byte |
| `excluded` | Listed in `profile.excludedComponents` | Skip cleanly on install and update |

The [Windows Codex bootstrap profile](project-bootstrap.md#profile-and-installed-wiring) also derives exclusions from its Graphify selection and Founder eligibility. Schema 1 keeps these in `profile.policyExcludedComponents` and preserves explicit exclusions in `profile.excludedComponents`. `PresentPaths` in the plan reports excluded files that remain on disk. Earlier managed hashes remain ownership baselines for those files. The updater preserves them and the v1 result reports affected paths for review.

## Approved pin and component evidence

Use the reviewed installer with an independently approved full Git commit SHA. A tag is useful for humans and must resolve to that exact commit. The installer records the canonical repository, ref, release version, and commit using the existing schema-1 fields. The release descriptor and installed manifest both keep schema 1.

```powershell
# Resolve a named release against the canonical repository.
& $reviewedInstaller -Path $project -Ref $reviewedTag -ExpectedCommit $reviewedCommit -Mode Check

# Resolve using only the reviewed checkout that contains the installer.
& $reviewedInstaller -Path $project -Ref $reviewedTag -ExpectedCommit $reviewedCommit -Offline -Mode Check
```

With `-ExpectedCommit` and no `-Ref`, the installer uses its local checkout and records the SHA as the ref. Both approved forms fetch the exact Git object into private temporary storage and extract the committed payload. They skip reusable extracted trees and validate the release descriptor against the canonical repository and any selected release tag. The local form restricts Git to file transport and disables lazy fetching. Pinned mode rejects floating channels, upstream overrides, and combined Graphify package installation. Existing setup and update commands still work and report `Source.Provenance = unverified` when no approved commit was supplied.

The caller approves the SHA and trusts the entry-point script, Git installation, and local execution environment. The pin verifies the payload against the approved Git object. Publisher approval remains with the caller. The [one-paste launcher](project-bootstrap.md) stages the installer from the verified Git object before invoking it.

For a compatible approved source, `UpdatePlan.ComponentIdentities` contains the on-disk evidence for included catalog entries. Each record has an `Id`, `Kind` (`sha256-files`), `Expected` and `Observed` path-to-hash maps, `Evidence` (`disk`), and `Status`. Compare the expected and observed maps for the active client's exact paths. The shared record covers both native layouts.

| Record | Meaning |
| --- | --- |
| `match` | All expected managed paths matched the pinned payload. |
| `mismatch` | At least one observed managed path had a different hash. |
| `missing_evidence` | No observed hash differed, and at least one expected path could not be verified. |
| No record | Source was unverified, the host schema was incompatible, or the component was excluded or outside the current catalog. |

The plan describes the files at the start of the command. After Apply, run the same pinned `-Mode Check` to verify the resulting files. The installed manifest is an ownership baseline. Codex discovery and invocation require their own evidence. Managed bundles lack a native version probe, so the plan uses their file digests. Native executables such as Graphify are outside the managed catalog and can supply their own runtime version when probed.

## Provenance, caching, and transactional rollback

- **Updater source resolution** lists upstream refs with `git ls-remote`, resolves the exact commit, and extracts the release metadata, templates, and skill payloads with `git archive`. Legacy channel and ref resolution can reuse extracted trees under `$env:TEMP/efes-upstream-cache/trees/<sha>/`. Approved resolution always extracts from Git into private temporary storage. The separate one-paste launcher verifies and stages its installer before calling the updater.
- **Transactional safety:** Setup prevents overlapping runs for the same project path in the current OS session. On the first file change, Apply creates `.efes-update-<guid>/journal.json`. It saves original bytes and atomically records the files and missing parent directories before each batch. A write or validation failure triggers rollback. The next Apply recovers an interrupted run before planning. Recovery removes recorded directories once they are empty and preserves pre-existing directories and directories containing user files. Older journals still recover their recorded files.
- **Read-only modes:** Check and Plan leave project files untouched. An in-progress journal blocks both modes until Apply recovers it. A damaged journal or blocked recovery preserves the recovery files and reports the affected path. Resolving an upstream release may populate the temporary download cache.
- **Publication:** Applying Efes does not commit or push either repository. Stable releases use published `vX.Y.Z` tags.
