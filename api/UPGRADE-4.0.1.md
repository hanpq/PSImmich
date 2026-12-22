# Immich 4.0.1 upgrade assessment

## Status and inputs

Implemented and validated for final Immich 4.0.1. The new album-contributions
operation is implemented; unchanged mappings carry forward reviewed 4.0.0
evidence, not static coverage. Four upstream-affected live mutation scenarios
remain explicitly skipped with maintainer approval.

| Input | Evidence |
| --- | --- |
| Baseline | Released PSImmich 4.0.0 at `25d548637ac82b90476891e4cc992c71e02a8b9b`, matching fetched `main` and tag `v4.0.0`; tracked version/Release Please manifest are 4.0.0. Source manifest remains the 2.3.1 build template. Supported baseline spec is `api.4.0.0.json`. |
| Branch | `upgrade/immich-4.0.1`, created from that clean release baseline; no pre-existing worktree edits. |
| Target | [Immich v4.0.1](https://github.com/immich-app/immich/releases/tag/v4.0.1), published 2026-12-21; final release, not draft/prerelease; embedded spec version `4.0.1`, OpenAPI 3.1. |
| Provenance | Immutable upstream commit `276e3c4d6ad2090ae82fbd530a3cef6912ecae1a`; [download URL](https://raw.githubusercontent.com/immich-app/immich/276e3c4d6ad2090ae82fbd530a3cef6912ecae1a/open-api/immich-openapi-specs.json). Download/local SHA256 `0AD178D842822139454CB090306ADF03581D6FB9B7673744EC6AA78131A7EEC2`; imported without reformatting. |
| Scope | Full upgrade process for target 4.0.1, preserving the approved 4.0.0 exclusions and ordinary multipart uploads. No new exclusion is needed for the added album-contributions endpoint. |
| Compatibility | Target 4.0.1; preserve existing cmdlet behavior and deprecated fields. No additional older-server compatibility claim or fallback. |
| Release intent | Maintainer requests stable PSImmich 4.0.1, with an empty release-enabling commit only if no implementation is needed. An API addition does require a feature commit; use `Release-As: 4.0.1` so its normal minor increment does not select 4.1.0. Release metadata remains maintainer/Release Please controlled. |
| Live approval | Initial full run, targeted tag diagnostic and final full run were each separately approved. Required environment variables were checked by name only, target version reconfirmed before each run, and all live execution was sequential. |

## Complete inventory and implementation gate

- [Target ledger](UPGRADE-4.0.1-ledger.csv): 303 target operations. Baseline 302,
  added 1, removed 0, common 302; `302 + 1 = 303`. Deprecated operations remain
  11. All eight HTTP methods were included.
- Exact retained target exclusions: 106 (111 historical entries in the exclusion
  file, of which five are absent from this target). Eligible: 197, including
  192 nondeprecated operations.
- [Schema delta inventory](UPGRADE-4.0.1-schemas.csv): 476 target schemas;
  one added, one annotated/changed, zero removed.
- Recursive comparison of the entire parsed specs used unordered object keys
  and ordered arrays. Exactly six differences: `info.version`, one added path,
  three new metadata properties on `AlbumResponseDto.contributorCounts`, and
  one added schema. No other request, response, enum, security or constraint
  differences were found.
- Public source, tests, generators and exclusions at the released baseline are
  unchanged since the completed 4.0.0 assessment commit `b0566ee`. Its concrete
  source/test reviews therefore carry forward for the 302 common operations;
  current validation must still pass.
- The new `getAlbumContributions` operation was `needs-change` before code work
  and is now `verified`. Final ledger: 197 verified, 106 retained exclusions,
  zero unresolved/blocked rows; all 192 eligible nondeprecated mappings have
  local contract evidence. Every target operation has a disposition and owner.
  No removed-route
  migration backlog exists; previous deprecated-route retention/migrations remain
  as documented in the [4.0.0 assessment](UPGRADE-4.0.0.md).

## New endpoint and behavior review

`GET /albums/{id}/contributions` (`getAlbumContributions`) requires
`album.read` and accepts the album UUID path parameter, with bearer/cookie/API
key authentication. Its 200 JSON response is an array of
`AlbumContributionResponseDto`: required `userId` and `assetCount` (integer,
0 through 9007199254740991). The upstream operation is alpha.

Public surface: `Get-IMAlbum -AlbumId <id> -Contributions`, with pipeline
album IDs, explicit/default sessions and typed contribution objects. Existing
album list/by-ID behavior and `contributorCounts` remain intact; deprecation
alone does not authorize removal.

The release notes also describe plugin-upgrade, library-file and image-processing
fixes with no other spec change. They disclose VectorChord 0.4 as the minimum,
replacing 0.3 support; database/image/server deployment remains outside this
PowerShell module upgrade. No database changes will be performed.

## Validation and commits

- `.\api\Compare-OpenApiSpecs.ps1 -OldSpecPath .\api\api.4.0.0.json -NewSpecPath .\api\api.4.0.1.json -ExclusionsPath .\api\exclusions.json -OutputPath <private-scratch>\comparison-4.0.1.md`: completed;
  one added operation, zero removed. Its reported `POST /search/large-assets`
  modification is a false positive for identical nullable type arrays, rejected
  by the complete recursive parsed-spec comparison.
- `.\tools\New-ImmichApiLayer.ps1 -SpecPath .\api\api.4.0.1.json`:
  four files written, 302 unchanged, zero removed. New wrapper, DTO and
  generated contract tests cover the added operation; existing contributor DTO
  and album property remain.
- `.\tools\New-ImmichApiLayer.ps1 -SpecPath .\api\api.4.0.1.json -Check`:
  passed, all 306 generated files current.
- `.\tools\Get-ImmichApiCoverage.ps1 -SpecPath .\api\api.4.0.1.json -OutputPath <private-scratch>\coverage-4.0.1.csv`:
  303 operations = 106 excluded + 195 tested + 2 unreachable.
  Static evidence is 195/197 (98.98%); the two intentionally unused deprecated
  routes are unchanged from 4.0.0. This is not a contract-parity percentage.
- `.\build.ps1 -Task Test -TestSuite Module -Tag 'Get-IMAlbum','New-IMAPIKey','ImmichApiLayer','ImmichDtoLayer'`:
  passed 1300, failed 0, skipped 0, not selected 4836. Includes seven focused
  contribution tests, existing album behavior, permission enum and generated
  request/DTO contracts.
- First `.\build.ps1`: 5033 passed, 1 failed, 1225 skipped. The single failure
  was the build coverage test's stale expected target operation count (302
  instead of 303), not a module/API failure. Updated that existing assertion;
  targeted confirmation and final full verification passed as recorded below.
- `.\build.ps1 -Task Test -TestSuite Infrastructure -Tag 'ApiCoverage'`:
  passed 3, failed 0; confirms the corrected operation-count assertion.
- Final `.\build.ps1`: passed 5034, failed 0, skipped 1225, not selected 0;
  mapped public/private source coverage 94.71% (4511/4763 instructions).
- First approved `.\build.ps1 -Task Test -TestSuite Integration` on final 4.0.1:
  passed 676, failed 1, skipped 10, not selected 0. All three new contribution
  cases passed, including typed 64-bit counts, pipeline album objects and an
  empty album; cleanup suites did not fail.
- Separately approved `.\build.ps1 -Task Test -TestSuite Integration -Tag 'Set-IMTag'`:
  all 9 selected tests passed unchanged, with cleanup successful.
- The full-run failure was `Tag.Set-IMTag.Removes a tag from an asset`: successful
  per-asset mutation response, then the removed tag remained visible after the
  existing 10-second bound. Request/response contract and source are unchanged.
  Upstream source has concurrent metadata/tag processing, but this run does not
  prove the exact race; no timeout increase or production workaround was made.
- The maintainer confirmed long-standing open upstream issues about lost API
  tag assignments and approved skipping **all four live association mutation
  scenarios**, retaining tag CRUD and all unit tests. No issue URL was supplied.
  Explicit `-Skip` markers and rationale are in `tests/Integration/Tag.tests.ps1`;
  these are live-evidence gaps, not new endpoint exclusions. Revisit next upgrade.
- `.\build.ps1 -Task Test -TestSuite Infrastructure -Tag 'TagIntegration','PluginIntegration'`:
  passed 5, failed 0. AST validation confirms exactly four explicit association
  skips and no syntax errors.
- Final separately approved `.\build.ps1 -Task Test -TestSuite Integration`:
  **673 passed, 0 failed, 14 skipped, not selected 0** on final 4.0.1.
  All three contribution scenarios passed again; no failed cleanup/container
  suites. Apart from the approved test skips, executable module code is unchanged
  from the successful full local verification.
- The 14 live skips comprise the four approved association mutation cases plus
  ten existing scenarios: person/tag asset filters (2), partner timeline (1),
  existing-passkey retrieval (1), person-thumbnail exports (2), server license
  (1), profile-picture exports (2), and workflow-log entries (1).
- Raw live logs and NUnit XML remain private. Report destinations above are
  redacted; target specs, selectors and all test commands are recorded explicitly.

## Commits and release handoff

- `b032053 docs(api): record verified Immich 4.0.1 inputs and scope`.
- `87e9515 feat(album): expose per-user contribution counts`, including the
  tested target/default updates and maintainer-approved live skips.
  Its footer is `Release-As: 4.0.1`.
- This assessment, final ledgers and reusable process lessons are committed
  separately as documentation. No release-enabling empty commit is necessary:
  the target has a genuine implemented feature.

Tracked release metadata, source manifest template, release configuration and
changelog are unchanged. Local builds still identify the module as the tracked
4.0.0 version; Release Please, not API implementation, prepares the new version.
Other supported PowerShell/platform combinations remain CI checks.

The maintainer should review and merge the upgrade commits preserving the
feature subject and `Release-As` footer, run the trusted-main integration gate,
then prepare beta and verify its generated version/notes before publication.
Promote that published beta to stable only with no intervening application
commits on `main`. The prior cross-repository documentation checkout/token
problem was not changed or revalidated by this API upgrade.

## Process learning

2026-12-22: a patch release can add an endpoint even when most release notes are
bug fixes. The verified 4.0.1 parsed spec revealed album contributions and
metadata-only deprecation annotations; full structural comparison avoided both
assuming no API work and repeating unchanged 4.0.0 mapping reviews.

The existing comparison command falsely classified identical nullable union
arrays as changed query types on `search/large-assets`. The complete recursive
comparison proved they were unchanged; documented this limitation at the
tool's workflow entry instead of expanding implementation scope.

The first full verification caught a numeric target-count assertion missed by
searching only for the old version string. Updated 302 to the reconciled 303
and added the coverage contract test to the workflow's target-update checklist.

Do not repeatedly rerun a known upstream race or conceal it with a longer
timeout. Preserve the observed failure and unchanged targeted pass, ask the
maintainer about known upstream reports, and record narrowly approved live
skips separately from endpoint/contract coverage.

PR creation/review/merge, beta preparation and stable promotion remain with the
maintainer. No push, PR creation, tag or publication is authorized.
