# Immich 4.0.1 upgrade assessment

## Status and inputs

Implementation in progress. Exactly one new operation requires implementation;
unchanged mappings carry forward reviewed 4.0.0 evidence, not static coverage.

| Input | Evidence |
| --- | --- |
| Baseline | Released PSImmich 4.0.0 at `25d548637ac82b90476891e4cc992c71e02a8b9b`, matching fetched `main` and tag `v4.0.0`; tracked version/Release Please manifest are 4.0.0. Source manifest remains the 2.3.1 build template. Supported baseline spec is `api.4.0.0.json`. |
| Branch | `upgrade/immich-4.0.1`, created from that clean release baseline; no pre-existing worktree edits. |
| Target | [Immich v4.0.1](https://github.com/immich-app/immich/releases/tag/v4.0.1), published 2026-12-21; final release, not draft/prerelease; embedded spec version `4.0.1`, OpenAPI 3.1. |
| Provenance | Immutable upstream commit `276e3c4d6ad2090ae82fbd530a3cef6912ecae1a`; [download URL](https://raw.githubusercontent.com/immich-app/immich/276e3c4d6ad2090ae82fbd530a3cef6912ecae1a/open-api/immich-openapi-specs.json). Download/local SHA256 `0AD178D842822139454CB090306ADF03581D6FB9B7673744EC6AA78131A7EEC2`; imported without reformatting. |
| Scope | Full upgrade process for target 4.0.1, preserving the approved 4.0.0 exclusions and ordinary multipart uploads. No new exclusion is needed for the added album-contributions endpoint. |
| Compatibility | Target 4.0.1; preserve existing cmdlet behavior and deprecated fields. No additional older-server compatibility claim or fallback. |
| Release intent | Maintainer requests stable PSImmich 4.0.1, with an empty release-enabling commit only if no implementation is needed. An API addition does require a feature commit; use `Release-As: 4.0.1` so its normal minor increment does not select 4.1.0. Release metadata remains maintainer/Release Please controlled. |
| Live approval | Maintainer approved one full sequential integration run after implementation/local checks. Required environment variables are set, checked by name only; configured demo reports final 4.0.1. Reconfirm before execution. |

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
- The new `getAlbumContributions` operation is `needs-change` before code work.
  Every target operation already has a disposition and owner. No removed-route
  migration backlog exists; previous deprecated-route retention/migrations remain
  as documented in the [4.0.0 assessment](UPGRADE-4.0.0.md).

## New endpoint and behavior review

`GET /albums/{id}/contributions` (`getAlbumContributions`) requires
`album.read` and accepts the album UUID path parameter, with bearer/cookie/API
key authentication. Its 200 JSON response is an array of
`AlbumContributionResponseDto`: required `userId` and `assetCount` (integer,
0 through 9007199254740991). The upstream operation is alpha.

Planned public surface: `Get-IMAlbum -AlbumId <id> -Contributions`, with pipeline
album IDs, explicit/default sessions and typed contribution objects. Existing
album list/by-ID behavior and `contributorCounts` remain intact; deprecation
alone does not authorize removal.

The release notes also describe plugin-upgrade, library-file and image-processing
fixes with no other spec change. They disclose VectorChord 0.4 as the minimum,
replacing 0.3 support; database/image/server deployment remains outside this
PowerShell module upgrade. No database changes will be performed.

## Validation and commits

Pending: spec-comparison command, generator/coverage reconciliation, focused
tests, final full local verification and the approved full integration run.
Record exact results and skipped scenarios here; no live claim yet.

## Process learning

2026-12-22: a patch release can add an endpoint even when most release notes are
bug fixes. The verified 4.0.1 parsed spec revealed album contributions and
metadata-only deprecation annotations; full structural comparison avoided both
assuming no API work and repeating unchanged 4.0.0 mapping reviews.

PR creation/review/merge, beta preparation and stable promotion remain with the
maintainer. No push, PR creation, tag or publication is authorized.
