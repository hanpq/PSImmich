function New-IMPerson
{
    <#
    .SYNOPSIS
        Creates a new person record.
    .DESCRIPTION
        Manually creates a person entry for face recognition training and organization.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER BirthDate
        Person's birth date, sent as a calendar date (YYYY-MM-DD). Use $null to leave it unset.
    .PARAMETER IsHidden
        Set to $true to hide person from main interface.
    .PARAMETER Name
        Display name for the person.
    .EXAMPLE
        New-IMPerson -Name 'John Smith' -BirthDate '1990-01-01'

        Creates a new person with name and birth date.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'FP')]
    [CmdletBinding()]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory)]
        [ApiParameter('name')]
        [AllowNull()]
        [object]
        $Name,

        [Parameter()]
        [ApiParameter('isHidden')]
        [switch]
        $IsHidden,

        [Parameter()]
        [ApiParameter('birthDate')]
        [AllowNull()]
        [Nullable[datetime]]
        $BirthDate
    )

    $BodyParameters = @{}
    $BodyParameters += ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name
    if ($null -ne $Name) { $BodyParameters.name = [string]$Name }
    if ($PSBoundParameters.ContainsKey('BirthDate') -and $null -ne $BirthDate)
    {
        # Date-only value: a serialized DateTime is shifted to UTC and can land on the previous day.
        $BodyParameters.birthDate = $BirthDate.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
    }
    Invoke-ImmichApiCreatePerson -Body $BodyParameters -ImmichSession $Session | ForEach-Object { [PersonResponseDto]::new($PSItem) }
}
#endregion
