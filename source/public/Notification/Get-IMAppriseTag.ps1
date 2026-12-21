function Get-IMAppriseTag
{
    <#
    .SYNOPSIS
        Retrieves available server-configured Apprise notification tags.
    .DESCRIPTION
        Returns whether the administrator's Apprise configuration is enabled and its available tags.
        Requires notification read permission.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .EXAMPLE
        Get-IMAppriseTag

        Retrieves Apprise availability and tags for notification preferences.
    #>
    [CmdletBinding()]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null
    )

    Invoke-ImmichApiGetAppriseTags -ImmichSession $Session
}
