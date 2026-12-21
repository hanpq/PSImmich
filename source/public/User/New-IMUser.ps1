function New-IMUser
{
    <#
    .SYNOPSIS
        Creates a new Immich user account.
    .DESCRIPTION
        Adds new user with email, name, and notification preferences.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Email
        User email address for login.
    .PARAMETER Notify
        Send notification to user about account creation. Enabled by default.
    .PARAMETER Name
        Display name for the user account. May be $null.
    .PARAMETER Password
        Defines a non-empty password for the user. May be omitted when the server supports OAuth-only accounts.
    .PARAMETER QuotaSizeInBytes
        Defines quota for the user, from 0 to 9007199254740991 bytes. An explicit $null is preserved.
    .PARAMETER ShouldChangePassword
        Defines that the user must change password on the next login
    .PARAMETER StorageLabel
        Defines the user's storage label. An explicit $null is preserved.
    .EXAMPLE
        $Password = Read-Host -Prompt 'Password' -AsSecureString
        New-IMUser -Email 'testuser@domain.com' -Name 'Test User' -Password $Password

        Creates new Immich user
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'FP')]
    [CmdletBinding()]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory)]
        [ApiParameter('email')]
        [string]
        $Email,

        [Parameter()]
        [ApiParameter('notify')]
        [boolean]
        $Notify = $true,

        [Parameter(Mandatory)]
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

    if ($null -ne $StorageLabel -and $StorageLabel -isnot [string])
    {
        throw 'StorageLabel must be a string or null.'
    }
    if ($null -ne $QuotaSizeInBytes -and ($QuotaSizeInBytes -lt 0 -or $QuotaSizeInBytes -gt 9007199254740991))
    {
        throw 'QuotaSizeInBytes must be null or between 0 and 9007199254740991.'
    }
    $BodyParameters = @{}
    $BodyParameters += ConvertTo-ApiParameters -BoundParameters $PSBoundParameters -CmdletName $MyInvocation.MyCommand.Name
    if ($null -ne $Name) { $BodyParameters.name = [string]$Name }

    Invoke-ImmichApiCreateUserAdmin -Body $BodyParameters -ImmichSession $Session | ForEach-Object { [UserAdminResponseDto]::new($PSItem) }

}
#endregion
