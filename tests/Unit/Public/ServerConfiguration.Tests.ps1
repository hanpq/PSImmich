BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

InModuleScope $ProjectName {
    Describe 'Get-IMServer' -Tag 'Unit', 'Get-IMServer' {
        BeforeAll {
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock InvokeImmichRestMethod {}
        }
        It 'Retrieves configuration field sources without changing values' {
            Mock Invoke-ImmichApiGetAdminConfigFields {
                [pscustomobject]@{
                    key = 'ffmpeg.crf'; value = 0; isEditable = $false
                    sources = @([pscustomobject]@{ source = 'env'; value = 0 })
                }
            }
            $Result = Get-IMServer -ConfigurationFields -Session $Session
            $Result.value | Should -Be 0
            $Result.isEditable | Should -BeFalse
            $Result.sources[0].source | Should -Be 'env'
            Should -Invoke Invoke-ImmichApiGetAdminConfigFields -Times 1 -Exactly -ParameterFilter {
                $ImmichSession -eq $Session
            }
        }
        It 'Renders a template through the admin preview endpoint' {
            Mock Invoke-ImmichApiPreviewStorageTemplate { [pscustomobject]@{ preview = '2026/image.jpg' } }
            $Result = Get-IMServer -StorageTemplate '{{y}}/{{filename}}' -Session $Session
            $Result.preview | Should -Be '2026/image.jpg'
            Should -Invoke Invoke-ImmichApiPreviewStorageTemplate -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 1 -and $Body.template -eq '{{y}}/{{filename}}' -and $ImmichSession -eq $Session
            }
        }
        It 'Uses the replacement storage-template options endpoint and preserves presets' {
            Mock Invoke-ImmichApiGetAdminStorageTemplateOptions {
                [pscustomobject]@{ presets = @([pscustomobject]@{ template = '{{y}}'; preview = '2026' }); dayOptions = @('dd') }
            }
            $Result = Get-IMServer -StorageTemplateOptions -Session $Session
            $Result.presets[0].template | Should -Be '{{y}}'
            Should -Invoke Invoke-ImmichApiGetAdminStorageTemplateOptions -Times 1 -Exactly -ParameterFilter {
                $ImmichSession -eq $Session
            }
        }
        It 'Forwards new configuration calls with exact routes and methods' {
            Get-IMServer -ConfigurationFields
            Get-IMServer -StorageTemplate '{{y}}'
            Get-IMServer -StorageTemplateOptions
            Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'get' -and $RelativePath -eq '/admin/config/fields'
            }
            Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'post' -and $RelativePath -eq '/admin/config/storage-template/preview' -and $Body.template -eq '{{y}}'
            }
            Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'get' -and $RelativePath -eq '/admin/config/storage-template'
            }
        }
        It 'Propagates configuration permission errors' {
            Mock Invoke-ImmichApiGetAdminConfigFields { throw 'Configuration permission denied' }
            { Get-IMServer -ConfigurationFields } | Should -Throw '*Configuration permission denied*'
        }
    }
}
