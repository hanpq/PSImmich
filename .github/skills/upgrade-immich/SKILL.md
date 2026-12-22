---
name: upgrade-immich
description: "Use when upgrading PSImmich to a new Immich release, assessing API feature parity, comparing OpenAPI versions, or updating cmdlets for changed endpoints and DTOs."
---

# Upgrade PSImmich for an Immich release

This is the repeatable upgrade instruction document for contributors and AI
assistants. Read [Copilot instructions](../../copilot-instructions.md) and
[BUILDING.md](../../../BUILDING.md) first. Invoke this workflow with
`/upgrade-immich`, specifying the target Immich version and whether to assess or
implement. If unspecified, clarify scope before making API or release changes.

Use the [4.0.0 assessment](../../../api/UPGRADE-4.0.0.md) as the completed
implementation/evidence example, not as the next release's baseline or fixed
endpoint counts. The earlier [3.4.0 assessment](../../../api/UPGRADE-3.4.0.md)
is provisional: its spec describes `3.4.0-rc.2`, not final `3.4.0`.

## Operating model: find risk early, close each batch once

The 4.0.0 upgrade spent avoidable time on late contract discoveries, repeated
full verification, unsafe integration fixtures and retrospective test staging.
Use these checkpoints instead of repeatedly restarting discovery:

| Checkpoint | Exit evidence |
| --- | --- |
| Inputs and scope | Verified immutable spec, baseline, complete initial inventory; collect compatibility, exclusion and public-UX decisions together. |
| Foundation and live readiness | Generator/transport edge cases tested before broad regeneration; audit changed live scenarios and their shared setup dependencies before implementation ends. |
| Vertical batches | Target contract, public mapping, unit/integration expectations, help, focused test result, ledger update and coherent commit together. |
| Closure | No unreviewed eligible rows; one final full local run, generator/coverage reconciliation, and an authorized full integration run or explicit live blocker. |

- Keep one authoritative operation ledger and schema inventory, updating them
  after each batch. Do not regenerate initial statuses over reviewed rows or
  reconstruct all evidence from conversation history at the end.
- Review by dependency and risk, not merely by endpoint order: generator/DTO
  changes first, then affected callers and shared setup helpers, then feature
  additions. A request used by many test setups deserves an early smoke check.
- Ask for live-test readiness and intended scope early; obtain approval for
  each actual run when ready. A small authorized read-only smoke selection can
  expose authorization, cursor, upload/read shape and shared-fixture problems
  before a long mocked implementation pass. It never replaces full integration.
- Do the final contract review before the final full verification, not after
  announcing completion. Newly discovered changes invalidate affected evidence,
  not every unrelated review or prior batch.
- Default to direct work. Delegate only substantial independent scopes with
  explicit file ownership and a stop condition. One coordinator owns shared
  test files, ledgers, build invocations and commits; agents return operation IDs,
  exact test names, changes and blockers without running competing builds.
- Prefer a focused domain test file for a new feature batch over concurrent
  edits to `Public.Tests.ps1`. Commit a tested batch before mixing the next
  batch into the same file; do not depend on custom partial-staging scripts.

For generator/DTO changes, start with small regression cases for the new
schema constructs before regenerating all files: required versus optional
scalars; omitted versus null versus false/zero/date; nullable references and
array elements; numeric bounds without `int64`; and empty/binary bodies.
Generated route tests validate transport plumbing, not public parameter binding
or server behavior. Keep the public tests on the real parameter converter when
checking nulls, nested objects and selection flags.

### Reuse evidence without skipping the audit

Every eligible operation still needs a disposition, but it does not need a new
implementation or a fresh exhaustive manual trace on every upgrade. Use the
previous completed ledger to identify callers and tests, then compare canonical
transitive contracts, including inherited parameters, security, DTO references
and constraints. Compare source and tests since that assessment too.

