function Set-IMPerson
{
    <#
    .SYNOPSIS
        Updates person information and settings.
    .DESCRIPTION
        Modifies person details like name, birth date, visibility, and face thumbnail.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        Person ID to update.
    .PARAMETER BirthDate
        Person's birth date, sent as a calendar date (YYYY-MM-DD). Use $null to clear it.
    .PARAMETER FaceAssetId
        Asset ID to use as person's face thumbnail.
    .PARAMETER IsHidden
        Set to $true to hide person from interface.
    .PARAMETER Name
        Display name for the person.
    .PARAMETER Color
        Hex color for the person (3, 4, 6 or 8 hex digits, optionally prefixed with #). Use $null to clear it.
    .PARAMETER IsFavorite
        Defines if the person is marked as favorite
    .EXAMPLE
        Set-IMPerson -id <personid> -Name 'John Smith'

        Update an Immich asset
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'FP')]
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ValueFromPipelineByPropertyName, ValueFromPipeline)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $Id,

        [Parameter()]
        [ApiParameter('birthDate')]
        [AllowNull()]
        [Nullable[datetime]]
        $BirthDate,

        [Parameter()]
        [ApiParameter('color')]
        [AllowNull()]
        [object]
        $Color,

        [Parameter()]
        [ApiParameter('isFavorite')]
        [boolean]
        $IsFavorite,

        [Parameter()]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [ApiParameter('featureFaceAssetId')]
        [string]
        $FaceAssetId,

        [Parameter()]
        [ApiParameter('isHidden')]
        [boolean]
        $IsHidden,

        [Parameter()]
        [ApiParameter('name')]
        [AllowNull()]
        [object]
        $Name

    )

    begin
    {
        if ($PSBoundParameters.ContainsKey('Color') -and $null -ne $Color -and
            [string]$Color -notmatch '^#?([0-9A-Fa-f]{3}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$')
        {
            throw '-Color must be a hexadecimal color or $null.'
        }
        $ObjectArray = [array]@()
    }

    process
    {
        $id | ForEach-Object {
            $CurrentID = $PSItem
            $BodyParameters = @{}
            $BodyParameters += ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name
            if ($PSBoundParameters.ContainsKey('Name') -and $null -ne $Name) { $BodyParameters.name = [string]$Name }
            if ($PSBoundParameters.ContainsKey('Color') -and $null -ne $Color) { $BodyParameters.color = [string]$Color }
            if ($PSBoundParameters.ContainsKey('BirthDate') -and $null -ne $BirthDate)
            {
                # Date-only value: a serialized DateTime is shifted to UTC and can land on the previous day.
                $BodyParameters.birthDate = $BirthDate.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
            }
            $BodyParameters.id = $CurrentID
            $ObjectArray += $BodyParameters
        }
    }

    end
    {
        if ($PSCmdlet.ShouldProcess(($ObjectArray.id -join ','), 'Update'))
        {
            $BodyResult = @{
                people = $ObjectArray
            }
            Invoke-ImmichApiUpdatePeople -Body $BodyResult -ImmichSession $Session
        }
    }

}
#endregion
