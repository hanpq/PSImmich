BeforeDiscovery {
    $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $ProjectName = (Get-ChildItem (Join-Path $ProjectPath 'source') -Filter '*.psd1').BaseName
    Import-Module $ProjectName -Force
}

Describe 'Album contributions' -Tag 'Integration', 'Get-IMAlbum' {
    BeforeAll {
        $script:ContributionsAlbumIds = [System.Collections.Generic.List[string]]::new()
        $script:ContributionsAssetIds = [System.Collections.Generic.List[string]]::new()
        $script:ContributionsFiles = [System.Collections.Generic.List[string]]::new()
        Connect-Immich -BaseURL $env:PSIMMICHURI -AccessToken $env:PSIMMICHAPIKEY -ErrorAction Stop
        $Session = Get-IMSession
        $OwnerId = (Get-IMUser -Me).id
        . (Join-Path $PSScriptRoot 'Support\New-TestDisposableAsset.ps1')
        $AssetId = New-TestDisposableAsset -FixturePath (Join-Path $PSScriptRoot 'Immich.png') `
            -CreatedAssetIds $script:ContributionsAssetIds -CreatedFiles $script:ContributionsFiles
        $Album = New-IMAlbum -AlbumName "PSImmich-Contributions-$([guid]::NewGuid().ToString('N'))" -AssetIds $AssetId -ErrorAction Stop
        $script:ContributionsAlbumIds.Add($Album.id)
        $EmptyAlbum = New-IMAlbum -AlbumName "PSImmich-Contributions-Empty-$([guid]::NewGuid().ToString('N'))" -ErrorAction Stop
        $script:ContributionsAlbumIds.Add($EmptyAlbum.id)
    }

    AfterAll {
        $CleanupErrors = [System.Collections.Generic.List[string]]::new()
        foreach ($Id in $script:ContributionsAlbumIds)
        {
            try { Remove-IMAlbum -AlbumId $Id -Confirm:$false -ErrorAction Stop }
            catch { $CleanupErrors.Add("Album '$Id': $($_.Exception.Message)") }
        }
        foreach ($Id in $script:ContributionsAssetIds)
        {
            try { Remove-IMAsset -Ids $Id -Force -Confirm:$false -ErrorAction Stop }
            catch { $CleanupErrors.Add("Asset '$Id': $($_.Exception.Message)") }
        }
        foreach ($Path in $script:ContributionsFiles)
        {
            try { Remove-Item -LiteralPath $Path -Force -ErrorAction Stop }
            catch { $CleanupErrors.Add("File '$Path': $($_.Exception.Message)") }
        }
        if ($CleanupErrors.Count)
        {
            throw "Album-contributions cleanup failed: $($CleanupErrors -join '; ')"
        }
    }

    It 'Returns the owning user contribution count and leaves album retrieval unchanged' {
        $Result = @(Get-IMAlbum -AlbumId $Album.id -Contributions -Session $Session)
        $Result | Should -HaveCount 1
        $Result[0].GetType().Name | Should -Be 'AlbumContributionResponseDto'
        $Result[0].userId | Should -Be $OwnerId
        $Result[0].assetCount | Should -BeOfType ([long])
        $Result[0].assetCount | Should -Be 1
        (Get-IMAlbum -AlbumId $Album.id).GetType().Name | Should -Be 'AlbumResponseDto'
    }

    It 'Accepts an album object from the pipeline' {
        $Result = @($Album | Get-IMAlbum -Contributions)
        $Result.userId | Should -Contain $OwnerId
        ($Result | Where-Object userId -EQ $OwnerId).assetCount | Should -Be 1
    }

    It 'Returns no contributors for an empty album' {
        @(Get-IMAlbum -AlbumId $EmptyAlbum.id -Contributions) | Should -HaveCount 0
    }
}
