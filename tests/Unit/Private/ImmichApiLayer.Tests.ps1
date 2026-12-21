BeforeDiscovery {
    $RootItem = Get-Item $PSScriptRoot
    while ($RootItem.GetDirectories().Name -notcontains 'source')
    {
        $RootItem = $RootItem.Parent
    }
    $ProjectPath = $RootItem.FullName
    $ProjectName = (Get-ChildItem $ProjectPath\*\*.psd1 | Where-Object {
            ($_.Directory.Name -eq 'source') -and
            $(try
                {
                    Test-ModuleManifest $_.FullName -ErrorAction Stop
                }
                catch
                {
                    $false
                })
        }
    ).BaseName

    Import-Module $ProjectName -Force
}

Describe 'OpenAPI nullable schema generation' -Tag 'Unit', 'ImmichApiLayer' {
    BeforeAll {
        $Generator = Join-Path $PSScriptRoot '..\..\..\tools\New-ImmichApiLayer.ps1'
    }
    BeforeEach {
        $Fixture = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $FixtureSource = Join-Path $Fixture 'source'
        New-Item -ItemType Directory -Force -Path $FixtureSource, (Join-Path $Fixture 'tests\Unit\Private') | Out-Null
        $FixtureSpec = Join-Path $Fixture 'spec.json'
        $Schema = @{
            paths = @{}
            components = @{
                schemas = @{
                    NullableFixtureChild = @{ type = 'object'; properties = @{ label = @{ type = 'string' } } }
                    NullableFixtureFlag = @{ type = @('boolean', 'null') }
                    NullableFixture = @{
                        type = 'object'
                        properties = @{
                            flag = @{ type = @('null', 'boolean') }
                            count = @{ type = @('integer', 'null') }
                            large = @{ type = @('integer', 'null'); format = 'int64' }
                            ratio = @{ type = @('number', 'null') }
                            date = @{ type = @('string', 'null'); format = 'date-time' }
                            values = @{ type = @('array', 'null'); items = @{ type = @('integer', 'null') } }
                            tuples = @{ type = 'array'; items = @{ type = @('array', 'null'); items = @{ type = 'string' } } }
                            anyChild = @{ anyOf = @(@{ '$ref' = '#/components/schemas/NullableFixtureChild' }, @{ type = 'null' }) }
                            oneChild = @{ oneOf = @(@{ type = 'null' }, @{ '$ref' = '#/components/schemas/NullableFixtureChild' }) }
                            referencedFlag = @{ '$ref' = '#/components/schemas/NullableFixtureFlag' }
                        }
                    }
                }
            }
        }
    }

    It 'preserves scalar nulls, false and zero, nullable arrays and nullable reference unions' {
        $Schema | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $FixtureSpec
        & $Generator -SpecPath $FixtureSpec -SourcePath $FixtureSource
        $Classes = Get-Content -LiteralPath (Join-Path $FixtureSource 'classes\dto\ImmichDto.class.ps1') -Raw
        $Exercise = @'
$Empty = [NullableFixture]::new([pscustomobject]@{
    flag = $null; count = $null; large = $null; ratio = $null; date = $null; values = $null
    anyChild = $null; oneChild = $null; referencedFlag = $null; tuples = $null
})
$Filled = [NullableFixture]::new([pscustomobject]@{
    flag = $false; count = 0; large = 4294967296; ratio = 0.0; date = '2024-01-02T03:04:05Z'
    values = @(1, $null, 0); anyChild = @{ label = 'any' }; oneChild = @{ label = 'one' }; referencedFlag = $false
    tuples = @(@('stack', '2'), $null, @('other', '3'))
})
@{ Empty = $Empty; Filled = $Filled }
'@
        $Result = & ([scriptblock]::Create($Classes + [Environment]::NewLine + $Exercise))
        foreach ($Property in 'flag', 'count', 'large', 'ratio', 'date', 'values', 'tuples', 'anyChild', 'oneChild', 'referencedFlag')
        {
            $Result.Empty.$Property | Should -BeNullOrEmpty -Because "$Property is nullable"
        }
        $Result.Filled.flag | Should -BeFalse
        $Result.Filled.count | Should -Be 0
        $Result.Filled.large | Should -Be 4294967296
        $Result.Filled.ratio | Should -Be 0
        $Result.Filled.date | Should -BeOfType ([datetime])
        $Result.Filled.values.Count | Should -Be 3
        $Result.Filled.values[1] | Should -BeNullOrEmpty
        $Result.Filled.values[2] | Should -Be 0
        $Result.Filled.tuples.Count | Should -Be 3
        $Result.Filled.tuples[0].Count | Should -Be 2
        $Result.Filled.tuples[0][0] | Should -Be 'stack'
        $Result.Filled.tuples[1] | Should -BeNullOrEmpty
        $Result.Filled.tuples[2][1] | Should -Be '3'
        $Result.Filled.anyChild.GetType().Name | Should -Be 'NullableFixtureChild'
        $Result.Filled.oneChild.GetType().Name | Should -Be 'NullableFixtureChild'
        $Result.Filled.oneChild.label | Should -Be 'one'
        $Result.Filled.referencedFlag | Should -BeFalse
    }

    It 'rejects unsupported mixed unions instead of dropping a field' -TestCases @(
        @{ Unsupported = @{ type = @('string', 'integer', 'null') } }
        @{ Unsupported = @{ anyOf = @(@{ type = 'integer' }, @{ type = 'string' }) } }
        @{ Unsupported = @{ oneOf = @(@{ type = 'null' }, @{ type = 'integer' }, @{ type = 'boolean' }) } }
    ) {
        param($Unsupported)
        $Schema.components.schemas.NullableFixture.properties.flag = $Unsupported
        $Schema | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $FixtureSpec
        { & $Generator -SpecPath $FixtureSpec -SourcePath $FixtureSource } | Should -Throw '*union*'
        Test-Path -LiteralPath (Join-Path $FixtureSource 'classes\dto\ImmichDto.class.ps1') | Should -BeFalse
    }
}

