BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

InModuleScope $ProjectName {
    Describe 'Get-IMAlbum contributions' -Tag 'Unit', 'Get-IMAlbum' {
        BeforeAll {
            $AlbumId = '123e4567-e89b-42d3-a456-426614174000'
            $SecondAlbumId = '223e4567-e89b-42d3-a456-426614174001'
            $UserId = '323e4567-e89b-42d3-a456-426614174002'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiGetAlbumContributions {
                @(
                    [pscustomobject]@{ userId = $UserId; assetCount = 0 },
                    [pscustomobject]@{ userId = $UserId; assetCount = 4294967296 }
                )
            }
            Mock Invoke-ImmichApiGetAlbumInfo {}
            Mock Invoke-ImmichApiGetAllAlbums {}
        }

        It 'Returns contributor objects with zero and 64-bit counts using the selected session' {
            $Result = @(Get-IMAlbum -AlbumId $AlbumId -Contributions -Session $Session)
            $Result | Should -HaveCount 2
            $Result[0].GetType().Name | Should -Be 'AlbumContributionResponseDto'
            $Result[0].assetCount | Should -Be 0
            $Result[1].assetCount | Should -BeOfType ([long])
            $Result[1].assetCount | Should -Be 4294967296
            $Result[1].userId | Should -Be $UserId
            Should -Invoke Invoke-ImmichApiGetAlbumContributions -Times 1 -Exactly -ParameterFilter {
                $Id -eq $AlbumId -and $ImmichSession -eq $Session
            }
            Should -Invoke Invoke-ImmichApiGetAlbumInfo -Times 0 -Exactly
            Should -Invoke Invoke-ImmichApiGetAllAlbums -Times 0 -Exactly
        }

        It 'Accepts multiple album IDs from the value pipeline' {
            $AlbumId, $SecondAlbumId | Get-IMAlbum -Contributions | Out-Null
            Should -Invoke Invoke-ImmichApiGetAlbumContributions -Times 1 -Exactly -ParameterFilter {
                $Id -eq $AlbumId -and $null -eq $ImmichSession
            }
            Should -Invoke Invoke-ImmichApiGetAlbumContributions -Times 1 -Exactly -ParameterFilter {
                $Id -eq $SecondAlbumId
            }
        }

        It 'Accepts album objects by their Id property' {
            [pscustomobject]@{ id = $AlbumId } | Get-IMAlbum -Contributions | Out-Null
            Should -Invoke Invoke-ImmichApiGetAlbumContributions -Times 1 -Exactly -ParameterFilter { $Id -eq $AlbumId }
        }

        It 'Returns no objects when the album has no contributors' {
            Mock Invoke-ImmichApiGetAlbumContributions { @() }
            @(Get-IMAlbum -AlbumId $AlbumId -Contributions) | Should -HaveCount 0
        }

        It 'Rejects invalid IDs and incompatible album options before calling the API' {
            { Get-IMAlbum -AlbumId 'invalid' -Contributions } | Should -Throw
            { Get-IMAlbum -AlbumId $AlbumId -Contributions -IncludeAssets } | Should -Throw
            { Get-IMAlbum -AlbumId $AlbumId -Contributions -Name 'Album' } | Should -Throw
            Should -Invoke Invoke-ImmichApiGetAlbumContributions -Times 0 -Exactly
        }

        It 'Propagates album permission errors' {
            Mock Invoke-ImmichApiGetAlbumContributions { throw 'Album read permission denied' }
            { Get-IMAlbum -AlbumId $AlbumId -Contributions } | Should -Throw '*Album read permission denied*'
        }
    }

    Describe 'Get-IMAlbum contributions transport' -Tag 'Unit', 'Get-IMAlbum' {
        BeforeAll {
            $AlbumId = '123e4567-e89b-42d3-a456-426614174000'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock InvokeImmichRestMethod { @() }
        }

        It 'Uses the exact contribution route without a request body' {
            Get-IMAlbum -AlbumId $AlbumId -Contributions -Session $Session
            Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'get' -and $RelativePath -eq "/albums/$AlbumId/contributions" -and
                $null -eq $Body -and $ImmichSession -eq $Session
            }
        }
    }
}
