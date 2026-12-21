function Copy-IMAssetInfo
{
    <#
    .SYNOPSIS
        Copies asset information from one asset to another
    .DESCRIPTION
        Copies supported properties and associations: albums, favorite state, shared links, sidecar data,
        and stack information from a source asset to a target asset. This is useful for
        transferring properties during asset management workflows. Arbitrary asset metadata
        is not supported by the Immich copy endpoint.
    .PARAMETER Session
        Optionally define an Immich session object to use. This is useful when you are connected to more than one Immich instance.
    .PARAMETER SourceId
        The UUID of the source asset from which to copy information. This parameter is mandatory.
    .PARAMETER TargetId
        The UUID of the target asset to which information will be copied. This parameter is mandatory.
    .PARAMETER Albums
        Copy album associations from source to target asset. If no switches are specified, all information is copied.
    .PARAMETER Favorite
        Copy favorite state from source to target asset.
    .PARAMETER Metadata
        Unsupported legacy parameter. Supplying this parameter throws because Immich does not support copying metadata.
    .PARAMETER SharedLinks
        Copy shared link associations from source to target asset. If no switches are specified, all information is copied.
    .PARAMETER Sidecar
        Copy sidecar data from source to target asset. If no switches are specified, all information is copied.
    .PARAMETER Stack
        Copy stack information from source to target asset. If no switches are specified, all information is copied.
    .EXAMPLE
        Copy-IMAssetInfo -SourceId 'source-uuid' -TargetId 'target-uuid'

        Copies all available information from the source asset to the target asset.
    .EXAMPLE
        Copy-IMAssetInfo -SourceId 'source-uuid' -TargetId 'target-uuid' -Albums -Favorite

        Copies only album associations and favorite state from source to target asset.
    .EXAMPLE
        Copy-IMAssetInfo -SourceId 'source-uuid' -TargetId 'target-uuid' -Albums -Favorite:$false

        Copies only album associations, explicitly disabling favorite state.
    .EXAMPLE
        'target1-uuid', 'target2-uuid' | ForEach-Object { Copy-IMAssetInfo -SourceId 'source-uuid' -TargetId $_ }

        Copies information from one source asset to multiple target assets.
    .NOTES
        This cmdlet uses the PUT /assets/copy endpoint which supports selective copying of asset properties.
        All supported copy options default to $true when none are specified. When any copy
        option is supplied, unspecified options are disabled.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'FP, retreived through PSBoundParameters')]
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [ApiParameter('sourceId')]
        [string]
        $SourceId,

        [Parameter(Mandatory)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [ApiParameter('targetId')]
        [string]
        $TargetId,

        [Parameter()]
        [ApiParameter('albums')]
        [switch]
        $Albums,

        [Parameter()]
        [ApiParameter('favorite')]
        [switch]
        $Favorite,

        [Parameter()]
        [switch]
        $Metadata,

        [Parameter()]
        [ApiParameter('sharedLinks')]
        [switch]
        $SharedLinks,

        [Parameter()]
        [ApiParameter('sidecar')]
        [switch]
        $Sidecar,

        [Parameter()]
        [ApiParameter('stack')]
        [switch]
        $Stack
    )

    process
    {
        if ($PSBoundParameters.ContainsKey('Metadata'))
        {
            throw 'Immich does not support copying asset metadata. Use -Favorite to copy favorite state; it does not copy metadata.'
        }
        if ($PSCmdlet.ShouldProcess("Copy asset information from $SourceId to $TargetId", 'Copy Asset Information'))
        {
            # Check if only SourceId and TargetId are specified (and optionally Session)
            $switchParams = @('Albums', 'Favorite', 'SharedLinks', 'Sidecar', 'Stack')
            $specifiedSwitches = $switchParams | Where-Object { $PSBoundParameters.ContainsKey($_) }

            # If no specific switches are specified, copy everything (default behavior).
            # Otherwise send explicit false for unspecified switches, because the server defaults omitted ones to true.
            foreach ($SwitchParam in $switchParams)
            {
                if ($specifiedSwitches.Count -eq 0 -or $PSBoundParameters.ContainsKey($SwitchParam) -eq $false)
                {
                    $PSBoundParameters[$SwitchParam] = $specifiedSwitches.Count -eq 0
                }
            }

            $BodyParameters = @{}
            $BodyParameters += (ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name)

            Invoke-ImmichApiCopyAsset -Body $BodyParameters -ImmichSession $Session
        }
    }
}
