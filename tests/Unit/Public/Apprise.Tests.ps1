BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

InModuleScope $ProjectName {
    Describe 'Get-IMAppriseTag' -Tag 'Unit', 'Get-IMAppriseTag' {
        It 'Preserves availability and empty tags, forwarding the selected session' {
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiGetAppriseTags { [pscustomobject]@{ enabled = $false; tags = @() } }
            $Result = Get-IMAppriseTag -Session $Session
            $Result.enabled | Should -BeFalse
            $Result.tags.Count | Should -Be 0
            Should -Invoke Invoke-ImmichApiGetAppriseTags -Times 1 -Exactly -ParameterFilter { $ImmichSession -eq $Session }
        }
        It 'Propagates notification permission errors' {
            Mock Invoke-ImmichApiGetAppriseTags { throw 'Notification permission denied' }
            { Get-IMAppriseTag } | Should -Throw '*Notification permission denied*'
        }
        It 'Uses the Apprise tag route' {
            Mock InvokeImmichRestMethod {}
            Get-IMAppriseTag
            Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'get' -and $RelativePath -eq '/notifications/apprise/tags'
            }
        }
    }

    Describe 'Send-IMTestMessage' -Tag 'Unit', 'Send-IMTestMessage' {
        BeforeAll {
            $Session = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject([ImmichSession])
            Mock Invoke-ImmichApiSendTestAppriseAdmin {}
        }
        It 'Sends all required Apprise fields, including explicit false and secure credentials' {
            $Password = ConvertTo-SecureString 'test-password' -AsPlainText -Force
            Send-IMTestMessage -AppriseUrl 'https://apprise.example' -ConfigId 'immich' -AppriseUsername 'test-user' -ApprisePassword $Password -Timeout 1 -Enabled:$false -Session $Session -Confirm:$false
            Should -Invoke Invoke-ImmichApiSendTestAppriseAdmin -Times 1 -Exactly -ParameterFilter {
                $Body.Count -eq 6 -and $Body.url -eq 'https://apprise.example' -and
                $Body.configId -eq 'immich' -and $Body.username -eq 'test-user' -and
                $Body.password -eq 'test-password' -and $Body.timeout -eq 1 -and
                $Body.enabled -eq $false -and $ImmichSession -eq $Session
            }
        }
        It 'Supplies required empty credential fields when not authenticated' {
            Send-IMTestMessage -AppriseUrl 'https://apprise.example' -Confirm:$false
            Should -Invoke Invoke-ImmichApiSendTestAppriseAdmin -Times 1 -Exactly -ParameterFilter {
                $Body.ContainsKey('password') -and $Body.password -ceq '' -and
                $Body.configId -ceq '' -and $Body.username -ceq '' -and $Body.timeout -eq 60 -and $Body.enabled -eq $true
            }
        }
        It 'Does not send an Apprise notification under WhatIf' {
            Send-IMTestMessage -AppriseUrl 'https://apprise.example' -WhatIf
            Should -Invoke Invoke-ImmichApiSendTestAppriseAdmin -Times 0
        }
        It 'Rejects out-of-range timeouts before sending' {
            { Send-IMTestMessage -AppriseUrl 'https://apprise.example' -Timeout 0 } | Should -Throw
            { Send-IMTestMessage -AppriseUrl 'https://apprise.example' -Timeout 301 } | Should -Throw
            Should -Invoke Invoke-ImmichApiSendTestAppriseAdmin -Times 0
        }
        It 'Propagates a failed Apprise test' {
            Mock Invoke-ImmichApiSendTestAppriseAdmin { throw 'Apprise unavailable' }
            { Send-IMTestMessage -AppriseUrl 'https://apprise.example' -Confirm:$false } | Should -Throw '*Apprise unavailable*'
        }
    }
}
