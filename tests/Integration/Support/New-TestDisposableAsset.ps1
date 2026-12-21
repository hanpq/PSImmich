function New-TestAssetFile
{
    param(
        [string]$FixturePath,
        [System.Collections.Generic.List[string]]$CreatedFiles
    )

    # A unique payload prevents deduplication from returning a pre-existing asset.
    $Path = Join-Path (Split-Path -Parent $FixturePath) "psimmich-disposable-$([guid]::NewGuid().ToString('N')).png"
    $CreatedFiles.Add($Path)
    $Image = [System.IO.File]::ReadAllBytes($FixturePath)
    $Marker = [System.Text.Encoding]::ASCII.GetBytes("psimmich-disposable:$([guid]::NewGuid().ToString('N'))")
    [System.IO.File]::WriteAllBytes($Path, [byte[]]($Image + $Marker))
    Get-Item -LiteralPath $Path -ErrorAction Stop
}

function New-TestDisposableAsset
{
    param(
        [string]$FixturePath,
        [System.Collections.Generic.List[string]]$CreatedAssetIds,
        [System.Collections.Generic.List[string]]$CreatedFiles
    )

    $File = New-TestAssetFile -FixturePath $FixturePath -CreatedFiles $CreatedFiles
    $FormData = @{
        fileCreatedAt = ([DateTimeOffset]$File.CreationTime).UtcDateTime.ToString('o')
        fileModifiedAt = ([DateTimeOffset]$File.LastWriteTime).UtcDateTime.ToString('o')
    }
    $Upload = & (Get-Module PSImmich) {
        param($File, $FormData)
        Invoke-ImmichApiUploadAsset -FileInfo $File -FormData $FormData -ErrorAction Stop
    } $File $FormData
    if ($Upload.status -ne 'created' -or [string]::IsNullOrWhiteSpace($Upload.id))
    {
        throw "Disposable asset upload did not create an asset (status: '$($Upload.status)', id: '$($Upload.id)')."
    }
    $CreatedAssetIds.Add($Upload.id)
    $Upload.id
}
