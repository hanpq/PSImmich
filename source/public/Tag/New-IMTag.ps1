function New-IMTag
{
    <#
    .SYNOPSIS
        Creates a new asset tag.
    .DESCRIPTION
        Creates tags for organizing and categorizing assets by type.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Name
        Name for the new tag.
    .PARAMETER ParentId
        UUID of the parent tag when creating a nested tag.
    .PARAMETER Color
        Optional hexadecimal tag color.
    .EXAMPLE
        New-IMTag -Name 'Vacation'

        Creates custom tag for vacation photos.

        Creates a new Immich tag
    #>

    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'FP')]
    [CmdletBinding()]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory)]
        [ApiParameter('name')]
        [ValidatePattern('^[^/]*$')]
        [string]
        $Name,

        [Parameter()]
        [ApiParameter('parentId')]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string]
        $ParentId,

        [Parameter()]
        [ApiParameter('color')]
        [ValidatePattern('^#?([0-9A-Fa-f]{3}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$')]
        [string]
        $Color
    )

    $BodyParameters = @{}
    $BodyParameters += ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name

    Invoke-ImmichApiCreateTag -Body $BodyParameters -ImmichSession $Session

}
#endregion
