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

# Intentionally excluded:
# - Get-IMSharedLink | Remove-IMSharedLink: would delete every pre-existing shared link on the shared server.
# - Get-IMSharedLink -Me: returns links of the current user only; the server-wide list is already covered by the list test.
Describe 'SharedLink' -Tag 'Integration' {
    # Never publish pre-existing assets or albums.
    BeforeAll {
        $script:CreatedLinkIds = [System.Collections.Generic.List[string]]::new()
        $script:CreatedAlbumIds = [System.Collections.Generic.List[string]]::new()
        $script:CreatedAssetIds = [System.Collections.Generic.List[string]]::new()
        $script:CreatedAssetFiles = [System.Collections.Generic.List[string]]::new()
        . (Join-Path $PSScriptRoot 'Support\New-TestDisposableAsset.ps1')
        Connect-Immich -BaseURL $env:PSIMMICHURI -AccessToken $env:PSIMMICHAPIKEY
        $script:AssetId1 = New-TestDisposableAsset -FixturePath (Join-Path $PSScriptRoot 'Immich.png') -CreatedAssetIds $script:CreatedAssetIds -CreatedFiles $script:CreatedAssetFiles
        $script:AssetId2 = New-TestDisposableAsset -FixturePath (Join-Path $PSScriptRoot 'Immich.png') -CreatedAssetIds $script:CreatedAssetIds -CreatedFiles $script:CreatedAssetFiles
        $Album = New-IMAlbum -AlbumName "PSImmich-SharedLink-$([guid]::NewGuid().ToString('N'))" -AssetIds @($script:AssetId1, $script:AssetId2) -ErrorAction Stop
        $script:CreatedAlbumIds.Add($Album.id)
        $script:AlbumId = $Album.id
        $script:NewTestLink = {
            param(
                [string]$AssetId = $script:AssetId1,
                [string]$Description = "PSImmich-Test-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
            )
            $Link = New-IMSharedLink -AssetId $AssetId -Description $Description -ErrorAction Stop
            $script:CreatedLinkIds.Add($Link.id)
            $Link
        }
    }

    AfterAll {
        $CleanupErrors = [System.Collections.Generic.List[string]]::new()
        foreach ($Id in $script:CreatedLinkIds)
        {
            try { Remove-IMSharedLink -Id $Id -Confirm:$false -ErrorAction Stop }
            catch { $CleanupErrors.Add("Shared link '$Id': $($_.Exception.Message)") }
        }
        foreach ($Id in $script:CreatedAlbumIds)
        {
            try { Remove-IMAlbum -AlbumId $Id -Confirm:$false -ErrorAction Stop }
            catch { $CleanupErrors.Add("Album '$Id': $($_.Exception.Message)") }
        }
        foreach ($Id in $script:CreatedAssetIds)
        {
            try { Remove-IMAsset -Ids $Id -Force -Confirm:$false -ErrorAction Stop }
            catch { $CleanupErrors.Add("Asset '$Id': $($_.Exception.Message)") }
        }
        foreach ($Path in $script:CreatedAssetFiles)
        {
            try { Remove-Item -LiteralPath $Path -Force -ErrorAction Stop }
            catch { $CleanupErrors.Add("File '$Path': $($_.Exception.Message)") }
        }
        if ($CleanupErrors.Count -gt 0)
        {
            throw "Test cleanup failed: $($CleanupErrors -join '; ')"
        }
    }

    Context 'New-IMSharedLink' -Tag 'New-IMSharedLink' {
        It 'Should create an individual shared link for an asset' {
            $Link = & $script:NewTestLink
            $Link.type | Should -Be 'INDIVIDUAL'
            $Link.assets.id | Should -Contain $script:AssetId1
        }
        It 'Should create an album shared link' {
            $Link = New-IMSharedLink -AlbumId $script:AlbumId -Description 'PSImmich-Test-Album' -ErrorAction Stop
            $script:CreatedLinkIds.Add($Link.id)
            $Link.type | Should -Be 'ALBUM'
            $Result = Get-IMSharedLink -Id $Link.id
            $Result.album.id | Should -Be $script:AlbumId
        }
        It 'Should apply description, download, metadata and expiry settings' {
            $Link = New-IMSharedLink -AssetId $script:AssetId1 -Description 'PSImmich-Test-Settings' -AllowDownload -ShowMetadata -ExpiresAt ((Get-Date).AddDays(3)) -ErrorAction Stop
            $script:CreatedLinkIds.Add($Link.id)
            $Result = Get-IMSharedLink -Id $Link.id
            $Result.description | Should -Be 'PSImmich-Test-Settings'
            $Result.allowDownload | Should -BeTrue
            $Result.showMetadata | Should -BeTrue
            $Result.expiresAt | Should -Not -BeNullOrEmpty
        }
        It 'Should accept asset IDs from the pipeline' {
            $Link = $script:AssetId1 | New-IMSharedLink -Description 'PSImmich-Test-Piped' -ErrorAction Stop
            $script:CreatedLinkIds.Add($Link.id)
            $Link.type | Should -Be 'INDIVIDUAL'
        }
        It 'Should return a SharedLinkResponseDto object' {
            $Link = & $script:NewTestLink
            $Link.PSObject.TypeNames | Should -Contain 'SharedLinkResponseDto'
        }
        It 'Should throw for a non-existent asset ID' {
            { New-IMSharedLink -AssetId ([guid]::NewGuid().ToString()) } | Should -Throw
        }
        It 'Should throw for a non-existent album ID' {
            { New-IMSharedLink -AlbumId ([guid]::NewGuid().ToString()) } | Should -Throw
        }
    }

    Context 'Get-IMSharedLink' -Tag 'Get-IMSharedLink' {
        BeforeAll {
            $script:Link = & $script:NewTestLink
        }
        It 'Should list shared links including the test link' {
            $All = Get-IMSharedLink
            $All.id | Should -Contain $script:Link.id
        }
        It 'Should return a single shared link by ID' {
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result | Should -HaveCount 1
            $Result.id | Should -Be $script:Link.id
        }
        It 'Should accept shared link IDs from the pipeline' {
            $Result = $script:Link.id | Get-IMSharedLink
            $Result.id | Should -Be $script:Link.id
        }
        It 'Should filter shared links by album' {
            $AlbumLink = New-IMSharedLink -AlbumId $script:AlbumId -Description 'PSImmich-Test-AlbumFilter' -ErrorAction Stop
            $script:CreatedLinkIds.Add($AlbumLink.id)
            $Result = Get-IMSharedLink -AlbumId $script:AlbumId
            $Result.id | Should -Contain $AlbumLink.id
            $Result | Where-Object { $_.album.id -ne $script:AlbumId } | Should -BeNullOrEmpty
        }
        It 'Should return a SharedLinkResponseDto object' {
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result.PSObject.TypeNames | Should -Contain 'SharedLinkResponseDto'
        }
        It 'Should throw for a non-existent shared link ID' {
            { Get-IMSharedLink -Id ([guid]::NewGuid().ToString()) } | Should -Throw
        }
    }

    Context 'Set-IMSharedLink' -Tag 'Set-IMSharedLink' {
        BeforeEach {
            $script:Link = & $script:NewTestLink
        }
        It 'Should update the description' {
            Set-IMSharedLink -Id $script:Link.id -Description 'PSImmich-Test-Updated' | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).description | Should -Be 'PSImmich-Test-Updated'
        }
        It 'Should disable downloads' {
            Set-IMSharedLink -Id $script:Link.id -AllowDownload:$false | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).allowDownload | Should -BeFalse
        }
        It 'Should enable uploads' {
            Set-IMSharedLink -Id $script:Link.id -AllowUpload | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).allowUpload | Should -BeTrue
        }
        It 'Should update metadata visibility' {
            Set-IMSharedLink -Id $script:Link.id -ShowMetadata | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).showMetadata | Should -BeTrue
        }
        It 'Should update the expiry date' {
            $Expiry = (Get-Date).AddDays(5)
            Set-IMSharedLink -Id $script:Link.id -ExpiresAt $Expiry | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).expiresAt | Should -Not -BeNullOrEmpty
        }
        It 'Should accept shared link IDs from the pipeline' {
            $script:Link | Set-IMSharedLink -Description 'PSImmich-Test-Piped' | Out-Null
            (Get-IMSharedLink -Id $script:Link.id).description | Should -Be 'PSImmich-Test-Piped'
        }
        It 'Should throw for a non-existent shared link ID' {
            { Set-IMSharedLink -Id ([guid]::NewGuid().ToString()) -Description 'PSImmich-Test-Missing' } | Should -Throw
        }
    }

    Context 'Add-IMSharedLinkAsset' -Tag 'Add-IMSharedLinkAsset' {
        BeforeEach {
            $script:Link = & $script:NewTestLink
        }
        It 'Should add an asset to the shared link' {
            Add-IMSharedLinkAsset -SharedLinkId $script:Link.id -Id $script:AssetId2 | Out-Null
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result.assets.id | Should -Contain $script:AssetId2
        }
        It 'Should accept asset IDs from the pipeline' {
            $script:AssetId2 | Add-IMSharedLinkAsset -SharedLinkId $script:Link.id | Out-Null
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result.assets.id | Should -Contain $script:AssetId2
        }
        It 'Should throw for a non-existent shared link ID' {
            { Add-IMSharedLinkAsset -SharedLinkId ([guid]::NewGuid().ToString()) -Id $script:AssetId2 } | Should -Throw
        }
    }

    Context 'Remove-IMSharedLinkAsset' -Tag 'Remove-IMSharedLinkAsset' {
        BeforeEach {
            $script:Link = & $script:NewTestLink
            Add-IMSharedLinkAsset -SharedLinkId $script:Link.id -Id $script:AssetId2 | Out-Null
        }
        It 'Should remove an asset from the test shared link' {
            Remove-IMSharedLinkAsset -SharedLinkId $script:Link.id -Id $script:AssetId2 | Out-Null
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result.assets.id | Should -Not -Contain $script:AssetId2
            $Result.assets.id | Should -Contain $script:AssetId1
        }
        It 'Should accept asset IDs from the pipeline' {
            $script:AssetId2 | Remove-IMSharedLinkAsset -SharedLinkId $script:Link.id | Out-Null
            $Result = Get-IMSharedLink -Id $script:Link.id
            $Result.assets.id | Should -Not -Contain $script:AssetId2
        }
        It 'Should throw for a non-existent shared link ID' {
            { Remove-IMSharedLinkAsset -SharedLinkId ([guid]::NewGuid().ToString()) -Id $script:AssetId2 } | Should -Throw
        }
    }

    Context 'Remove-IMSharedLink' -Tag 'Remove-IMSharedLink' {
        It 'Should remove a shared link by ID' {
            $Link = & $script:NewTestLink
            Remove-IMSharedLink -id $Link.id -Confirm:$false -ErrorAction Stop
            $script:CreatedLinkIds.Remove($Link.id) | Out-Null
            { Get-IMSharedLink -Id $Link.id } | Should -Throw
        }
        It 'Should remove a shared link from the pipeline' {
            $Link = & $script:NewTestLink
            $Link | Remove-IMSharedLink -Confirm:$false -ErrorAction Stop
            $script:CreatedLinkIds.Remove($Link.id) | Out-Null
            { Get-IMSharedLink -Id $Link.id } | Should -Throw
        }
        It 'Should throw for a non-existent shared link ID' {
            { Remove-IMSharedLink -id ([guid]::NewGuid().ToString()) } | Should -Throw
        }
    }
}