Unchanged contract, unchanged caller/tests, concrete prior review evidence and
no applicable release-note behavior change permit a documented carry-forward
review. Record the prior assessment and current passing test evidence. Missing
evidence, source changes, shared transport/DTO effects, or behavior-only changes
require fresh review of the affected mapping. Do not carry forward `verified`
from a static `Tested` reference count or an identical route alone.

Treat reusable automation gaps as a separate backlog: canonical transitive
spec comparison, operation-to-caller/test mapping and preservation of reviewed
ledger rows are useful future tooling, not features of today's comparison tool.
Use existing tools and bounded session scripts for the current upgrade; do not
silently turn the upgrade into a new tooling framework.

### Tool playbook: shortcuts, not restrictions

These are approaches that worked during 4.0.0. Choose by the question being
answered and recheck assumptions when the repository/tool behavior changes.
Build selectors and report locations are summarized in
[BUILDING.md](../../../BUILDING.md#command-shortcuts).

| Question/action | Useful tool or command | Reuse/limitation |
| --- | --- | --- |
| Find a caller or symbol | Code intelligence when available; otherwise glob for the domain, then `rg` scoped to its files | Search to locate, then read the relevant range once. Avoid repeated whole-repository searches for a known file. |
| Read independent contracts/tests | Parallel bounded file/range reads | Sequence reads only when one result determines the next. Do not automatically reread files just edited. |
| Compare structured inventories | PowerShell `ConvertFrom-Json`, `Import-Csv`, `Group-Object` and keyed operation lookups | Parse once per analysis; retain the result/ledger instead of repeatedly dumping a large spec. Preserve reviewed statuses. |
| Compare upstream specs | `Compare-OpenApiSpecs.ps1` plus transitive/schema review | Its Markdown output, limited comparison and exclusion-aware console differ; see section 3. It is not a full contract diff. |
| Change and verify generated API files | `New-ImmichApiLayer.ps1 -SpecPath <target>` then the same command with `-Check` | Test generator regressions first; change the generator, not emitted files. Recheck after generator/spec/generated-source changes, not every unrelated doc edit. |
| Measure route reachability | `Get-ImmichApiCoverage.ps1 -SpecPath <target> -OutputPath <report.csv>` | Run after caller/test/exclusion changes and at closure; static `Tested` is not behavior verification. |
| Validate a batch | Existing `build.ps1` with combined cmdlet tags | Rebuilds the actual module. Ad hoc concatenated-source harnesses added maintenance and differed from the supported build. |
| Diagnose a failed run | Preserve the existing NUnit report; inspect setup failures and group root messages | Reuse this evidence before another run overwrites it. Sanitize summaries; raw live messages may contain secrets. |
| Stage a coherent commit | `git --no-pager diff --stat`, `git diff --cached --check`, `git diff --cached --stat`, `git ls-files -- <new-path>` | For mixed test changes, preserve complete contexts and parse the staged snapshot with the PowerShell AST. Filtered zero-context patches misplaced tests during 4.0.0. |
| Wait for long commands or delegated work | Keep the returned execution/agent ID and retrieve its result on completion | Do independent work while it runs; do not launch the same command again or rediscover a known agent just to check status. Shared-output builds still run sequentially. |

Before repeating a search, read, generation or test command, identify what
changed or what specific question the earlier result could not answer. Reuse
file locations, reviewed mappings and passing evidence while their inputs remain
valid. After context loss, resume from the assessment/ledger or a bounded session
note instead of redoing discovery. Record only actionable shortcuts: purpose,
working invocation, important conditions and the less effective alternative.

## 1. Record the upgrade inputs

Work from the repository root in PowerShell. Preserve existing worktree edits.
Before changing upgrade files, verify the current branch with
`git branch --show-current`. Develop each new Immich version on a dedicated
branch such as `upgrade/immich-3.4.0`, never directly on `main`. Create the
branch from the agreed baseline before the first edit (`git switch -c
upgrade/immich-3.4.0`), or continue the existing branch for that upgrade.
Do not reset, discard, or commit unrelated work to move onto the branch.
If the baseline or existing branch ownership is unclear, ask before proceeding.

The maintainer will manually create the upgrade PR, verify it, merge it, and
subsequently initiate the release when satisfied. The assistant's responsibility
is implementation, validation, coherent batch commits and a review handoff;
do not open a PR, merge, tag, prepare or publish a release as part of an upgrade.
Push the branch only when requested.

Record the following in a version-specific assessment under `api/`:

| Input | Required evidence |
| --- | --- |
| Baseline | Last supported Immich spec, tracked module version, Git commit |
| Branch | Dedicated upgrade branch and its agreed baseline commit |
| Target | Immich release/tag, release notes URL, embedded `info.version` |
| Spec provenance | Upstream commit, download URL, local SHA256 |
| Scope | Assessment only or implementation; endpoint exclusions and rationale |
| Compatibility | Target-only or supported older servers; intended breaking changes |
| Validation | Exact commands, results, skipped checks and blockers |

Do not assume the newest local spec is the supported baseline. Check
[release metadata](../../../.release-please-manifest.json),
[version.txt](../../../version.txt), the
[source manifest](../../../source/PSImmich.psd1), README compatibility claims,
and previous assessments. The release version and supported API version are
related but are not interchangeable: module patch releases can advance
independently.

## 2. Verify and acquire the authoritative target

1. Verify that the requested release exists in
   [Immich releases](https://github.com/immich-app/immich/releases).
2. Resolve its tag to an immutable commit. Obtain
   `open-api/immich-openapi-specs.json` from that commit, not `main` or a moving
   documentation page. Confirm the path at the tag if upstream reorganizes it.
3. Download to a temporary location first. Parse JSON and verify `info.version`.
   A filename such as `api.3.4.0.json` is not evidence of a final release.
4. Compare any existing candidate with upstream. Byte hashes can differ because
   of formatting; compare parsed objects recursively, with unordered object keys
   and ordered arrays, before deciding there is a contract difference.
5. Preserve historical specs. Add the verified target as `api\api.<version>.json`
   and record its provenance in the assessment.

Example, after obtaining a real immutable `$UpstreamCommit` and choosing
`$DownloadedSpec` as a scratch filename. Also set `$ComparisonReport` to a
scratch Markdown filename before running the comparison in the next section:

```powershell
$TargetVersion = '3.4.0'
$BaselineVersion = '2.3.1'
$OldSpec = ".\api\api.$BaselineVersion.json"
$NewSpec = ".\api\api.$TargetVersion.json"
$SpecUrl = "https://raw.githubusercontent.com/immich-app/immich/$UpstreamCommit/open-api/immich-openapi-specs.json"
# Download to a deliberately chosen scratch path, not over an existing spec.
Invoke-WebRequest -Uri $SpecUrl -OutFile $DownloadedSpec
$DownloadedVersion = (Get-Content -LiteralPath $DownloadedSpec -Raw |
    ConvertFrom-Json).info.version
if ($DownloadedVersion -cne $TargetVersion) {
    throw "Requested $TargetVersion but downloaded $DownloadedVersion."
}
Get-FileHash -LiteralPath $DownloadedSpec -Algorithm SHA256
```

If a final tag/spec is unavailable, explicitly mark the assessment provisional.
Do not relabel an RC, bump release metadata, or claim final-version parity.

## 3. Inventory changes using the existing tools

Read the tools before relying on their output; their limitations may change.
Use explicitly selected old/new specs:

```powershell
.\api\Compare-OpenApiSpecs.ps1 `
    -OldSpecPath $OldSpec -NewSpecPath $NewSpec `
    -ExclusionsPath .\api\exclusions.json -OutputPath $ComparisonReport
```

Choose `$ComparisonReport` in a scratch directory with a `.md` extension.
Capture console output separately. In the current implementation:

- File output is Markdown, not JSON. It ignores exclusions and reports raw
  removals separately from deprecation changes.
- Console output applies exclusions and classifies newly deprecated operations
  as removals. Its counts therefore differ from the file.
- `-IncludeSchemas` is accepted but unused; it does **not** compare DTO schemas.
- Parameter comparison is limited to names, required flags, direct types and
  descriptions. It does not establish request/response contract parity.

Independently enumerate all eight OpenAPI HTTP methods under `paths`: `get`,
`put`, `post`, `delete`, `options`, `head`, `patch` and `trace`. Do not assume
the generator or coverage tool includes uncommon methods such as `OPTIONS`.
Use `METHOD /path` as the endpoint key; do not count path-item metadata as operations. Record raw
added, physically removed, common, and deprecated operations separately.
An endpoint can be deprecated yet still present and usable.

The spec comparison above is the **required backlog**, not optional noise.
Every operation it reports as removed, deprecated, or added must end in one of:
an implemented and tested batch, an explicit exclusion with a reason approved by
the maintainer, or a `blocked` row with an owner. Do not start implementation
until every entry has a ledger row (section 4). The comparison is a starting
point, not proof: it does not compare DTO schemas, so also perform the
transitive contract/schema review in section 4.

Route coverage, from the generated internal layer (`source/private/api`, one
function per operation). It is a static reference check, not a parameter check:

```powershell
.\tools\Get-ImmichApiCoverage.ps1 -OutputPath .\output\api-coverage.csv
```

Each non-excluded operation is `Tested` (its `Invoke-ImmichApi*` function is
referenced from module source and a non-generated unit test), `Reachable`
(referenced from module source) or `Unreachable`. Generated route tests are not
evidence of a public caller. Direct transport calls, such as multipart uploads,
can still produce false `Unreachable` results and need separate inspection.
Exclusions come from `api/exclusions.json` by method and path.
Use `-Strict` to fail when an operation is unreachable. Report the wired
percentage over non-excluded operations; do not treat it as contract parity.

No automated tool checks `[ApiParameter]` mappings against the target spec.
Review each affected mapping by hand against the target operation's parameters
and DTO schema, and record the result in the ledger (section 4).

## 4. Build the actionable parity ledger

**Gate:** do not begin implementation until every target operation has a row
with one status, and every removed, deprecated, or added operation from the spec
comparison is covered by a row. The coverage and comparison counts must reconcile to
the spec's total operation count; record the reconciliation in the assessment.
Record the scope as full parity with the target unless the maintainer narrows it.

For **every target operation**, assign one status:
`verified`, `needs-change`, `missing`, `excluded`, or `blocked`.
Track removed baseline operations separately. A useful row is:

| Method/path + operationId | Cmdlet/parameter set | Contract delta | Action | Unit/live evidence | Status |
| --- | --- | --- | --- | --- | --- |
| Exact endpoint identity | Existing or proposed surface | Query/body/response/auth differences | Implement, migrate, retain, exclude | Test names and results | One explicit status |

Use operation IDs and release notes to recognize relocated/replaced endpoints,
but verify their DTOs instead of assuming a path rename is sufficient.

**Deprecated routes: find the replacement first.** Immich usually replaces a
deprecated route rather than deleting its functionality. For each deprecated
operation still used by source, determine its replacement before deciding
anything:

1. Compare request body property names and response DTOs against non-deprecated
   operations in the same spec (for example, `PUT /system-config` and
   `PUT /admin/config` share the same 22 properties).
2. Check sibling methods on the same path and new paths in the same domain
   (`/queues` for `/jobs`, `/public/config` and `/config` for `/server/config`).
3. Read the replacement's schema and confirm which fields moved, were split
   across DTOs, or were dropped. Record the mapping as old operation → new
   operation, with the field-level delta.
4. If a replacement exists, implement it and migrate the cmdlet, keeping the
   public UX where possible; document any user-visible change.
5. If no replacement exists, **keep the route and its cmdlets**. Deprecation
   alone is never a reason to remove functionality: the Immich app itself may
   still depend on a deprecated route. Record the reason in the assessment and
   revisit when the spec adds a replacement or removes the route.
6. Removal is allowed only when the route is physically absent from the target
   spec. Then remove the functionality, or ask the maintainer if no equivalent
   exists, and record the user impact.

Descriptions in the spec rarely name the replacement; do not rely on them.
Track removed baseline operations separately from the target ledger.

Audit [exclusions.json](../../../api/exclusions.json) against the target.
Count only exact method/path exclusions still present. An exclusion means a
deliberate scope decision, not implemented functionality. Review browser
authentication, streaming, sync, and internal endpoints with the user rather
than excluding them just to improve a badge. If another cmdlet provides the
feature, name it and test equivalent behavior; document that direct endpoint
coverage is still excluded. Report both full-API and agreed-scope gaps.

For every changed **and unchanged** endpoint used by the module:

Apply the carry-forward criteria above to unchanged endpoints; concentrate
fresh field-level review on changed contracts, changed callers and shared
dependencies. Record evidence for unchanged rows rather than reopening them
in multiple review passes.

1. Compare path/query parameters, inherited parameters, request bodies,
   response status codes/content types, security requirements and permissions.
2. Resolve `$ref` transitively, including nested objects, arrays, `allOf`,
   `oneOf` and `anyOf`. Compare added/removed schemas and properties, `required`,
   enums, formats, bounds, defaults, nullability and read/write-only rules.
   Check the OpenAPI dialect too: 3.1 represents nullable types with unions
   rather than 3.0's `nullable`. Verify nullable numeric/date values preserve
   null instead of becoming zero or a sentinel date, and choose numeric types
   that represent the schema's bounds even when `format: int64` is absent.
   Optional response scalars also need an absent-value representation even
   when the wire schema forbids explicit null. Test omitted properties as well
   as explicit false/zero/dates; do not make array elements nullable merely
   because the array property is optional.
3. Map changes to `[ApiParameter]` attributes, `ValidateSet`/validation,
   parameter sets, paging, body construction, upload/download handling,
   returned types, format views and comment-based help.
   Test request omission versus explicit null/false/zero through the real
   parameter converter: `[string]`/numeric binding can erase null before the
   request is built. Check fractional values just outside coordinate bounds,
   invariant date-only formatting, complete pagination and WhatIf suppression.
   Use floating-point validation bounds for floating-point coordinates.
4. Check release notes for behavior not represented by OpenAPI.
   Authorization can also depend on filter values: negative visibility
   predicates may include locked assets and require vault elevation even with
   a valid API key. Verify ordinary library searches without elevated access;
   endpoint security metadata and mocked requests do not establish this.
5. Inventory all source REST calls too, so physically removed endpoints are
   caught even when the coverage tool reports no work for them.

Report verified coverage as `verified / eligible target operations`.
Report excluded, deprecated, missing, blocked and unverified counts separately.
Never treat the wired percentage as a parity gate: it measures reachability,
not request/response behavior.

## 5. Implement in bounded, testable batches

Assessment-only requests stop after the ledger and ordered backlog.
For implementation, start only after the section 4 gate is met, then prioritize:

1. Existing cmdlets broken by removals or contract changes.
2. Migration away from deprecated routes to their verified replacements while
   preserving intended UX.
3. Missing read operations, then create/update/delete and asset workflows.
4. Cross-cutting schema, permissions, authentication, pagination and binary
   transport work.

Working a priority tier does not end the upgrade. Advance to the next tier
until every backlog row is resolved as section 6a requires.

Split these priorities into coherent feature/change batches, not one large
upgrade commit or a commit per file. For each batch:

1. Define its user-visible outcome and affected endpoint/DTO ledger rows.
2. Implement the complete change with its directly related tests and help.
3. Run relevant tests and inspect the diff. Do not commit a batch as complete
   while its tests fail; record unrelated baseline failures explicitly.
4. Stage only that batch's files/hunks and create a meaningful Conventional
   Commit on the upgrade branch before starting the next batch.
   On Windows, verify new files with `git ls-files`; case-insensitive directory
   lookup can hide a Git pathspec casing mismatch and leave a new cmdlet
   untracked. Use the repository's tracked directory capitalization.
   When splitting changes in `Public.Tests.ps1`, preserve complete Describe
   contexts and their BeforeAll setup. Parse the staged snapshot, not only the
   working copy; filtered zero-context patches can misplace insertions.
5. Record the commit, exact validation results and remaining work in the
   assessment/handoff.

Commit messages are release inputs: describe the feature or fix, not the batch
number or API version alone. Examples:

```text
feat(api-key): add API key rotation
fix(person): migrate person merging to the bulk endpoint
feat(asset): add asset edit lifecycle commands
```

Use `!` and a `BREAKING CHANGE:` footer for actual breaking changes; keep
documentation-only or test-only work under the corresponding types. Preserve
required commit trailers. An assessment-only request does not authorize
implementation commits.

Release Please generates changelog entries from releasable commits that reach
`main`. Preserve these batch commits when merging the upgrade PR. Prefer a
merge commit for a multi-batch upgrade; squash-merging the entire branch into
one title loses the individual feature/fix subjects. If squash is required,
agree a commit-preserving approach (for example separate PRs per batch) with
the maintainer rather than assuming the branch history will be summarized.

Use [source/public](../../../source/public) domain folders. Reuse
`InvokeImmichRestMethod`, `ConvertTo-ApiParameters`, session handling and
`[ApiParameter('apiName')]` conventions. Combine related routes with natural
PowerShell parameter sets rather than generating one cmdlet per endpoint.
Preserve explicit and default sessions, pipeline binding and return shapes.
Surface errors through repository-standard handling; do not silently drop new
fields or return success-shaped fallbacks.

Migration decisions must specify old-to-new endpoint/DTO mappings and any
breaking user impact. Do not remove a cmdlet merely because its route is
deprecated. Move to a replacement only when one is clearly the successor;
keep deprecated routes that have no replacement; remove functionality only
when its route is physically absent from the target spec. If older-server support is required, use verified
version/capability handling and test both branches; do not guess fallback behavior.

Add `ShouldProcess` to destructive operations. Obtain approval for live
database restore/delete, maintenance changes, account changes and similar
high-impact tests. Use disposable test resources; never mutate unrelated data.

## 6. Verify each batch and then the complete upgrade

Follow [BUILDING.md](../../../BUILDING.md), not obsolete Sampler commands:

```powershell
# Choose the smallest applicable command; this is not a mandatory sequence.
.\build.ps1 -Task Build
.\build.ps1 -Task Test -TestSuite Module -Tag 'Get-IMAsset','Set-IMAsset'
.\build.ps1
```

`Test` rebuilds the module; default `Verify` rebuilds and includes the full
module/QA/infrastructure suites. Do not run Build, full Module, full
Infrastructure and Verify consecutively merely to satisfy duplicate gates.
Use combined affected tags per coherent batch, then one final `.\build.ps1`
after source/test fixes and contract review settle. Rerun a focused selector
after a failure; repeat final verification if subsequent executable changes
invalidate it. Documentation-only follow-ups do not require another full run.

`Verify` (the default) builds and runs unit, QA and infrastructure tests.
`-Tasks`, `-PesterPath`, and task `pack` are not supported.
For targeted unit tests, use `.\build.ps1 -Task Test -TestSuite Module -Tag '<cmdlet>'`
(multiple tags: `-Tag 'A','B'`). Each Describe is tagged `Unit` and its cmdlet name.
Tag-filtered runs skip coverage. Check that
tests were actually selected and executed. This does not replace the final
full verification or its coverage conversion.
Run build invocations sequentially because they rebuild the same output directory.

Use [Get-IMLibrary tests](../../../tests/Unit/Public/Public.Tests.ps1) as a
pattern, locating the current block rather than relying on historical line
numbers. Test every affected parameter set and mock all network access.
Assert exact method/path/query/body, omitted versus explicit false/zero/null,
arrays and nesting, session forwarding, pipeline binding, validation,
empty/error responses, pagination and output shape. Placeholder tests are
not evidence of parity.

### Live readiness and execution

- Before requesting a run, inspect changed integration expectations and shared
  setup helpers for removed enums, changed DTO types, optional/null values and
  pagination. Do not "fix" production output to match obsolete sentinel values.
- Use only the authorized integration demo. Check that `PSIMMICHURI`,
  `PSIMMICHAPIKEY`, `PSIMMICHUSER` and `PSIMMICHPASSWORD` are set, by name only.
  Confirm its exact version before execution. Raw `/server/version` returns
  major/minor/patch/prerelease; `Get-IMServer -Version` formats `version`.
- Obtain approval before each live run, naming full versus selected scope.
  Run sequentially, including retries, and coordinate with any remote run.
- Mutation tests must own their resources. Reuse
  [New-TestDisposableAsset.ps1](../../../tests/Integration/Support/New-TestDisposableAsset.ps1) for unique asset
  payloads; a deduplicated upload is not ownership. Use unique accounts for
  profile/preferences/delete/restore tests, not persistent shared test users.
  Existing fixtures may be used for reads only.
- Record owned IDs immediately, clean them in `finally`/`AfterAll`, continue
  cleanup across individual failures and report aggregated errors. A failed
  cleanup is a failed run. Never silently swallow teardown failures.
- No writes to pre-existing assets/users/settings/jobs by default. If a
  configuration scenario genuinely requires changing shared settings, obtain
  explicit approval, snapshot and restore exact state even on failure, and
  document that exception; otherwise keep it blocked.
- For tag association tests, wait for the specific association to appear
  before removing it, then poll for its absence with a bounded timeout. Check
  per-asset API results and report timeouts rather than silently retrying writes.
- Do not send credentials or demo-instance details to third-party services or
  commit them to the repository. Preserve raw reports privately before another
  build overwrites them; publish only sanitized diagnostic summaries.

Group failures by shared setup and distinct root message before editing.
In 4.0.0, one largest-asset authorization defect caused 39 reported failures;
the other four were stale assertions. Trace the server message and request
predicate instead of treating every downstream failure as a separate bug or
assuming every 401 means invalid credentials. Do not rerun live writes solely
to reproduce information already present in an existing report.

Only with an authorized disposable target-version server, set `PSIMMICHURI`,
`PSIMMICHAPIKEY`, `PSIMMICHUSER`, and `PSIMMICHPASSWORD` securely and run:

```powershell
.\build.ps1 -Task Test -TestSuite Integration
```

Record the actual server version and skipped scenarios. Keep credentials out
of reports. Exercise lifecycle cleanup while preserving pre-existing assets.
Default local verification excludes live integration.

Re-run endpoint and contract inventories after implementation. Require:

- Every eligible nondeprecated target endpoint has verified cmdlet behavior.
- Every removed route used by source has a tested migration or documented
  intentional removal.
- Every relevant DTO/property/enum/auth change has been checked.
- No unresolved blockers are hidden by exclusions or rounded coverage.
- Full build/tests pass, and live claims have real target-version evidence.
- CI covers the project's supported PowerShell/platform matrix.

If live validation or final-spec verification is unavailable, report that
limitation instead of calling the upgrade fully verified.

## 6a. Definition of done

An upgrade is complete only when every item below is true, and the handoff
states each one with evidence:

1. The target spec is verified (`info.version`, commit, SHA256) and committed.
2. Every removed, deprecated, or added operation from the spec comparison, and every eligible
   non-deprecated target endpoint, is `verified`, `excluded` with a reason that
   the maintainer has approved, or `blocked` with an owner. No `needs-change`,
   `missing` or unreviewed `covered` rows remain. An exclusion added by the
   assistant alone does not count.
3. Every route physically removed from the target spec and used by source has a
   tested migration to a verified replacement, or a maintainer-approved removal
   with user impact noted.
4. Every deprecated route used by source is either migrated to a verified
   successor (a replacement that the spec or release notes present as its
   successor) or retained with a recorded reason. Deprecation is not an
      instruction to delete.
5. Final `.\build.ps1` passes (build, module/QA and infrastructure), apart from
   failures recorded as pre-existing with their cause. Equivalent separate
   suite evidence is acceptable; do not rerun identical gates for bookkeeping.
6. The authorized full integration suite passes against the target demo,
   sequentially with cleanup and skips recorded. If only a selection is
   authorized or the server is unavailable, state that full live validation is
   blocked, identify the owner/next action, and do not call the upgrade fully
   integration-verified.
7. README compatibility and coverage figures are updated, and the assessment
   records the batch commits, test results and remaining scope decisions.
8. The maintainer has been told that PR creation, review, merge and release remain theirs.

## 7. Document and release deliberately

Update source help, examples, affected format/type handling, README supported
Immich versions and reproducible coverage figures. Express user-facing
features/fixes/breaking changes in batch commit messages. Release Please
automatically generates [CHANGELOG.md](../../../CHANGELOG.md) during release
preparation; do not manually duplicate planned release entries during upgrade
implementation. Keep internal test/process details out of user-facing entries.

Use Conventional Commits and follow the current
[release process](../../../BUILDING.md). During routine API work, do not
manually edit `.release-please-manifest.json`, `version.txt`, channel labels
or generated `output` files. Release Please prepares metadata; the build
derives version/prerelease data from tracked metadata and stamps the built
manifest. Coordinate the desired Immich major/minor target in the release PR
rather than assuming normal semantic-release increments will select it.

After reviewing and manually creating/merging the upgrade PR, the maintainer
initiates beta preparation through **Actions > Prepare release > beta**,
reviews the version, generated changelog, notes and CI, and merges the release
PR to publish. Stable promotion uses
**Prepare release > stable** only after the latest beta is published and
`main` has no intervening commits. Let workflows enforce tag, version,
prerelease flag and built-manifest consistency. These are maintainer-controlled
steps, not actions for the assistant to execute during the upgrade.

When the intended version is not the normal Conventional Commit increment,
review the `Release-As` footer guidance in BUILDING.md with the maintainer and
verify the resulting beta release PR version. Do not use a dummy feature/fix
commit or hand-edit metadata to force the target.

Comment-based source help is the documentation source of truth. The
`scripts\Update-Docs.ps1` publishing path requires a checked-out documentation
repository and `DOCS_GITHUB_TOKEN`; run it only when documentation publishing
is authorized, not as a prerequisite for a local assessment.

## 8. Improve this process during and after every upgrade

After resolving a relevant mistake, failed approach or avoidable repetition,
close the learning loop within the current batch, not only at final handoff:

1. Establish the observed failure and verified cause; distinguish an assistant
   workflow mistake, repository defect, tool limitation or environment issue.
2. Record a short dated entry in the assessment: symptom, cause, working
   correction, exact supporting command/test and the prevention for next time.
   Record uncertain causes as hypotheses, not established guidance.
3. If reusable, update the narrowest home immediately: upgrade decisions and
   tool selection here, executable build/test shortcuts in `BUILDING.md`, or
   a brief contributor-wide reminder in Copilot instructions. Link rather than
   copying the same procedure into all three.
4. Replace advice shown to be wrong and include conditions for tool shortcuts.
   Avoid a new permanent rule for a one-off typo, a chronological tool log or
   speculative automation. If a prevention needs code/tooling outside the
   current scope, record a follow-up rather than silently expanding the task.
5. At handoff, summarize which lessons were promoted and which remain open.
   Verify that the updated instructions do not contradict existing gates.

Keep counts, work status and version-specific mappings in the assessment, not
in always-on Copilot instructions. Consult the existing learning and tool
playbook before the next batch; documentation only saves time if it changes the
next action.

The handoff should identify the upgrade branch, batch commits and user-facing
summaries, next actionable batch, blockers, exact tests run and remaining scope
decisions. State that manual PR review/creation, merge and release remain with
the maintainer so another session can continue without repeating discovery.
