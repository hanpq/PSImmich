function Set-IMTag
{
    <#
    .SYNOPSIS
        Assigns tags to assets.
    .DESCRIPTION
        Associates tags with assets for organization and categorization.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        Asset ID(s) to tag.
    .PARAMETER TagId
        Tag ID to assign to assets.
    .PARAMETER TagName
        Tag name to assign. Slower than TagId for large tag collections.
    .PARAMETER AddAssets
        Defines the assets to tag
    .PARAMETER RemoveAssets
        Defines the assets to untag
    .PARAMETER Color
        Defines the tag color as a hexadecimal string, for example #000000.
    .PARAMETER ClearColor
        Clears the tag color by sending an explicit null instead of an empty string.
    .PARAMETER NewName
        Renames the tag. A tag name cannot contain a slash.
    .EXAMPLE
        Set-IMTag -AddAssets <assetid>

        Add tag to asset
    #>

    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'tagId')]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ParameterSetName = 'tagid', ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $Id,

        [Parameter(Mandatory, ParameterSetName = 'tagName')]
        [string]
        $tagName,

        [Parameter()]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $AddAssets,

        [Parameter()]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $RemoveAssets,

        [Parameter()]
        [ValidatePattern('^#?([0-9A-Fa-f]{3}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$')]
        [string]
        $Color,

        [Parameter()]
        [ValidateScript({ $_ -eq $true })]
        [switch]
        $ClearColor,

        [Parameter()]
        [AllowEmptyString()]
        [ValidatePattern('^[^/]*$')]
        [string]
        $NewName
    )

    begin
    {
        if ($ClearColor -and $PSBoundParameters.ContainsKey('Color'))
        {
            throw 'Color and ClearColor cannot be specified together.'
        }
        if ($PSCmdlet.ParameterSetName -eq 'tagName')
        {
            $TagObject = Get-IMTag | Where-Object { $_.name -eq $tagName }
            if ($TagObject)
            {
                $id = $TagObject.id
            }
            else
            {
                throw "Unable to find tag with name $($tagName)"
            }
        }
    }

    process
    {
        $id | ForEach-Object {
            if ($PSCmdlet.ShouldProcess($id, 'Update tag'))
            {
                if ($PSBoundParameters.Keys -contains 'AddAssets')
                {
                    Invoke-ImmichApiTagAssets -Id $PSItem -Body @{ids = ($AddAssets -as [string[]]) } -ImmichSession $Session
                }
                if ($PSBoundParameters.Keys -contains 'RemoveAssets')
                {
                    Invoke-ImmichApiUntagAssets -Id $PSItem -Body @{ids = ($RemoveAssets -as [string[]]) } -ImmichSession $Session
                }
                $Body = @{}
                if ($PSBoundParameters.ContainsKey('Color'))
                {
                    $Body.color = $Color
                }
                elseif ($ClearColor)
                {
                    $Body.color = $null
                }
                if ($PSBoundParameters.ContainsKey('NewName'))
                {
                    $Body.name = $NewName
                }
                if ($Body.Count -gt 0)
                {
                    Invoke-ImmichApiUpdateTag -Id $PSItem -Body $Body -ImmichSession $Session
                }
            }
        }
    }
}
#endregion