InModuleScope $ProjectName {
    BeforeDiscovery {
        $RootItem = Get-Item $PSScriptRoot
        while ($RootItem.GetDirectories().Name -notcontains 'source')
        {
            $RootItem = $RootItem.Parent
        }
        $script:GeneratorPath = Join-Path $RootItem.FullName 'tools\New-ImmichApiLayer.ps1'
    }

    Describe 'Generated API layer' -Tag 'Unit', 'ImmichApiLayer' {
        It 'Should match the committed generated output' {
            $Output = & pwsh -NoProfile -File $script:GeneratorPath -Check 2>&1
            $LASTEXITCODE | Should -Be 0 -Because ($Output | Out-String)
        }

        Context 'When calling a generated GET route with an array query' {
            BeforeAll {
                Mock -CommandName InvokeImmichRestMethod -MockWith { }
            }
            It 'Should send the route and the array as a query parameter' {
                Invoke-ImmichApiGetQueueJobs -Name 'backgroundTask' -Status 'active', 'failed'
                Should -Invoke -CommandName InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Get' -and
                    $RelativePath -eq '/queues/backgroundTask/jobs' -and
                    ($QueryParameters['status'] -join ',') -eq 'active,failed'
                }
            }
            It 'Should omit the query when no optional parameter is supplied' {
                Invoke-ImmichApiGetQueueJobs -Name 'backgroundTask'
                Should -Invoke -CommandName InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $null -eq $QueryParameters
                }
            }
        }

        Context 'When calling a generated POST route that returns octet-stream' {
            BeforeAll {
                Mock -CommandName InvokeImmichRestMethod -MockWith { }
            }
            It 'Should pass the output path through to the request' {
                Invoke-ImmichApiDownloadArchive -Body @{ assetIds = @() } -OutFilePath 'archive.zip'
                Should -Invoke -CommandName InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Post' -and "$OutFilePath" -like '*archive.zip'
                }
            }
            It 'Should not set an output path when none is supplied' {
                Invoke-ImmichApiDownloadArchive -Body @{ assetIds = @() }
                Should -Invoke -CommandName InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    -not $OutFilePath
                }
            }
        }

        Context 'When calling a generated multipart route' {
            BeforeAll {
                Mock -CommandName Invoke-MultipartHttpUpload -MockWith { '{}' }
            }
            It 'Should send query, header and extra file parts to the upload helper' {
                $Sidecar = New-Item -Path (Join-Path $TestDrive 'sidecar.xmp') -ItemType File
                Invoke-ImmichApiUploadAsset -Key 'k1' -XImmichChecksum 'abc' -FileInfo $Sidecar -SidecarData $Sidecar | Out-Null
                Should -Invoke -CommandName Invoke-MultipartHttpUpload -Times 1 -Exactly -ParameterFilter {
                    $RelativePath -eq '/assets' -and
                    $FileFieldName -eq 'assetData' -and
                    $QueryParameters['key'] -eq 'k1' -and
                    $Headers['x-immich-checksum'] -eq 'abc' -and
                    $AdditionalFiles.ContainsKey('sidecarData')
                }
            }
        }

        Context 'When calling resumable upload routes' {
            BeforeAll {
                Mock -CommandName InvokeImmichRestMethod -MockWith { }
            }
            It 'forwards OPTIONS without authentication' {
                Invoke-ImmichApiGetUploadOptions
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Options' -and $RelativePath -eq '/uploads' -and $NoAuth
                }
            }
            It 'forwards binary bytes and structured upload headers without string conversion' {
                Invoke-ImmichApiStartUpload -ReprDigest 'sha=:abc=:' -XImmichAssetData 'original-file-name="photo.jpg"' `
                    -UploadComplete '?0' -UploadLength 4294967296 -RawBody ([byte[]]@(0, 128, 255))
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Post' -and $RelativePath -eq '/uploads' -and
                    $ContentType -eq 'application/octet-stream' -and $RawBody -is [byte[]] -and
                    ($RawBody -join ',') -eq '0,128,255' -and $Headers['upload-complete'] -eq '?0' -and
                    $Headers['upload-length'] -ceq '4294967296' -and $Headers['repr-digest'] -eq 'sha=:abc=:'
                }
            }
            It 'preserves a zero offset and explicit empty binary PATCH body' {
                Invoke-ImmichApiResumeUpload -Id 'upload/id' -UploadComplete '?1' -UploadOffset 0 -RawBody ([byte[]]@())
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Patch' -and $RelativePath -eq '/uploads/upload%2Fid' -and
                    $ContentType -eq 'application/partial-upload' -and $Headers['upload-offset'] -ceq '0' -and
                    $RawBody -is [byte[]] -and $RawBody.Length -eq 0
                }
            }
            It 'supports upload offsets larger than Int32' {
                Invoke-ImmichApiResumeUpload -Id 'upload' -UploadComplete '?0' -UploadOffset 4294967296
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Headers['upload-offset'] -ceq '4294967296'
                }
            }
            It 'does not forward an omitted optional upload body' {
                Invoke-ImmichApiStartUpload -ReprDigest 'sha=:abc=:' -XImmichAssetData 'original-file-name="photo.jpg"'
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $null -eq $RawBody
                }
            }
            It 'forwards the binary XML sidecar using PUT and its declared media type' {
                Invoke-ImmichApiUploadSidecar -Id 'upload' -RawBody ([byte[]]@(60, 120, 47, 62))
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $Method -eq 'Put' -and $RelativePath -eq '/uploads/upload/sidecar' -and
                    $ContentType -eq 'application/xml' -and $RawBody -is [byte[]]
                }
            }
            It 'allows an explicitly empty required binary sidecar body' {
                Invoke-ImmichApiUploadSidecar -Id 'upload' -RawBody ([byte[]]@())
                Should -Invoke InvokeImmichRestMethod -Times 1 -Exactly -ParameterFilter {
                    $ContentType -eq 'application/xml' -and $RawBody -is [byte[]] -and $RawBody.Length -eq 0
                }
            }
        }

        Context 'When constructing a generated DTO from a response object' {
            It 'preserves an omitted optional step flag without fabricating false' {
                [PluginTemplateStepResponseDto]::new().enabled | Should -BeNullOrEmpty
                [PluginTemplateStepResponseDto]::new([pscustomobject]@{ method = 'sample'; config = $null }).enabled |
                    Should -BeNullOrEmpty
            }
            It 'preserves an explicitly supplied optional step flag' -TestCases @(
                @{ Enabled = $false }
                @{ Enabled = $true }
            ) {
                param($Enabled)
                $Dto = [PluginTemplateStepResponseDto]::new([pscustomobject]@{ enabled = $Enabled })
                $Dto.enabled | Should -BeOfType ([bool])
                $Dto.enabled | Should -Be $Enabled
            }
            It 'keeps optional notification read dates null when omitted or null while typing present dates' {
                [NotificationDto]::new().readAt | Should -BeNullOrEmpty
                [NotificationDto]::new([pscustomobject]@{ title = 'Unread' }).readAt | Should -BeNullOrEmpty
                [NotificationDto]::new([pscustomobject]@{ readAt = $null }).readAt | Should -BeNullOrEmpty
                $Dto = [NotificationDto]::new([pscustomobject]@{ readAt = '2024-01-02T03:04:05Z' })
                $Dto.readAt | Should -BeOfType ([datetime])
                $Dto.readAt | Should -Be ([datetime]'2024-01-02T03:04:05Z')
                { $Dto.readAt = 'not-a-date' } | Should -Throw
            }
            It 'preserves zero for an optional integer rather than confusing it with absence' {
                [AssetMediaCreateDto]::new([pscustomobject]@{}).duration | Should -BeNullOrEmpty
                $Dto = [AssetMediaCreateDto]::new([pscustomobject]@{ duration = 0 })
                $Dto.duration | Should -Be 0
                $Dto.duration | Should -BeOfType ([long])
            }
            It 'maps bounded OpenAPI integers larger than Int32 without an int64 format' {
                [TagBulkAssetsResponseDto]::new([pscustomobject]@{ count = 4294967296 }).count | Should -Be 4294967296
            }
            It 'preserves nullable nested stack tuples without flattening their array structure' {
                $Dto = [TimeBucketAssetResponseDto]::new([pscustomobject]@{
                        stack = @(@('first', '2'), $null, @('second', '3'))
                    })
                $Dto.stack.Count | Should -Be 3
                $Dto.stack[0].Count | Should -Be 2
                $Dto.stack[0][0] | Should -Be 'first'
                $Dto.stack[1] | Should -BeNullOrEmpty
                $Dto.stack[2][1] | Should -Be '3'
            }
            It 'preserves nullable numeric and date values without converting null to zero or DateTime.MinValue' {
                $Dto = [ExifResponseDto]::new([pscustomobject]@{
                        rating = $null; latitude = $null; fileSizeInByte = $null; dateTimeOriginal = $null
                    })
                $Dto.rating | Should -BeNullOrEmpty
                $Dto.latitude | Should -BeNullOrEmpty
                $Dto.fileSizeInByte | Should -BeNullOrEmpty
                $Dto.dateTimeOriginal | Should -BeNullOrEmpty
                $Values = [ExifResponseDto]::new([pscustomobject]@{
                        rating = 0; latitude = 0.0; fileSizeInByte = 4294967296; dateTimeOriginal = '2024-01-02T03:04:05Z'
                    })
                $Values.rating | Should -Be 0
                $Values.latitude | Should -Be 0
                $Values.fileSizeInByte | Should -Be 4294967296
                $Values.dateTimeOriginal | Should -BeOfType ([datetime])
            }
            It 'maps nullable anyOf references to their generated class while preserving null' {
                [AssetResponseDto]::new([pscustomobject]@{ stack = $null }).stack | Should -BeNullOrEmpty
                $Dto = [AssetResponseDto]::new([pscustomobject]@{ stack = [pscustomobject]@{ id = 'stack'; assetCount = 2 } })
                $Dto.stack | Should -BeOfType ([AssetStackResponseDto])
                $Dto.stack.id | Should -Be 'stack'
            }
            It 'preserves hyphenated upload metadata wire names' {
                $Dto = [UploadAssetData]::new([pscustomobject]@{
                        'original-file-name' = 'photo.jpg'; 'is-favorite' = $true; 'file-created-at' = '2024-01-02T03:04:05Z'
                    })
                $Dto.'original-file-name' | Should -Be 'photo.jpg'
                $Dto.'is-favorite' | Should -BeTrue
                $Dto.'file-created-at' | Should -BeOfType ([datetime])
            }
            It 'Should map properties and convert date values' {
                $Dto = [UserResponseDto]::new([pscustomobject]@{ id = 'u1'; name = 'Test'; profileChangedAt = '2024-01-02T03:04:05Z' })
                $Dto.id | Should -Be 'u1'
                $Dto.name | Should -Be 'Test'
                $Dto.profileChangedAt | Should -BeOfType ([datetime])
            }
            It 'Should preserve an unconstrained WebAuthn response including nested values' {
                $Response = [pscustomobject]@{
                    id = 'credential'
                    response = [pscustomobject]@{ clientDataJSON = 'encoded'; transports = @('usb', 'nfc') }
                }
                $Dto = [PasskeyRegistrationFinishDto]::new([pscustomobject]@{ name = 'Key'; response = $Response })
                [object]::ReferenceEquals($Dto.response, $Response) | Should -BeTrue
                $Dto.response.response.clientDataJSON | Should -Be 'encoded'
                $Dto.response.response.transports -join ',' | Should -Be 'usb,nfc'
            }
        }
    }

    Describe 'InvokeImmichRestMethod query and output handling' -Tag 'Unit', 'ImmichApiLayer' {
        BeforeAll {
            Mock -CommandName Invoke-RestMethod -MockWith {}
            $Session = [ImmichSession]::New('https://immich.domain.com', 'AccessToken', (ConvertTo-SecureString -String 'accesstoken' -AsPlainText -Force), $true, (New-Object -TypeName pscredential -ArgumentList 'username', (ConvertTo-SecureString -String 'password' -AsPlainText -Force)), (ConvertTo-SecureString -String 'jwt' -AsPlainText -Force), '1.1.1', (New-Guid).Guid)
        }
        It 'Should send array query values as bracketed keys' {
            InvokeImmichRestMethod -Method get -ImmichSession:$Session -RelativePath '/auth/login' -QueryParameters:@{ status = @('active', 'failed') }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -match 'status\[\]=active&status\[\]=failed$'
            }
        }
        It 'forwards raw upload bytes unchanged to Invoke-RestMethod' {
            InvokeImmichRestMethod -Method patch -ImmichSession $Session -RelativePath '/auth/login' `
                -ContentType 'application/partial-upload' -RawBody ([byte[]]@(0, 128, 255))
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Method -eq 'patch' -and $ContentType -eq 'application/partial-upload' -and
                $Body -is [byte[]] -and ($Body -join ',') -eq '0,128,255'
            }
        }
        It 'forwards an explicitly empty byte array rather than omitting the request body' {
            InvokeImmichRestMethod -Method post -ImmichSession $Session -RelativePath '/auth/login' `
                -ContentType 'application/octet-stream' -RawBody ([byte[]]@())
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Body -is [byte[]] -and $Body.Length -eq 0
            }
        }
        It 'rejects unencoded objects as a raw request body' {
            { InvokeImmichRestMethod -Method post -ImmichSession $Session -RelativePath '/auth/login' -RawBody @{ key = 'value' } } |
                Should -Throw '*serialized text or a byte array*'
            Should -Invoke Invoke-RestMethod -Times 0 -Exactly
        }
        It 'Should send a single array query value with a bracketed key' {
            InvokeImmichRestMethod -Method get -ImmichSession:$Session -RelativePath '/auth/login' -QueryParameters:@{ status = @('waiting') }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -match 'status\[\]=waiting$'
            }
        }
        It 'encodes scalar keys and values without allowing extra parameters or fragments' {
            InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' -QueryParameters @{
                'name&key' = 'a&admin=true#fragment +/%'
            }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -eq 'https://immich.domain.com/api/auth/login?name%26key=a%26admin%3Dtrue%23fragment%20%2B%2F%25'
            }
        }
        It 'encodes every array value while preserving bracketed array keys' {
            InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' -QueryParameters @{
                'tag&name' = @('a&b=c', 'x#y +%')
            }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -eq 'https://immich.domain.com/api/auth/login?tag%26name[]=a%26b%3Dc&tag%26name[]=x%23y%20%2B%25'
            }
        }
        It 'preserves empty strings and lowercase boolean query values' {
            InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' -QueryParameters @{
                empty = ''; enabled = $false; switched = [switch]$true
            }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -match '[?&]empty=(&|$)' -and $Uri -match '[?&]enabled=false(&|$)' -and
                $Uri -match '[?&]switched=true(&|$)'
            }
        }
        It 'does not expose headers, bodies, query secrets or raw JSON in debug messages' {
            $DebugPreference = 'Continue'
            $DebugOutput = InvokeImmichRestMethod -Method post -ImmichSession $Session -RelativePath '/auth/login' -NoAuth `
                -Headers @{ Authorization = 'synthetic-bearer-secret' } -Body @{ password = 'synthetic-password' } `
                -RawBody '{"password":"synthetic-raw-secret"}' -QueryParameters @{ key = 'synthetic-query-secret' } 5>&1
            @($DebugOutput | Where-Object { $_ -is [System.Management.Automation.DebugRecord] }).Count | Should -BeGreaterThan 0
            ($DebugOutput | Out-String) | Should -Not -Match 'synthetic-|password|Authorization'
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Headers.Authorization -eq 'synthetic-bearer-secret' -and
                $Body -eq '{"password":"synthetic-raw-secret"}' -and $Uri -match 'key=synthetic-query-secret'
            }
        }
        It 'does not expose the decrypted API key in debug messages' {
            $DebugPreference = 'Continue'
            $DebugOutput = InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' 5>&1
            @($DebugOutput | Where-Object { $_ -is [System.Management.Automation.DebugRecord] }).Count | Should -BeGreaterThan 0
            ($DebugOutput | Out-String) | Should -Not -Match 'accesstoken|X-API-Key'
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Headers.'X-API-Key' -eq 'accesstoken'
            }
        }
        It 'does not expose a credential JWT or login password in debug messages' {
            $DebugPreference = 'Continue'
            $CredentialSession = [ImmichSession]::New('https://immich.domain.com', 'Credential', $null, $true, $null, (ConvertTo-SecureString 'synthetic-jwt' -AsPlainText -Force), '3.4.0', (New-Guid).Guid)
            $DebugOutput = InvokeImmichRestMethod -Method post -ImmichSession $CredentialSession -RelativePath '/auth/login' `
                -Body @{ password = 'synthetic-password' } 5>&1
            @($DebugOutput | Where-Object { $_ -is [System.Management.Automation.DebugRecord] }).Count | Should -BeGreaterThan 0
            ($DebugOutput | Out-String) | Should -Not -Match 'synthetic-|password|Authorization'
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Headers.Authorization -eq 'Bearer synthetic-jwt' -and
                ($Body | ConvertFrom-Json).password -eq 'synthetic-password'
            }
        }
        It 'formats numeric query values independently of the current culture' {
            $OriginalCulture = [Threading.Thread]::CurrentThread.CurrentCulture
            try
            {
                [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::GetCultureInfo('sv-SE')
                InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' -QueryParameters @{ value = 1.5 }
            }
            finally
            {
                [Threading.Thread]::CurrentThread.CurrentCulture = $OriginalCulture
            }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -eq 'https://immich.domain.com/api/auth/login?value=1.5'
            }
        }
        It 'serializes generated Int64 query values without truncation' {
            InvokeImmichRestMethod -Method get -ImmichSession $Session -RelativePath '/auth/login' -QueryParameters @{ minFileSize = [long]4294967296 }
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $Uri -eq 'https://immich.domain.com/api/auth/login?minFileSize=4294967296'
            }
        }
        It 'Should write a POST octet-stream response to the output path' {
            $OutFile = Join-Path $TestDrive 'out.zip'
            InvokeImmichRestMethod -Method post -ImmichSession:$Session -RelativePath '/auth/login' -Body:@{ assetIds = @() } -OutFilePath $OutFile
            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
                $OutFile -like '*out.zip'
            }
        }
    }
}
