# Building and releasing PSImmich

For new Immich versions, follow the [repeatable API upgrade workflow](.github/skills/upgrade-immich/SKILL.md). Keep release-specific gaps and validation evidence in an assessment; [4.0.0](api/UPGRADE-4.0.0.md) is a completed implementation example. The earlier [3.4.0](api/UPGRADE-3.4.0.md) assessment is provisional.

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

### Efficient validation loop

1. Make one coherent source/test/help batch, then run its combined cmdlet tags.
   Check that tests were actually selected. `Test` already rebuilds; a separate
   `Build` first is unnecessary unless investigating the build itself.
2. Resolve contract-review findings before the final full run. Use `./build.ps1`
   once for final build + unit/QA + infrastructure validation, rather than
   consecutively running each full suite and then repeating them through Verify.
   If executable changes follow, rerun affected tests and refresh final evidence.
3. During upgrades, plan safe live fixtures early and request approval for an
   early risk-based smoke selection when useful. Before declaring integration
   complete, obtain approval for the full integration command and record all
   skips. A selected run or passing mocks cannot stand in for the full suite.
4. Run all builds and live suites sequentially: builds share `output/`, and live
   runs share server state. Preserve needed reports in private session storage
   before the next build overwrites `output/testResults/PSImmich.Tests.xml`.
5. On failure, inspect existing NUnit setup errors and group test failures by
   root message before rerunning. One failed fixture can fan out into many
   failures. Keep credentials and raw live reports out of commits/artifacts.

Prefer the existing build entry point over custom source-concatenation test
harnesses. Documentation-only changes need no build unless documentation checks
exist. Exact command, source commit/worktree state, selected/passed/failed/skipped
counts, server version and cleanup outcome belong in the upgrade assessment,
not as permanent test-count claims in these build instructions.

Live mutation fixtures must be disposable before execution. Use
[New-TestDisposableAsset.ps1](tests/Integration/Support/New-TestDisposableAsset.ps1) for uniquely owned assets;
use run-owned accounts for profile and preference changes. Cleanup must report
failures, not silently leave state behind. Pre-existing fixtures are read-only
unless a shared-setting exception is explicitly approved and exactly restored.

### Command shortcuts

From the repository root in PowerShell, choose the row matching the current
question; this is a reference, not a sequence to run in full.

| Purpose | Working command | Notes |
| --- | --- | --- |
| Focused public regression | `.\build.ps1 -Task Test -TestSuite Module -Tag 'Get-IMAsset','Set-IMAsset'` | Combines selectors, rebuilds and skips coverage. Check selected counts. |
| Build-only diagnosis | `.\build.ps1 -Task Build` | Useful for build failures, not an extra prerequisite for every test run. |
| Build/release automation regression | `.\build.ps1 -Task Test -TestSuite Infrastructure` | Choose for infrastructure changes; final Verify already includes it. |
| Final local verification | `.\build.ps1` | Build + unit/QA + infrastructure with coverage; excludes live tests. |
| Full authorized live verification | `.\build.ps1 -Task Test -TestSuite Integration` | Approval, target-version check, sequential execution and disposable cleanup required. |
| Inspect prior failures without rerunning | `Select-Xml -LiteralPath .\output\testResults\PSImmich.Tests.xml -XPath "//test-case[@result='Failure' or @result='Failed']"` | Inspect setup errors too; keep raw diagnostics private. This report is overwritten by later tests. |
| Parse PowerShell without executing it | `[System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$ParseErrors)` | Set `$ParseErrors = $null` first and inspect it afterwards. Parsing is not a substitute for tests. |
| Check commit scope | `git --no-pager diff --cached --stat` and `git diff --cached --check` | Verify new files with `git ls-files -- <path>`; Windows path casing can hide an unstaged file. |

If a command outlives the tool's initial wait, keep its execution ID and collect
completion output instead of starting another copy. Use the existing pinned
build dependencies; resolve an actual missing-dependency failure rather than
preemptively installing a second toolchain.

For code navigation, structured API inventories and generation/coverage
commands, see the [upgrade tool playbook](.github/skills/upgrade-immich/SKILL.md#tool-playbook-shortcuts-not-restrictions).
When an invocation or workaround proves useful, update its existing entry with
the conditions and evidence. Keep one-off environment diagnostics in the
assessment rather than turning this table into a transcript or tool policy.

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

Derive the release baseline from current tracked metadata and published tags,
not a historical instruction or source-manifest template. When an intentional
version differs from the calculated Conventional Commit increment, review
Release Please's `Release-As: <version>` footer on the relevant releasable commit
with the maintainer; never copy a previous upgrade's override blindly. Verify
the proposed version and notes in the beta release PR before merging.

Treat workstation-specific load failures as diagnostics, not permanent expected
failures. Record the exact shell/platform and cause in the current assessment;
verify the current result instead of inheriting stale QA-failure counts.

Pipeline kit: hanpq/PSLogs@ca723099f0daee74603a2168df589e95f07bed34
