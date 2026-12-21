function Set-IMUser
{
    <#
    .SYNOPSIS
        Updates user account settings.
    .DESCRIPTION
        Modifies user properties including admin status, avatar color, and other preferences.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        User ID to update.
    .PARAMETER IsAdmin
        Sets admin privileges for the user.
    .PARAMETER AvatarColor
        Sets avatar background color for the user.
    .PARAMETER email
        Defines a specific user id to be retrieved
    .PARAMETER MemoriesEnabled
        Should Memories enabled. Enabled by default
    .PARAMETER Name
        Defines the name of the user. Use $null to clear it.
    .PARAMETER Password
        Defines a non-empty password for the user. Omit to keep the current password.
    .PARAMETER QuotaSizeInBytes
        Defines quota for the user, from 0 to 9007199254740991 bytes. Use $null to clear it.
    .PARAMETER ShouldChangePassword
        Defines that the user must change password on the next login
    .PARAMETER StorageLabel
        Defines the user's storage label. Use $null to clear it.
    .EXAMPLE
        Set-IMUser -id <userid> -Name 'John Smith'

        Set Immich user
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
        [ApiParameter('email')]
        [string]
        $Email,

        [Parameter()]
        [ApiParameter('name')]
        [AllowNull()]
        [object]
        $Name,

        [Parameter()]
        [ApiParameter('password')]
        [ValidateNotNull()]
        [ValidateScript({ $_.Length -gt 0 })]
        [securestring]
        $Password,

        [Parameter()]
        [ApiParameter('quotaSizeInBytes')]
        [AllowNull()]
        [Nullable[long]]
        $QuotaSizeInBytes,

        [Parameter()]
        [ApiParameter('shouldChangePassword')]
        [boolean]
        $ShouldChangePassword,

        [Parameter()]
        [ApiParameter('storageLabel')]
        [AllowNull()]
        [object]
        $StorageLabel
    )

    begin
    {
        if ($null -ne $StorageLabel -and $StorageLabel -isnot [string])
        {
            throw 'StorageLabel must be a string or null.'
        }
        if ($null -ne $QuotaSizeInBytes -and ($QuotaSizeInBytes -lt 0 -or $QuotaSizeInBytes -gt 9007199254740991))
        {
            throw 'QuotaSizeInBytes must be null or between 0 and 9007199254740991.'
        }
        $BodyParameters = @{}
        $BodyParameters += (ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name)
        if ($PSBoundParameters.ContainsKey('Name') -and $null -ne $Name) { $BodyParameters.name = [string]$Name }
    }

    process
    {
        $id | ForEach-Object {
            if ($PSCmdlet.ShouldProcess($PSItem, 'Set'))
            {
                Invoke-ImmichApiUpdateUserAdmin -Id $PSItem -Body $BodyParameters -ImmichSession $Session | ForEach-Object { [UserAdminResponseDto]::new($PSItem) }
            }
        }
    }

}
#endregion
