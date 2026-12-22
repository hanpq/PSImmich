# Building and releasing PSImmich

For new Immich versions, follow the [repeatable API upgrade workflow](.github/skills/upgrade-immich/SKILL.md). Keep release-specific gaps and validation evidence in an assessment, starting with [3.4.0](api/UPGRADE-3.4.0.md).

## Develop and verify

From the repository root, run the full build and test suite:

```powershell
./build.ps1
```

The default `Verify` task builds the module from `source/` and runs unit, QA and build infrastructure tests. Live integration tests are a separate suite and require an Immich instance. To run one task:

```powershell
./build.ps1 -Task Build
./build.ps1 -Task Test
./build.ps1 -Task Package
```

Import the generated module from `output/PSImmich/<version>/` to try it locally. Make changes in `source/`, not generated output under `output/`.

Local tests run unit, QA and infrastructure suites by default. Use `-Task Test -TestSuite Module` for unit/QA tests or `-Task Test -TestSuite Infrastructure` for build/release tests. For a subset of module tests, add `-Tag`, for example `-Task Test -TestSuite Module -Tag 'Get-IMStack','New-IMStack'`; each unit Describe is tagged with `Unit` and its cmdlet name. Tag-filtered runs skip coverage. Run `-Task Test -TestSuite Integration` against a live Immich instance after setting `PSIMMICHURI`, `PSIMMICHAPIKEY`, `PSIMMICHUSER` and `PSIMMICHPASSWORD`. CI runs module tests with coverage across all supported platforms and infrastructure tests once on Linux PowerShell 7; it does not run live integration tests. Release publishing runs the module suite.

### Efficient upgrade validation

Use focused, combined tags while implementing, then one final `.\build.ps1`;
that final command already rebuilds and runs all local suites. Separate Build,
Module and Infrastructure runs before it usually repeat the same work.
Run build commands sequentially because they share the output directory.

Useful shortcuts, rather than a tool allow/deny list:

- Generate from the explicitly verified target with
  `.\tools\New-ImmichApiLayer.ps1 -SpecPath .\api\api.<version>.json`; use the
  same command with `-Check` to confirm reproducibility without rewriting.
- Run `.\tools\Get-ImmichApiCoverage.ps1 -SpecPath .\api\api.<version>.json`
  for reference coverage, not contract parity. A full recursive parsed-spec
  comparison can resolve false positives such as identical nullable union
  types reported as modified by the older spec comparison tool.
- Save lengthy output to a private scratch log and read its summary or the
  specific failed test, rather than repeating the command. Do not publish raw
  live logs or NUnit XML; they can contain credentials.
- Carry forward a prior upgrade's concrete reviews when both the complete
  contract and reviewed code are proven unchanged. Still review behavior
  changes and run final local and authorized live validation for the new target.

When a relevant mistake is understood, record the verified cause, correction
and prevention in the target assessment immediately. Update the workflow at
the point of use when the lesson is reusable; replace stale instructions.

### Manual live integration gate

Before publishing a beta, run **Actions > Immich integration > Run workflow**
on trusted `main` after merging the candidate code. The workflow requires the
four `PSIMMICH*` repository secrets above and runs the full integration suite
against the dedicated demo server. Its summary records the checked-out commit,
server version, outcome, and skipped tests. The attached JSON artifact contains
only the commit, server version, outcome, and numeric test counts. Raw NUnit
reports are not uploaded: assertion failures can contain credentials, including
XML-escaped values that GitHub log masking does not protect in artifacts.
Confirm the commit is the candidate to be released, the server
version is appropriate, the suite passed, and skips are understood. For stable
promotion, the beta run may be reused only if the application code is
unchanged; otherwise run it again.

This is a maintainer-controlled process gate, not an automatic publishing
check: release workflows do not enforce it. GitHub runs in this repository
share the `immich-demo-integration` concurrency group; an active run is not
cancelled by a new dispatch, and up to 100 pending runs queue. Do not manually
cancel a running suite while it is changing state. The group cannot serialize
local tests or runs in other repositories: coordinate those separately and
never run them concurrently against the same server. Do not run untrusted
branches with the demo credentials. Manual workflow availability requires the
workflow file to be present on the default branch.
If branch protection requires the old `Immich integration` CI check, update
that rule when adopting the manual workflow; otherwise pull requests may wait
for a check that automatic CI no longer produces.

Coverage instruments the built module that the tests execute, then uses ModuleBuilder's source mappings to report the original `source/public` and `source/private` files in `output/testResults/JaCoCo_coverage.xml`. The module test run fails if coverage is below the configured target (currently 1%).

The QA suite in `tests/QA/module.tests.ps1` reports each file-quality check separately. It discovers source files and reads unit-test files once per run, and parses each function file once in its context's `BeforeAll`. Keep these shared inputs read-only so individual checks remain independent.

Stable-promotion tests mock Git and the GitHub API. They use temporary release-metadata files without initializing repositories or creating commits and tags; these are unit tests, not Git integration tests.

### VS Code shortcuts

- **Ctrl+Shift+B** runs `Verify` (build and tests). **Tasks: Run Task** also offers `build`, `test`, and `package`; `test` rebuilds first.
- Select **PowerShell Debug Module (build first)** and press **F5**. It builds, then runs [ModuleDebug.ps1](ModuleDebug.ps1) in a temporary PowerShell console, avoiding stale module state. Keep manual end-user scenarios and breakpoints in that script.
- To step into module functions, set breakpoints in the generated `output/PSImmich/<version>/PSImmich.psm1` after building. Rebuilds replace this file; edit only `source/`.

Tasks require PowerShell 7 (`pwsh` on PATH). Debugging requires the VS Code PowerShell extension and uses its selected PowerShell session.

