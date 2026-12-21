BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

InModuleScope $ProjectName {
    Describe 'Set-IMAsset' -Tag 'Unit', 'Set-IMAsset' {
        BeforeAll {
            $FirstId = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $SecondId = 'cde7ceba-f301-4e9e-87a2-163937a2a3db'
            $ParentId = 'dde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiUpdateAssets {}
            Mock Invoke-ImmichApiUpdateAsset {}
            Mock Invoke-ImmichApiTagAssets {}
            Mock Invoke-ImmichApiUntagAssets {}
            Mock Invoke-ImmichApiAddMemoryAssets {}
            Mock Invoke-ImmichApiRemoveMemoryAssets {}
        }
        It 'Batches pipeline asset IDs when adding a tag and forwards the selected session' {
            @([pscustomobject]@{ Id = $FirstId }, [pscustomobject]@{ Id = $SecondId }) |
                Set-IMAsset -AddTag $ParentId -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiTagAssets -Times 1 -Exactly -ParameterFilter {
                $Id -eq $ParentId -and $Body.Count -eq 1 -and
                ($Body.ids -join ',') -eq "$FirstId,$SecondId" -and $ImmichSession -eq $Session
            }
        }
        It 'Sends each asset ID when removing tags through the single-asset parameter set' {
            Set-IMAsset -Id $FirstId, $SecondId -Description 'caption' -RemoveTag $ParentId -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiUntagAssets -Times 2 -Exactly -ParameterFilter {
                $Id -eq $ParentId -and $Body.Count -eq 1 -and $Body.ids.Count -eq 1 -and
                $Body.ids[0] -in @($FirstId, $SecondId) -and $ImmichSession -eq $Session
            }
        }
        It 'Sends the complete asset ID array when adding a memory association' {
            Set-IMAsset -Id $FirstId, $SecondId -AddToMemory $ParentId -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiAddMemoryAssets -Times 1 -Exactly -ParameterFilter {
                $Id -eq $ParentId -and $Body.Count -eq 1 -and
                ($Body.ids -join ',') -eq "$FirstId,$SecondId" -and $ImmichSession -eq $Session
            }
        }
        It 'Batches pipeline asset IDs when removing a memory association' {
            $FirstId, $SecondId | Set-IMAsset -RemoveFromMemory $ParentId -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiRemoveMemoryAssets -Times 1 -Exactly -ParameterFilter {
                $Id -eq $ParentId -and $Body.Count -eq 1 -and
                ($Body.ids -join ',') -eq "$FirstId,$SecondId" -and $ImmichSession -eq $Session
            }
        }
    }

    Describe 'Set-IMMemory' -Tag 'Unit', 'Set-IMMemory' {
        BeforeAll {
            $MemoryId = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            $AnchorTime = [datetime]'2026-01-02T03:04:05Z'
            $SeenTime = [datetime]'2026-02-03T04:05:06Z'
            Mock Invoke-ImmichApiUpdateMemory {}
        }
        It 'Forwards explicit false and both timestamps from a pipeline object' {
            [pscustomobject]@{ Id = $MemoryId } |
                Set-IMMemory -IsSaved:$false -MemoryAt $AnchorTime -SeenAt $SeenTime -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiUpdateMemory -Times 1 -Exactly -ParameterFilter {
                $Id -eq $MemoryId -and $Body.Count -eq 3 -and $Body.ContainsKey('isSaved') -and
                $Body.isSaved -eq $false -and $Body.memoryAt -eq $AnchorTime -and $Body.seenAt -eq $SeenTime -and
                $ImmichSession -eq $Session
            }
        }
        It 'Omits timestamps that the caller did not supply' {
            Set-IMMemory -Id $MemoryId -IsSaved:$false -Confirm:$false
            Should -Invoke Invoke-ImmichApiUpdateMemory -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 1 -and $Body.ContainsKey('isSaved') -and $Body.isSaved -eq $false
            }
        }
    }

    Describe 'Remove-IMUser' -Tag 'Unit', 'Remove-IMUser' {
        BeforeAll {
            $UserId = 'bde7ceba-f301-4e9e-87a2-163937a2a3db'
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiDeleteUserAdmin {}
        }
        It 'Omits force when it was not supplied' {
            Remove-IMUser -Id $UserId -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiDeleteUserAdmin -Times 1 -Exactly -ParameterFilter {
                $Id -eq $UserId -and $Body.Count -eq 0 -and $ImmichSession -eq $Session
            }
        }
        It 'Preserves an explicitly false force value from pipeline input' {
            [pscustomobject]@{ Id = $UserId } | Remove-IMUser -Force:$false -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiDeleteUserAdmin -Times 1 -Exactly -ParameterFilter {
                $Id -eq $UserId -and $Body.Count -eq 1 -and $Body.ContainsKey('force') -and
                $Body.force -eq $false -and $ImmichSession -eq $Session
            }
        }
        It 'Sends explicit true only when force was requested' {
            Remove-IMUser -Id $UserId -Force -Confirm:$false
            Should -Invoke Invoke-ImmichApiDeleteUserAdmin -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 1 -and $Body.force -eq $true
            }
        }
    }
}
