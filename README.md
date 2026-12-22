# PSImmich

This project has adopted the following policies [![CodeOfConduct](https://img.shields.io/badge/Code%20Of%20Conduct-gray)](https://github.com/hanpq/PSImmich/blob/main/.github/CODE_OF_CONDUCT.md) [![Contributing](https://img.shields.io/badge/Contributing-gray)](https://github.com/hanpq/PSImmich/blob/main/.github/CONTRIBUTING.md) [![Security](https://img.shields.io/badge/Security-gray)](https://github.com/hanpq/PSImmich/blob/main/.github/SECURITY.md) 

## Project status
[![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/hanpq/PSImmich/ci.yml?branch=main&label=build&logo=github)](https://github.com/hanpq/PSImmich/actions/workflows/ci.yml) [![Codecov](https://img.shields.io/codecov/c/github/hanpq/PSImmich?logo=codecov&token=qJqWlwMAiD)](https://codecov.io/gh/hanpq/PSImmich) [![Platform](https://img.shields.io/powershellgallery/p/PSImmich?logo=ReasonStudios)](https://img.shields.io/powershellgallery/p/PSImmich) [![PowerShell Gallery](https://img.shields.io/powershellgallery/dt/PSImmich?label=downloads)](https://www.powershellgallery.com/packages/PSImmich) [![License](https://img.shields.io/github/license/hanpq/PSImmich)](https://github.com/hanpq/PSImmich/blob/main/LICENSE) [![docs](https://img.shields.io/badge/docs-getps.dev-blueviolet)](https://getps.dev/modules/PSImmich) [![changelog](https://img.shields.io/badge/changelog-getps.dev-blueviolet)](https://github.com/hanpq/PSImmich/blob/main/CHANGELOG.md) ![GitHub release (latest SemVer including pre-releases)](https://img.shields.io/github/v/release/hanpq/PSImmich?label=version&sort=semver) ![GitHub release (latest SemVer including pre-releases)](https://img.shields.io/github/v/release/hanpq/PSImmich?include_prereleases&label=prerelease&sort=semver)

## About

PSImmich is a Powershell API wrapper for Immich

## Installation

### PowerShell Gallery

To install from the PowerShell gallery using PowerShellGet run the following command:

```powershell
Install-Module PSImmich -Scope CurrentUser
```

## Usage

Before calling the Immich cmdlets a session needs to be created. Currently it is supported to use an API key or credentials (username and password)

```powershell
Connect-Immich -BaseURL 'https://immich.domain.com' -AccessToken 'ztKkvGWVIacJATX7RLCbWCISpamwEQkLpakn8O48acE'
```

```powershell
$Cred = Get-Credential
Connect-Immich -BaseURL 'https://immich.domain.com' -Credential $Cred
```

You can verify that the connection is working by calling `Get-IMSession` and verifying that `AccessTokenValid` is `true`

```powershell
Get-IMSession

BaseUri          : https://immich.domain.com
AuthMethod       : AccessToken
AccessToken      : System.Security.SecureString
AccessTokenValid : True
Credential       : 
JWT              : 
APIUri           : https://immich.domain.com/api
ImmichVersion    : 1.98.2
SessionID        : 67055f46-51aa-42a2-8471-46170c441558
```

The session object can be passed to all cmdlets. This is useful if connection to more than one Immich instance is needed.

```powershell
$Session1 = Connect-Immich -BaseURL 'https://immich.domain.com' -AccessToken 'ztKkvGWVIacJATX7RLCbWCISpamwEQkLpakn8O48acE' -PassThru

Get-IMAsset -Session $Session1
```

To see available cmdlets you can use the following command

```powershell
Get-Command -Module PSImmich  | Format-Wide -Column 4 -Property Name                     

Add-IMActivity     Add-IMAlbumAsset          Add-IMAlbumUser    Add-IMAsset
Add-IMAssetTag     Add-IMMyProfilePicture    Add-IMPartner      Add-IMSharedLinkAsset 
...
...

```

## Available commands

For documentation about each command please see the [docs](https://getps.dev/modules/PSImmich)

## Immich compatibility

The current source targets **Immich 4.0.1 only**. Upgrade validation, approved
API exclusions and remaining gaps are recorded in the
[4.0.1 assessment](api/UPGRADE-4.0.1.md); endpoint reachability is not a claim
of complete API parity. Published module versions can lag development source.

The verified target has 303 operations, with 106 approved exclusions. All 192
eligible nondeprecated operations have reviewed public mappings and unit
evidence. Static reference coverage is 195/197 (98.98%); two deprecated routes
are intentionally replaced rather than called. See the assessment for exact
commands, contract dispositions and live-test evidence.

- `Get-IMAlbum -AlbumId ... -Contributions` returns per-user asset counts through
  the new alpha endpoint. Existing album results retain the deprecated
  `contributorCounts` property for compatibility.
- Search supports cursor-based paging. Person birth dates use `YYYY-MM-DD`.
- Largest-asset queries include timeline and archived assets, excluding hidden
  and locked assets so vault elevation is not required.
- Multipart asset uploads remain supported; the resumable upload protocol and
  interactive app-code login are excluded.
- `Get-IMServer -ConfigurationFields` shows configuration sources and editability.
  `-StorageTemplateOptions` includes presets; `-StorageTemplate` previews a path.
- `Get-IMAppriseTag` lists notification availability and tags.
  `Send-IMTestMessage -AppriseUrl` tests Apprise without changing stored settings.
- `Get-IMTag -AssetId` retrieves associations. `Remove-IMTag -Id ... -AssetId ...`
  removes associations without deleting tags. `Set-IMTag -ClearColor` sends null.
  Four live association-mutation scenarios are temporarily skipped with
  maintainer approval for known upstream reliability issues; unit contracts remain tested.
- Nullable response properties may contain `$null`; do not assume sentinel dates
  or numeric zero mean an absent value. Shared links no longer allow uploads by
  default; request upload permission explicitly.
- `Get-IMUser -Me` retains the full administrator user response.
  `Get-IMPerson` retrieves all result pages.
- `Copy-IMAssetInfo -Favorite` copies favorite state. The unsupported `-Metadata`
  option now fails explicitly instead of sending a field the server ignores.
  Selecting any copy option disables unselected options.

Configuration reads require admin configuration read permission; storage
template previews require admin configuration update permission. Apprise reads
and test messages require notification read/create permission respectively.
Maintenance start/stop and database restore remain outside the approved scope.

## Versioning

PSImmich follows Immich's versioning scheme to indicate compatibility:

- **Major.Minor versions match Immich** - PSImmich 4.0.x targets Immich 4.0.x.
- **Patch version starts with Immich's patch number** - If Immich releases 4.0.0, PSImmich starts at 4.0.0.
- **Subsequent PSImmich releases increment the patch** - Additional PSImmich updates become 4.0.1, 4.0.2, etc. until the next Immich version is released.

This ensures you can easily identify which Immich version is supported by checking the first two version numbers.
