function Get-IMTag
{
    <#
    .SYNOPSIS
        Retrieves asset tags.
    .DESCRIPTION
        Gets tags used for organizing and categorizing assets.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        Specific tag ID to retrieve.
    .PARAMETER AssetId
        Retrieves tag IDs and their associated asset IDs for up to 10000 assets.
    .EXAMPLE
        Get-IMTag

        Gets all available tags.
    .EXAMPLE
        Get-IMTag -Id 'tag-id'

        Gets specific tag details.
    #>

    [CmdletBinding(DefaultParameterSetName = 'list')]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ParameterSetName = 'id', ValueFromPipelineByPropertyName, ValueFromPipeline)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $id,

        [Parameter(Mandatory, ParameterSetName = 'asset', ValueFromPipelineByPropertyName)]
        [ValidateCount(1, 10000)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $AssetId
    )

    begin
    {
        $AssetIds = [System.Collections.Generic.List[string]]::new()
    }

    process
    {
        if ($PSCmdlet.ParameterSetName -eq 'id')
        {
            $id | ForEach-Object {
                $CurrentID = $PSItem
                Invoke-ImmichApiGetTagById -Id $CurrentID -ImmichSession $Session
            }
        }
        elseif ($PSCmdlet.ParameterSetName -eq 'asset')
        {
            $AssetIds.AddRange($AssetId)
        }
    }

    end
    {
        if ($PSCmdlet.ParameterSetName -eq 'list')
        {
            Invoke-ImmichApiGetAllTags -ImmichSession $Session
        }
        elseif ($PSCmdlet.ParameterSetName -eq 'asset')
        {
            if ($AssetIds.Count -gt 10000)
            {
                throw 'A tag search accepts at most 10000 asset IDs.'
            }
            Invoke-ImmichApiQueryTagsForAssets -Body @{ assetIds = $AssetIds.ToArray() } -ImmichSession $Session
        }
    }
}
#endregion