## Submit a change

1. Make and test your change on a branch, never directly on `main`. For an Immich upgrade, use a dedicated branch such as `upgrade/immich-3.4.0` and commit each coherent feature/change batch with its related tests and help.
2. Open a pull request against `main`. CI runs for pull requests and pushes to `main`. Pushes that only change release metadata (`.release-please-manifest.json`, `version.txt`, `CHANGELOG.md`), such as merged release PRs, skip CI on `main` because the PR and the release workflow already test them.
3. Use a Conventional Commit title for changes that should trigger a release. `feat:` requests a minor release; `fix:` and `perf:` request a patch; `!` or a `BREAKING CHANGE:` footer requests a major release. `docs:`, `test:`, and `chore:` do not trigger releases.
4. For a single-change PR, squash-merge using the Conventional Commit PR title. For a multi-batch Immich upgrade, preserve the individual Conventional Commits, preferably with a merge commit, so Release Please can summarize each feature/fix. Squashing the entire upgrade into one commit loses the individual batch subjects; if squash is required, agree an alternative such as separate PRs per batch. This guidance is for development PRs; stable-promotion release PRs have their own merge restrictions below.

For Immich upgrades, the maintainer manually creates the development PR, verifies and merges it, then initiates release preparation only after confirming everything is OK. The assistant implements and validates batches on the upgrade branch and provides a commit/test handoff; it does not open or merge PRs, prepare releases or publish. Pushes require a request. Release Please generates the changelog from releasable commits during release preparation; do not manually duplicate those entries during upgrade development.

## Release channel cheat sheet

| How it starts | Channel | What happens |
| --- | --- | --- |
| Ordinary PR or push to `main` | None | CI only; no release preparation or PR refresh. |
| **Actions → Prepare release → Run workflow → `beta`** (from `main`) | Beta | Opens or explicitly refreshes the beta release PR when conventional commits warrant one; never creates a tag or release. |
| **Actions → Prepare release → Run workflow → `stable`** (from `main`) | Stable promotion | Opens a stable promotion PR for the latest published beta, including with zero new commits. |
| Merge the release PR | Its recorded channel | Finalizes the tag/GitHub release only; never prepares another PR. |

Review the release PR version and notes, wait for CI, and merge it to publish. The release PR remains the gate for both channels. A stable promotion requires the latest beta to be published and `main` to have no commits after that beta; merge any pending beta release first. It creates a metadata-only release PR, so no config toggle or dummy fix commit is needed. Stable notes roll up beta entries since the previous stable release; beta entries remain in the changelog. Missing or unrecognized release boundaries fail the workflow instead of silently omitting notes.

Keep `main` at that beta until the stable promotion merges, using squash or a merge commit (not rebase). Finalization rechecks the merge's first parent against the published beta tag; intervening changes fail closed instead of silently releasing untested changes as stable.

An open stable promotion blocks manual beta preparation. Re-running stable preparation leaves an existing promotion unchanged; close it to start over. Ordinary pushes never rewrite release PRs.

Merged-PR finalization requires the same-repository release branch, pending label, generated bot metadata, and the author matching the dedicated `RELEASE_PLEASE_TOKEN` owner's login (a user/PAT token). Only the three release metadata files may change. The title, body, immutable head/merge manifests and `stable-promotion` label must agree before selecting the checked-in channel configuration. Do not edit channel labels or release metadata by hand. Finalization checks out trusted `main`, never the PR head, and refuses other merged pending releases rather than publishing them in the wrong channel. Resolve stale pending labels before retrying a failed finalization.

`RELEASE_PLEASE_TOKEN` needs repository contents, issues and pull-request write access. It creates release PRs and releases so their events can trigger CI and publishing (unlike the default Actions token). The workflow has no default token permissions; its gated jobs grant the Actions token only contents-read access for checkout.

The release workflow checks that the immutable tag, tracked version, GitHub prerelease flag, and built module manifest agree before publishing.

The release workflow builds and tests the tag, attaches a ZIP to the GitHub release, and publishes the module to the PowerShell Gallery. Do not edit `.release-please-manifest.json` or toggle release configuration during routine development.

Prereleases use padded labels such as `beta001`. Users must opt in when installing, for example:

```powershell
Install-Module PSImmich -AllowPrerelease
```

## Update build dependencies

1. Change the intended module version in [RequiredModules.psd1](RequiredModules.psd1).
2. Restore the pinned dependencies and verify the build:

```powershell
./build.ps1 -Task InstallDependencies
./build.ps1
```

The build uses these pinned dependencies from `output/RequiredModules`; you do not need to install them separately.

## Pipeline customizations

- `source/format/` is copied into the built module alongside `en-US` and `include`; the generic kit build script and its build test have been extended to preserve the existing formatting assets.
- Live integration tests use a dedicated `Integration` suite and a manually dispatched workflow with Immich credentials. Default local verification and automatic CI exclude the live suite.
- The legacy README test-count badge and its update task were removed. The module is published to the PowerShell Gallery and optionally ProGet, with Linux, macOS, Windows PowerShell 7 and Windows PowerShell 5.1 CI targets.

Read the current release metadata instead of assuming a historical baseline.
If an agreed target differs from the normal Conventional Commit increment,
put a `Release-As: <target-version>` footer on the real releasable `feat:`,
`fix:` or `perf:` commit. For example, a small upstream patch can add a feature
without requiring a module minor-version increase. Do not add a dummy feature
or hand-edit metadata; verify the generated beta PR version and notes.

Keep current platform-specific blockers and failure counts in the target
assessment with exact commands and causes, rather than carrying historical
workstation failures forward as the expected build result.

Pipeline kit: hanpq/PSLogs@ca723099f0daee74603a2168df589e95f07bed34
