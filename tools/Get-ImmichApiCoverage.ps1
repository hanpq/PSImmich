<#
.SYNOPSIS
    Reports which OpenAPI operations the module reaches through the internal API layer.

.DESCRIPTION
    Each operation in the spec maps to one generated function, named
    Invoke-ImmichApi<operationId in PascalCase> (see tools/New-ImmichApiLayer.ps1).
    Every operation is classified as:
    - Excluded:    listed in api/exclusions.json by method and path.
    - Tested:      referenced by module source and a non-generated unit test.
    - Reachable:   referenced by module source but not a non-generated unit test.
    - Unreachable: not referenced by module source outside source/private/api.

    Reachability and testing are static name references, not proof that parameters,
    response mapping or cmdlet behavior are correct. Generated route tests are excluded
    because they exist even for operations without a public caller.

.PARAMETER SpecPath
    OpenAPI JSON specification. Defaults to api/api.4.0.1.json.

.PARAMETER ExclusionsPath
    Exclusion list with ExcludedPaths entries (Path, Method, Reason).

.PARAMETER SourcePath
    Module source folder.

.PARAMETER TestPath
    Unit test folder.

.PARAMETER OutputPath
    Optional CSV file to write the per-operation report to.

.PARAMETER PassThru
    Emit the per-operation report objects to the pipeline.

.PARAMETER Strict
    Exit with code 1 when a non-excluded operation is unreachable.

.EXAMPLE
    .\tools\Get-ImmichApiCoverage.ps1 -OutputPath .\output\api-coverage.csv
#>
[CmdletBinding()]
param(
    [string]$SpecPath = (Join-Path $PSScriptRoot '..\api\api.4.0.1.json'),
    [string]$ExclusionsPath = (Join-Path $PSScriptRoot '..\api\exclusions.json'),
    [string]$SourcePath = (Join-Path $PSScriptRoot '..\source'),
    [string]$TestPath = (Join-Path $PSScriptRoot '..\tests\Unit'),
    [string]$OutputPath,
    [switch]$PassThru,
    [switch]$Strict
)

$ErrorActionPreference = 'Stop'

# Must match the HTTP methods and naming used by tools/New-ImmichApiLayer.ps1.
$HttpMethods = @('get', 'post', 'put', 'patch', 'delete', 'options', 'head', 'trace')

function ConvertTo-PascalCase([string]$Name)
{
    $Parts = @([regex]::Split($Name, '[^A-Za-z0-9]+') | Where-Object { $_ })
    return (($Parts | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) }) -join '')
}

function Get-ReferencedFunctionName([string[]]$Folders, [string[]]$ExcludeFolders = @(), [string[]]$ExcludeFiles = @())
{
    $Files = foreach ($Folder in $Folders)
    {
        Get-ChildItem -LiteralPath $Folder -Filter '*.ps1' -Recurse -File |
            Where-Object {
                $FullName = $_.FullName
                -not ($ExcludeFolders | Where-Object { $FullName.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }) -and
                -not ($ExcludeFiles | Where-Object { $FullName.Equals($_, [StringComparison]::OrdinalIgnoreCase) })
            }
    }

    $Names = @{}
    foreach ($File in $Files)
    {
        foreach ($Match in [regex]::Matches((Get-Content -LiteralPath $File.FullName -Raw), 'Invoke-ImmichApi[A-Za-z0-9]+'))
        {
            $Names[$Match.Value] = $true
        }
    }
    return $Names
}

$SpecFullPath = (Resolve-Path -LiteralPath $SpecPath).Path
$Spec = Get-Content -LiteralPath $SpecFullPath -Raw | ConvertFrom-Json
$Exclusions = (Get-Content -LiteralPath (Resolve-Path -LiteralPath $ExclusionsPath).Path -Raw | ConvertFrom-Json).ExcludedPaths

$SourceFull = (Resolve-Path -LiteralPath $SourcePath).Path
$GeneratedFolder = Join-Path $SourceFull 'private\api'
$ReachableNames = Get-ReferencedFunctionName -Folders @($SourceFull) -ExcludeFolders @($GeneratedFolder)
$TestFull = (Resolve-Path -LiteralPath $TestPath).Path
$GeneratedRouteTests = Join-Path $TestFull 'Private\ImmichApi.Generated.Tests.ps1'
$TestedNames = Get-ReferencedFunctionName -Folders @($TestFull) -ExcludeFiles @($GeneratedRouteTests)

$Report = foreach ($PathProperty in $Spec.paths.PSObject.Properties)
{
    foreach ($Method in $HttpMethods)
    {
        $Operation = $PathProperty.Value.$Method
        if ($null -eq $Operation)
        {
            continue
        }

        $FunctionName = 'Invoke-ImmichApi' + (ConvertTo-PascalCase ([string]$Operation.operationId))
        $Path = $PathProperty.Name
        $MethodUpper = $Method.ToUpperInvariant()

        $Exclusion = $Exclusions | Where-Object { $_.Path -eq $Path -and $_.Method -eq $MethodUpper } | Select-Object -First 1
        $Status = if ($Exclusion)
        {
            'Excluded' 
        }
        elseif (-not $ReachableNames.ContainsKey($FunctionName))
        {
            'Unreachable'
        }
        elseif ($TestedNames.ContainsKey($FunctionName))
        {
            'Tested'
        }
        else
        {
            'Reachable'
        }

        [pscustomobject]@{
            Method      = $MethodUpper
            Path        = $Path
            OperationId = [string]$Operation.operationId
            Function    = $FunctionName
            Deprecated  = [bool]$Operation.deprecated
            Status      = $Status
            Reason      = if ($Exclusion)
            {
                [string]$Exclusion.Reason 
            }
            else
            {
                '' 
            }
        }
    }
}

$Total = @($Report).Count
$Counts = $Report | Group-Object Status | ForEach-Object { [pscustomobject]@{ Status = $_.Name; Count = $_.Count } }
$Eligible = $Total - (@($Report | Where-Object Status -EQ 'Excluded')).Count
$Covered = @($Report | Where-Object { $_.Status -in 'Tested', 'Reachable' }).Count

Write-Host ('Spec: {0} ({1} operations, {2} excluded)' -f (Split-Path $SpecFullPath -Leaf), $Total, (@($Report | Where-Object Status -EQ 'Excluded')).Count)
$Counts | Format-Table -AutoSize | Out-String | Write-Host
if ($Eligible -gt 0)
{
    Write-Host ('Wired (reachable or tested) for {0} of {1} non-excluded operations ({2:P1}).' -f $Covered, $Eligible, ($Covered / $Eligible))
}

if ($OutputPath)
{
    $Report | Sort-Object Status, Path, Method | Export-Csv -LiteralPath $OutputPath -NoTypeInformation -Encoding UTF8
    Write-Host "Report written to $OutputPath"
}

if ($PassThru)
{
    $Report
}

if ($Strict -and (@($Report | Where-Object Status -EQ 'Unreachable')).Count -gt 0)
{
    Write-Error 'Non-excluded operations are unreachable from the module.'
    exit 1
}
