function Import-IMAsset
{
    <#
    .SYNOPSIS
        Imports media files as Immich assets
    .DESCRIPTION
        Uploads media files (photos and videos) to Immich, creating new assets. Uses unified HttpClient
        implementation for reliable cross-platform multipart uploads with metadata and status options.
    .PARAMETER Session
        Optionally define an Immich session object to use. This is useful when you are connected to more than one Immich instance.
    .PARAMETER FilePath
        The path(s) to the media file(s) to upload. Accepts pipeline input and multiple files.
    .PARAMETER Duration
        Video duration in milliseconds, or a time span such as 00:02:30.
    .PARAMETER IsArchived
        Specifies whether the imported asset should be archived upon upload.
    .PARAMETER IsFavorite
        Specifies whether the imported asset should be marked as a favorite.
    .PARAMETER IsOffline
        Retained for compatibility. Immich 4.0 does not support this upload field; supplying it throws.
    .PARAMETER IsReadOnly
        Retained for compatibility. Immich 4.0 does not support this upload field; supplying it throws.
    .PARAMETER IsVisible
        Specifies whether the imported asset should be visible in the timeline.
    .PARAMETER LibraryId
        Retained for compatibility. Immich 4.0 uploads cannot target an external library; supplying it throws.
    .PARAMETER Visibility
        Visibility of the uploaded asset: archive, timeline, hidden, or locked.
        Cannot be combined with IsArchived or IsVisible.
    .EXAMPLE
        Import-IMAsset -FilePath 'C:\Photos\vacation.jpg'

        Imports a single photo to Immich.
    .EXAMPLE
        Get-ChildItem '*.jpg' | Import-IMAsset -IsFavorite

        Imports all JPG files in the current directory and marks them as favorites.
    .EXAMPLE
        Import-IMAsset -FilePath 'C:\Videos\movie.mp4' -Duration '00:02:30'

        Imports a video with a duration of 150000 milliseconds.
    .EXAMPLE
        @('photo1.jpg', 'photo2.jpg') | Import-IMAsset -IsArchived:$true

        Imports multiple photos and archives them immediately.
    .NOTES
        Uses System.Net.Http.HttpClient for reliable multipart uploads across all PowerShell editions.
        Supports -WhatIf and -Confirm for each uploaded file.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'FP, retreived through PSBoundParameters')]
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ValueFromPipelineByPropertyName, ValueFromPipeline)]
        [System.IO.FileInfo[]]
        $FilePath,

        [Parameter()]
        [ApiParameter('duration')]
        [string]
        $Duration,

        [Parameter()]
        [switch]
        $isArchived,

        [Parameter()]
        [ApiParameter('isFavorite')]
        [switch]
        $isFavorite ,

        [Parameter()]
        [switch]
        $isOffline ,

        [Parameter()]
        [switch]
        $isReadOnly,

        [Parameter()]
        [switch]
        $isVisible,

        [Parameter()]
        [string]
        $libraryId,

        [Parameter()]
        [ApiParameter('visibility')]
        [ValidateSet('archive', 'timeline', 'hidden', 'locked')]
        [string]
        $Visibility

    )

    begin
    {
        foreach ($UnsupportedParameter in 'isOffline', 'isReadOnly', 'libraryId')
        {
            if ($PSBoundParameters.ContainsKey($UnsupportedParameter))
            {
                throw "Immich 4.0 does not support -$UnsupportedParameter when uploading assets."
            }
        }
        if ($PSBoundParameters.ContainsKey('Visibility') -and
            ($PSBoundParameters.ContainsKey('isArchived') -or $PSBoundParameters.ContainsKey('isVisible')))
        {
            throw '-Visibility cannot be combined with -IsArchived or -IsVisible.'
        }
    }

    process
    {

        $FilePath | ForEach-Object {
            $FileInfo = Get-Item -Path $PSItem.FullName
            # Prepare form data
            $FormData = @{}
            $FormData += (ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name)
            $FormData += @{
                fileCreatedAt  = ([DateTimeOffset]$FileInfo.CreationTime).UtcDateTime.ToString('o')
                fileModifiedAt = ([DateTimeOffset]$FileInfo.LastWriteTime).UtcDateTime.ToString('o')
            }

            if ($PSBoundParameters.ContainsKey('isArchived') -or $PSBoundParameters.ContainsKey('isVisible'))
            {
                $FormData.visibility = if ($PSBoundParameters.ContainsKey('isVisible') -and -not $isVisible) { 'hidden' }
                elseif ($isArchived) { 'archive' }
                else { 'timeline' }
            }
            if ($PSBoundParameters.ContainsKey('Duration'))
            {
                $Milliseconds = 0L
                if (-not [long]::TryParse($Duration, [System.Globalization.NumberStyles]::Integer, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$Milliseconds))
                {
                    $TimeSpan = [timespan]::Zero
                    if (-not [timespan]::TryParse($Duration, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$TimeSpan))
                    {
                        throw '-Duration must be milliseconds or a valid time span.'
                    }
                    $Milliseconds = [long][math]::Truncate($TimeSpan.TotalMilliseconds)
                }
                if ($Milliseconds -lt 0 -or $Milliseconds -gt 9007199254740991)
                {
                    throw '-Duration must be between 0 and 9007199254740991 milliseconds.'
                }
                $FormData.duration = $Milliseconds
            }

            if ($PSCmdlet.ShouldProcess($FileInfo.FullName, 'Upload asset'))
            {
                $Response = Invoke-ImmichApiUploadAsset -ImmichSession $Session -FormData $FormData -FileInfo $FileInfo
                if ($null -eq $Response -or [string]::IsNullOrWhiteSpace($Response.id))
                {
                    throw 'The asset upload response did not contain an asset ID.'
                }
                Get-IMAsset -Id $Response.id -Session $Session
            }
        }
    }
}
