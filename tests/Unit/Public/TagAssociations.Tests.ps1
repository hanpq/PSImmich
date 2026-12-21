BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

InModuleScope $ProjectName {
    Describe 'Get-IMTag' -Tag 'Unit', 'Get-IMTag' {
        BeforeAll {
            $Id = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $OtherId = 'cde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiQueryTagsForAssets {
                [pscustomobject]@{ tagId = 'dde7ceba-f301-4e9e-87a2-163937a2a3db'; assetIds = $Body.assetIds }
            }
        }
        It 'Queries tags for multiple assets without flattening the associations' {
            $Result = Get-IMTag -AssetId $Id, $OtherId -Session $Session
            $Result.assetIds | Should -HaveCount 2
            Should -Invoke Invoke-ImmichApiQueryTagsForAssets -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 1 -and ($Body.assetIds -join ',') -eq "$Id,$OtherId" -and $ImmichSession -eq $Session
            }
        }
        It 'Aggregates pipeline properties in one search' {
            @([pscustomobject]@{ AssetId = $Id }, [pscustomobject]@{ AssetId = $OtherId }) | Get-IMTag -Session $Session
            Should -Invoke Invoke-ImmichApiQueryTagsForAssets -Times 1 -Exactly -ParameterFilter { $Body.assetIds.Count -eq 2 }
        }
        It 'Rejects an invalid asset ID or too many IDs' {
            { Get-IMTag -AssetId 'invalid' } | Should -Throw
            { Get-IMTag -AssetId (@($Id) * 10001) } | Should -Throw
            Should -Invoke Invoke-ImmichApiQueryTagsForAssets -Times 0
        }
        It 'Enforces the search limit across pipeline input' {
            { @([pscustomobject]@{ AssetId = (@($Id) * 10000) }, [pscustomobject]@{ AssetId = $OtherId }) | Get-IMTag } | Should -Throw '*at most 10000*'
            Should -Invoke Invoke-ImmichApiQueryTagsForAssets -Times 0
        }
        It 'Returns no associations for an empty server result' {
            Mock Invoke-ImmichApiQueryTagsForAssets { @() }
            @(Get-IMTag -AssetId $Id).Count | Should -Be 0
        }
    }

    Describe 'Remove-IMTag' -Tag 'Unit', 'Remove-IMTag' {
        BeforeAll {
            $Id = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $OtherId = 'cde7ceba-f301-4e9e-87a2-163937a2a3db'
            $AssetId = 'dde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiDeleteTag {}
            Mock Invoke-ImmichApiBulkUntagAssets { [pscustomobject]@{ count = 0 } }
        }
        It 'Removes only specified associations and preserves a zero affected count' {
            $Result = Remove-IMTag -Id $Id, $OtherId -AssetId $AssetId -Session $Session -Confirm:$false
            $Result.count | Should -Be 0
            Should -Invoke Invoke-ImmichApiBulkUntagAssets -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 2 -and ($Body.tagIds -join ',') -eq "$Id,$OtherId" -and
                $Body.assetIds.Count -eq 1 -and $Body.assetIds[0] -eq $AssetId -and $ImmichSession -eq $Session
            }
            Should -Invoke Invoke-ImmichApiDeleteTag -Times 0
        }
        It 'Handles tag IDs from pipeline properties without deleting tags' {
            [pscustomobject]@{ Id = $Id } | Remove-IMTag -AssetId $AssetId -Confirm:$false
            Should -Invoke Invoke-ImmichApiBulkUntagAssets -Times 1 -Exactly -ParameterFilter { $Body.tagIds[0] -eq $Id }
            Should -Invoke Invoke-ImmichApiDeleteTag -Times 0
        }
        It 'Honors WhatIf for association removal' {
            Remove-IMTag -Id $Id -AssetId $AssetId -WhatIf
            Should -Invoke Invoke-ImmichApiBulkUntagAssets -Times 0
            Should -Invoke Invoke-ImmichApiDeleteTag -Times 0
        }
        It 'Propagates association removal failures' {
            Mock Invoke-ImmichApiBulkUntagAssets { throw 'Unable to untag assets' }
            { Remove-IMTag -Id $Id -AssetId $AssetId -Confirm:$false } | Should -Throw '*Unable to untag assets*'
            Should -Invoke Invoke-ImmichApiDeleteTag -Times 0
        }
    }

    Describe 'New-IMTag' -Tag 'Unit', 'New-IMTag' {
        BeforeAll {
            $Id = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            Mock Invoke-ImmichApiCreateTag {}
        }
        It 'Creates a nested tag with the specified color' {
            New-IMTag -Name 'Vacation' -ParentId $Id -Color '#aabbcc'
            Should -Invoke Invoke-ImmichApiCreateTag -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 3 -and $Body.name -eq 'Vacation' -and $Body.parentId -eq $Id -and $Body.color -eq '#aabbcc'
            }
        }
        It 'Omits unspecified color and parent values' {
            New-IMTag -Name 'Vacation'
            Should -Invoke Invoke-ImmichApiCreateTag -Times 1 -Exactly -ParameterFilter { $Body.Count -eq 1 }
        }
        It 'Rejects slash-separated names and invalid colors' {
            { New-IMTag -Name 'Parent/Child' } | Should -Throw
            { New-IMTag -Name 'Child' -Color 'invalid' } | Should -Throw
            Should -Invoke Invoke-ImmichApiCreateTag -Times 0
        }
    }

    Describe 'Set-IMTag' -Tag 'Unit', 'Set-IMTag' {
        BeforeAll {
            $Id = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiUpdateTag {}
        }
        It 'Renames a tag while clearing its color through explicit null' {
            Set-IMTag -Id $Id -NewName 'Vacation' -ClearColor -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiUpdateTag -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 2 -and $Body.name -eq 'Vacation' -and $Body.ContainsKey('color') -and
                $null -eq $Body.color -and $ImmichSession -eq $Session
            }
        }
        It 'Omits color when only renaming and supports pipeline values' {
            $Id | Set-IMTag -NewName 'Vacation' -Confirm:$false
            Should -Invoke Invoke-ImmichApiUpdateTag -Times 1 -Exactly -ParameterFilter { $Body.Count -eq 1 -and $Body.name -eq 'Vacation' }
        }
        It 'Rejects conflicting color changes and a false clear switch' {
            { Set-IMTag -Id $Id -Color '#fff' -ClearColor } | Should -Throw '*cannot be specified together*'
            { Set-IMTag -Id $Id -ClearColor:$false } | Should -Throw
            Should -Invoke Invoke-ImmichApiUpdateTag -Times 0
        }
        It 'Does not update under WhatIf' {
            Set-IMTag -Id $Id -ClearColor -WhatIf
            Should -Invoke Invoke-ImmichApiUpdateTag -Times 0
        }
    }
}
