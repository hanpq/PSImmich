# Immich 4.0.0 upgrade assessment

## Status and inputs

Implementation in progress; no claim of complete contract or live parity.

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

## Ordered implementation backlog

1. Support OpenAPI 3.1 nullable unions in generation and account for all valid
   HTTP methods; regenerate exact 4.0.0 routes/DTOs and test generated output.
2. Verify PUT-to-PATCH migrations and affected request DTOs; preserve public
   UX, explicit/default sessions, false/zero/null and output shapes.
3. Address release-guide changes: strict person birth dates, removed upload
   device identifiers, original media handling, cursor search, renamed library
   jobs, nullable fields, non-empty passwords and shared-link upload defaults.
4. Migrate deprecated storage-template options to its verified admin successor;
   add configuration fields/template previews, Apprise and bulk-tag features.
5. Review remaining contracts, validations, response/type/format handling,
   permissions, tests and source REST calls. Update compatibility documentation
   without claiming unverified full parity.
6. Reconcile inventories and run full local verification. Obtain fresh approval
   before each sequential live run against an authorized disposable 4.0.0 demo
   server; report skipped scenarios and cleanup.

## Validation and batch history

- `.\api\Compare-OpenApiSpecs.ps1 -OldSpecPath .\api\api.3.4.0.json -NewSpecPath .\api\api.4.0.0.json -ExclusionsPath .\api\exclusions.json -OutputPath <session>\files\comparison-4.0.0.md`:
  completed; raw report and exclusion-aware console differ as documented above.
- `.\tools\Get-ImmichApiCoverage.ps1 -SpecPath .\api\api.4.0.0.json -OutputPath <session>\files\coverage-4.0.0.csv`:
  completed with the method-inventory limitation above.
- Recursive local/upstream comparison and independent endpoint/schema inventory:
  passed; generated the linked ledgers.
- Syntax and PSScriptAnalyzer checks for the seven parent-owned public
  configuration, notification and tag commands: passed.
- All four required live-test variables are set (names checked only).
  Maintainer approved one safe, sequential integration run; the authorized
  demo's version was checked and is `4.0.0`. No live mutations have run yet.
  Full integration is not approved: existing settings/account/maintenance tests
  may touch pre-existing server state. Select audited disposable/read-only
  scenarios and report all skips.
- Build, unit, infrastructure and live test-suite validation: pending.
- Implementation commits: pending.

## Dated learning

2026-12-21: the release moves to OpenAPI 3.1 and adds an `OPTIONS` upload
operation. The coverage and generation tools hard-code only five methods,
causing an incorrect total. Reconcile against all eight OpenAPI HTTP methods
before reporting percentages; test nullable-union handling before regeneration.
The inventory commands above provide the evidence.

PR creation, review, merge, release preparation and publication remain with the
maintainer. No push is authorized.
