function Remove-IMTag
{
    <#
    .SYNOPSIS
        Removes an asset tag.
    .DESCRIPTION
        Deletes a tag and removes it from all associated assets. With AssetId, removes only
        the specified tag associations and returns the server's affected-asset count.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        Tag ID to remove.
    .PARAMETER AssetId
        Removes the specified tags from these assets without deleting the tags.
    .EXAMPLE
        Remove-IMTag -Id 'tag-id'

        Removes tag and all associations.
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ValueFromPipelineByPropertyName, ValueFromPipeline)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $id,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $AssetId
    )

    process
    {
        if ($PSBoundParameters.ContainsKey('AssetId'))
        {
            if ($PSCmdlet.ShouldProcess(($AssetId -join ', '), 'Remove tag associations'))
            {
                Invoke-ImmichApiBulkUntagAssets -Body @{ assetIds = $AssetId; tagIds = $id } -ImmichSession $Session
            }
            return
        }
        $id | ForEach-Object {
            $CurrentID = $PSItem
            if ($PSCmdlet.ShouldProcess($CurrentID, 'Remove'))
            {
                Invoke-ImmichApiDeleteTag -Id $CurrentID -ImmichSession $Session
            }
        }
    }
}
#endregion
