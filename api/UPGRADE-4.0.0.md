# Immich 4.0.0 upgrade assessment

## Status and inputs

Ready for maintainer review: implementation and local contract verification
are complete within the approved scope. Full local verification and the full
authorized integration suite passed against final Immich 4.0.0 after the
follow-up fixes below. Ten integration cases were skipped; remote
platform-matrix results are still pending.

| Input | Evidence |
| --- | --- |
| Baseline | Supported Immich spec 3.4.0; tracked module 3.4.1 in `version.txt` and `.release-please-manifest.json`; source manifest remains the build template at 2.3.1. Baseline commit `fed9cde63fe01521ff376ef219dc953e1df603e8`, also the local `main` merge base. |
| Branch | Existing `upgrade/immich-4.0.0` at that baseline; initial worktree contained only the untracked target spec, preserved unchanged. |
| Target | [Immich v4.0.0](https://github.com/immich-app/immich/releases/tag/v4.0.0), published 2026-12-18; final release, embedded `info.version` is `4.0.0`, OpenAPI 3.1. |
| Provenance | Immutable commit `5442733f593aea9b5e826e476fc23ec2e21408da`; [upstream spec](https://raw.githubusercontent.com/immich-app/immich/5442733f593aea9b5e826e476fc23ec2e21408da/open-api/immich-openapi-specs.json). Local SHA256 `15B2E5749D72A28A076DB0FF2993863C739D28E942DEDAC335C4CB0757772FC8`; upstream SHA256 `66642CE25D2F16DFB57127C9FAA3EE125404DBFF088EA15D496933591E22AAB6`. Parsed objects match recursively with unordered object keys and ordered arrays. |
| Compatibility | Maintainer requested implementation and validation, target 4.0.0 only. No guessed older-server fallbacks. |
| Scope approval | On 2026-12-21 the maintainer retained existing exclusions, their replacement routes and deferred maintenance scope; excluded new interactive app-code login and resumable uploads while preserving ordinary multipart uploads. |
| Behavior evidence | [Release migration guide](https://immich.app/blog/v4-migration) and release notes reviewed. Server deployment/database migration is outside this module upgrade. |

## Contract inventories and implementation gate

- [Target ledger](UPGRADE-4.0.0-ledger.csv): one row for every target operation,
  including operation ID, caller, action, evidence, status and owner.
  Live-evidence entries retain their original batch history unless updated;
  the later full-suite result below supersedes earlier not-run qualifications
  for executed scenarios, without implying every parameter set ran.
- [Removed baseline operations](UPGRADE-4.0.0-removed.csv): separate migration
  ledger. Matching operation IDs identify candidates, not verified equivalence.
- [Schema deltas](UPGRADE-4.0.0-schemas.csv): recursive property/constraint
  differences, including OpenAPI 3.1 nullable representations. Three baseline
  schemas are removed: `SearchAlbumResponseDto`, `SearchFacetCountResponseDto`
  and `SearchFacetResponseDto`.
- Independent valid-method inventory: 287 baseline, 302 target, 30 added,
  15 physically removed and 272 common operations. Reconciles as
  `287 - 15 + 30 = 302`; 11 target operations are deprecated.
- All additions, removals and deprecated operations have ledger rows before
  implementation. Every target operation has one explicit status; initial
  unreviewed wired rows are `needs-change`, not `verified`.
- Approved exclusions have been applied to the four PUT-to-PATCH successors,
  the relocated notification-template preview, app-code login and resumable
  upload routes. The already-disabled maintenance lifecycle is explicitly
  excluded rather than counted as implemented because of unreachable code.
- Transitive reference inventory includes inherited parameters, security,
  request/response definitions and nested schema references, with cycle
  protection. 131 common operations have byte-equivalent canonical transitive
  contracts, but still require source mapping and behavior review.
- Initial coverage tool output: 301 operations, 92 excluded, 190 tested,
  19 unreachable; 190/209 wired. It omits `OPTIONS /uploads`, so its initial
  total is one short of the independent inventory. Static references are not
  parity evidence.
- The comparison tool's raw report includes 30 added and 15 physically removed
  operations. Its exclusion-aware console reports 30 added, 11 removed and
  5 modified; the console also classifies newly deprecated storage-template
  options as removed even though it remains in the target.

## Implementation outcomes and closure

- Generated transport/DTO support covers OpenAPI 3.1 nullable unions, nullable
  references and array elements, nested tuple structures, large integer bounds
  and binary request bodies, including explicitly empty bodies. All eight HTTP
  methods are inventoried. The target generates 305 files and 401 DTO classes.
- Optional scalar response properties now also preserve absence as null instead
  of fabricating false, zero or `DateTime.MinValue`. This changes 192 optional
  value-type properties without making required properties or array elements
  optional. DTOs do not separately track omitted versus explicitly null values.
- Existing functionality uses target PATCH routes, multipart upload fields,
  invariant person birth dates, cursor-based search and target timeline/queue
  filters. Unsupported legacy upload options fail explicitly.
- Server configuration field discovery, storage-template previews, Apprise
  discovery/test delivery and asset-tag association query/removal are exposed.
- The final source-contract review corrected additional null-coercion,
  fractional-coordinate, people-pagination and album-user WhatIf defects.
  The maintainer approved full administrator output for `Get-IMUser -Me`,
  optional/null workflow names and correcting `Copy-IMAssetInfo` to use
  `favorite`, not the unsupported `metadata` field.

Verification means the cmdlet's supported public mappings, output and behavior
have been reviewed against the target and exercised by non-generated tests. It
does not mean every optional API field has a dedicated PowerShell parameter or
that every command has been exercised against the live server.

### Coverage reconciliation

- Target: **302 operations**, including **11 deprecated**.
- Maintainer-approved exact target exclusions: **106**; eligible: **196**.
- Static references: **194/196 (98.98%)**, all classified `Tested` by the
  coverage tool; **191/191 eligible nondeprecated operations** are wired.
- The two intentionally unwired operations are deprecated
  `searchLargeAssets` and `getStorageTemplateOptions`; their public behavior
  moves to the verified replacements below.
- Contract dispositions: **196/196 eligible verified**, **106 excluded**,
  **0 missing**, **0 needs-change**, **0 blocked** and **0 unreviewed**.
  The verified total includes the two tested deprecated-route migrations,
  not direct invocation of those deprecated endpoints.
- All **15 removed-route rows** are resolved. Schema inventory: **27 added,
  133 changed, 3 removed**; generated DTO/route consistency checks pass.

Static `Tested` is only a source/test-reference classification, not a contract
review result. The target ledger records the latter separately.

### Deprecated routes and removed routes

| Old operation | Decision and behavior |
| --- | --- |
| `getStorageTemplateOptions` | `Get-IMServer -StorageTemplateOptions` now calls `getAdminStorageTemplateOptions` (`GET /admin/config/storage-template`), preserving presets. Permission changes from `systemConfig.read` to `adminConfig.read`; preview requires `adminConfig.update`. |
| `searchLargeAssets` | `Get-IMTopLargestAsset` uses `searchAssets`, positive file size, explicit timeline/archive visibility, descending `fileSizeInBytes` and the requested Size. Hidden and locked assets are excluded without requiring vault elevation. It returns asset objects, not the search envelope; ID is now the deterministic tie-breaker. |
| `getServerConfig`, `getServerFeatures` | Retained: the target still contains them, and no verified replacement preserves their existing flattened public output. |
| `runQueueCommandLegacy` | Retained for start and failed-only clearing. There is no verified modern start replacement; `emptyQueue(failed=true)` also clears pending jobs, which is not equivalent. |

Fifteen baseline routes are physically absent. Ten have public callers and
target PATCH successors; the other five had no public caller and their obsolete
generated functions are removed. Successor scope remains explicit in the
[removed-operation ledger](UPGRADE-4.0.0-removed.csv).

### Spec/release-guide discrepancy

The migration guide names `LibraryOfflineAssets`, but the immutable target
`JobName` enum still contains `LibraryRemoveAsset`, not `LibraryOfflineAssets`.
The actual additions are `AssetUploadCleanup`, `AssetUploadCleanupQueueAll` and
`SendApprise`; removals are `LibraryScanAssetsQueueAll` and `LibrarySyncAssets`.
The target spec governs generated enum validation. The permission enum is
unchanged from 3.4.0; its regression now reads the explicitly selected 4.0.0
target.

## Validation and batch history

- `.\api\Compare-OpenApiSpecs.ps1 -OldSpecPath .\api\api.3.4.0.json -NewSpecPath .\api\api.4.0.0.json -ExclusionsPath .\api\exclusions.json -OutputPath <session>\files\comparison-4.0.0.md`:
  completed; raw report and exclusion-aware console differ as documented above.
- `.\tools\Get-ImmichApiCoverage.ps1 -SpecPath .\api\api.4.0.0.json -OutputPath <session>\files\coverage-4.0.0.csv`:
  completed with the method-inventory limitation above.
- Recursive local/upstream comparison and independent endpoint/schema inventory:
  passed; generated the linked ledgers.
- `.\tools\New-ImmichApiLayer.ps1 -SpecPath .\api\api.4.0.0.json -Check`:
  passed, 305 generated files current, including the optional-scalar correction.
- `.\build.ps1 -Task Build`: passed.
- `.\build.ps1 -Task Test -TestSuite Module -Tag 'Get-IMServer','Get-IMAppriseTag','Send-IMTestMessage','Get-IMTag','New-IMTag','Set-IMTag','Remove-IMTag'`:
  passed, 114 tests.
- `.\build.ps1 -Task Test -TestSuite Module`: initial complete run passed,
  4,853 tests, 0 failed, 1,221 skipped; source instruction coverage 94.59%
  (4,460/4,715).
- `.\build.ps1 -Task Test -TestSuite Infrastructure`: passed, 123 tests.
- `.\build.ps1`: initial complete verification passed, 4,976 tests, 0 failed,
  1,221 skipped, 94.59% source instruction coverage.
- `.\build.ps1 -Task Test -TestSuite Module -Tag 'ImmichApiLayer','ImmichDtoLayer','Set-IMAsset','Set-IMMemory','Remove-IMUser'`:
  passed after the optional-scalar correction and new request-body assertions:
  1,309 selected, 1,309 passed, 0 failed.
- `.\build.ps1 -Task Test -TestSuite Module -Tag 'Add-IMAlbumUser','New-IMAlbum','Set-IMAlbumUser','Copy-IMAssetInfo','Set-IMAsset','Set-IMAssetMetadata','New-IMLibrary','Get-IMMemory','Get-IMPerson','Search-IMAsset','New-IMSharedLink','Set-IMSharedLink','Get-IMUser','New-IMUser','Set-IMUser','New-IMWorkflow','Set-IMWorkflow','New-IMAPIKey','Set-IMMemory','Remove-IMUser'`:
  passed after all public corrections, **371 selected/passed**, 0 failed.
- Upgrade-closure `.\build.ps1` after the original source/test changes and approved local commit
  reconstruction: **5,020 passed, 0 failed, 1,221 skipped**, 0 unselected.
  Source instruction coverage **94.70% (4,501/4,753)**. Includes the build,
  full unit/QA suites and all 123 infrastructure tests.
- Final `.\tools\Get-ImmichApiCoverage.ps1 -SpecPath .\api\api.4.0.0.json -OutputPath .\output\api-coverage.csv`:
  302 total, 106 excluded, 194 statically tested and 2 intentionally unwired
  deprecated operations, matching the reconciliation above.
- Final generator `-Check`: passed, 305 files current.
- Follow-up `.\build.ps1 -Task Test -TestSuite Module -Tag 'Get-IMTopLargestAsset'`:
  **15 passed, 0 failed**, including the exact authorized visibility filter.
- Follow-up `.\build.ps1` after the largest-asset fix: **5,020 passed, 0 failed,
  1,221 skipped**. Source instruction coverage **94.70% (4,502/4,754)**.

Local skips comprise 1,208 generated-wrapper QA exclusions, 3 Windows PowerShell
Desktop-only cases on Core, 9 disabled maintenance cases and 1 pre-existing raw
passthrough case. The NUnit report supplies no additional skip reason.

The initial complete results are retained as batch history, not substituted
for the final full run. Local execution uses PowerShell 7.7.1 on Windows.
CI is configured for PowerShell 7 on Linux/macOS/Windows, Windows
PowerShell 5.1, and a separate Linux infrastructure job. Those remote matrix
jobs have not run for this unpushed branch.

### Approved live evidence

All four `PSIMMICH*` variables were checked by name only, and the authorized
demo's server version was confirmed as exactly **4.0.0** before execution.
The maintainer approved one safe sequential selection:

```powershell
.\build.ps1 -Task Test -TestSuite Integration -Tag 'Get-IMServer','Get-IMAppriseTag','Get-IMPasskey','New-IMTag','Get-IMTag','Set-IMTag','Remove-IMTag'
```

Result: **50 passed, 0 failed, 1 skipped**, with 633 unselected. The skipped case
was passkey read-by-ID because no existing passkey was available; none was
created. Server/configuration reads and nonmutating storage-template preview
passed. Apprise discovery passed without sending notifications. Tag tests used
disposable tags/assets, checked per-asset results and waited for associations
to appear/disappear before cleanup. No cleanup error was reported.

In that initial selection, public asset import was not exercised: disposable assets were uploaded through
the generated multipart wrapper. No existing settings/assets/accounts were
intentionally changed. Apprise test delivery, account/maintenance mutations,
the later public-contract corrections and a complete integration suite were
not exercised live at that point.

### Full integration follow-up: 2026-12-21

The maintainer subsequently requested the full integration suite after
observing 43 failures, then explicitly approved fixing those failures and
isolating unsafe writes before one full run.

- Thirty-nine failures cascaded from the largest-asset query. Its
  `visibility != hidden` filter still included the target's `locked` visibility,
  so the server returned HTTP 401, `Elevated permission is required`.
  An explicit `visibility in [timeline, archive]` filter returned HTTP 200
  without requesting elevated access. This also fixes Face pipeline selection
  and the shared Memories setup.
- Four stale assertions expected the removed `paused` queue-job status,
  fabricated maintenance progress, narrowed current-user DTO and sentinel
  deletion date. Tests now match the target's valid statuses, optional progress,
  full administrator DTO and null restored deletion date.
- Mutable asset/edit/metadata/copy, activity and shared-link scenarios now use
  newly uploaded disposable assets. Their albums, tags, comments, links and
  files are cleaned up with visible, aggregated cleanup failures.
- User mutations now use two unique run-owned accounts, removed permanently
  during cleanup. Profile tests authenticate as a disposable user; preference
  and delete/restore tests no longer change the administrator or reuse
  pre-existing persistent test accounts.

Executed sequentially after reconfirming the demo was final **4.0.0**:

```powershell
.\build.ps1 -Task Test -TestSuite Integration
```

Result: **674 passed, 0 failed, 10 skipped, 0 unselected** in 106.83 seconds.
The build completed successfully, including teardown; no cleanup failure was
reported. The ten skipped cases were:

- Two asset queries requiring person/tag fixture associations.
- Partner timeline enablement.
- Existing-passkey read-by-ID.
- Two person-thumbnail exports.
- Server-license retrieval.
- Two existing-user profile exports.
- Workflow-log DTO retrieval when entries exist.

This full run supersedes the earlier limited-live qualification for executed
scenarios, not the documented skips or deliberate exclusions. Further live
runs still require fresh approval.

### Committed batches

| Commit | Outcome |
| --- | --- |
| `8bab1b4` | Verified upgrade inputs, target spec, scope and initial ledgers. |
| `915344c` | Nullable responses, large counters, binary handling and exact target generation. |
| `d598dc8` | Upload/search/update compatibility migrations and focused tests. |
| `3e761fa` | Configuration field discovery and storage-template preview/options migration. |
| `9bbe2d2` | Asset-tag association querying and bulk removal. |
| `133cc3f` | Apprise discovery and ShouldProcess-protected test delivery. |
| `1f90caa` | Track the Apprise discovery cmdlet omitted by a Windows pathspec casing mismatch. |
| `f985ace` | Target-version passkey integration and plugin-trigger contract checks. |
| `8115629` | Preserve absent optional response scalars without fabricated defaults. |
| `4cbb80e` | Exact association/memory/account request-body, batching and session evidence. |
| `ad64ee6` | Copy favorite state and explicitly reject unsupported metadata copying; corrected selection help and tests. |
| `8fc3f33` | Preserve bounded fractional coordinates and require object-valued asset metadata. |
| `3c75c60` | Preserve nullable album/search/shared-link/workflow requests and allow unnamed workflows. |
| `5d7e0b4` | Retain complete current-user administrator output and nullable account quota/storage fields. |
| `f2f374c` | Honor WhatIf for album-user additions and role changes. |
| `ab2380c` | Require library ownership, retrieve all people pages and use invariant memory dates. |
| `b193e76` | Exclude hidden/locked assets from largest-asset searches using an explicit normal-visibility filter. |
| `fb7bf21` | Isolate live mutations with disposable assets/accounts and align Immich 4 integration assertions. |

Release metadata and changelog are deliberately unchanged. Preserve individual
Conventional Commits when merging so their user-facing subjects reach Release
Please; do not squash away the feature/fix batches.

### Remaining limitations and maintainer gates

- The 106 exclusions remain full-API gaps, not implemented endpoints. No new
  exclusions were added merely to hide unresolved implementation work.
- Some existing client validation is intentionally less restrictive than the
  server: UUIDv4-only constraints, memory years 1000-9999, a stack minimum of
  two assets and library-array limits of 128 are not all enforced locally.
  Invalid inputs can be rejected by the server; supported valid mappings are
  covered. These pre-existing validation limitations are not new capabilities.
- The full integration suite passes with the ten skips above. Coverage of
  skipped fixture-dependent paths, every optional API field/state and the
  remote platform matrix is not claimed.
- Maintainer next steps: review this branch and its individual commits,
  create the PR manually, obtain CI/matrix results, authorize any further
  disposable live testing as needed, and control merge and subsequent release.

## Dated learning

2026-12-21: the release moves to OpenAPI 3.1 and adds an `OPTIONS` upload
operation. The coverage and generation tools hard-code only five methods,
causing an incorrect total. Reconcile against all eight OpenAPI HTTP methods
before reporting percentages; test nullable-union handling before regeneration.
The inventory commands above provide the evidence.

2026-12-21: nullable wire fields and optional response fields are separate
concerns. Nonnullable but optional value types also fabricated defaults when
omitted. Emit nullable scalar DTO properties for either case, preserving
required fields and array element types. Generator consistency and 1,309
focused tests, including omitted plugin enabled/notification readAt/duration
regressions, passed.

2026-12-21: Windows case-insensitive directory lookup allowed a new cmdlet to
remain untracked after a differently cased pathspec. Stage the actual tracked
domain capitalization and verify new paths with `git ls-files`; the Apprise
cmdlet and new request-contract test file are now tracked, with no case-colliding
tracked paths. This check is promoted into the upgrade workflow.

2026-12-21: filtering zero-context patches from the central unit-test file
misplaced additions relative to BeforeAll/Describe setup in six local commits.
The maintainer explicitly approved reconstructing those six unpushed commits.
Complete Describe contexts were then staged from parsed snapshots; every
snapshot parsed and preserved nonselected contexts, and a byte-for-byte diff
check confirmed the working files were unchanged. Final full verification
passed 5,020 tests. Preserve test contexts and validate the index snapshot when
splitting future batches; this guidance is promoted into the upgrade workflow.

2026-12-21: integer `ValidateRange` bounds rounded fractional coordinate inputs
before comparison, accepting values such as 90.01. Floating-point bounds
(`-90.0/90.0`, `-180.0/180.0`) preserve geographic validation precision. The
new fractional and just-outside-boundary regressions passed in the final suite.

2026-12-21: OpenAPI endpoint authorization alone did not reveal the vault
elevation requirement introduced by including locked visibility in a negative
filter. Validate visibility predicates against the complete target enum and
use an explicit normal-visibility set for ordinary library searches. A
read-only diagnostic exposed the 401, the corrected predicate returned 200,
15 focused unit tests passed, and the full integration suite passed 674 tests.
Keep live expectations aligned with optional DTO absence rather than restoring
fabricated zero/sentinel values merely to satisfy stale tests.

PR creation, review, merge, release preparation and publication remain with the
maintainer. No push is authorized.
