function Get-IMUser
{
    <#
    .SYNOPSIS
        Retrieves Immich users.
    .DESCRIPTION
        Gets user accounts and profile information from Immich server.
    .PARAMETER Session
        Optional session object for multi-instance connections.
    .PARAMETER Id
        Specific user ID to retrieve.
    .PARAMETER IncludeDeleted
        Include deleted users in results.
    .PARAMETER Me
        Retrieve the current user's full UserAdminResponseDto, including status, administrator and quota fields.
    .EXAMPLE
        Get-IMUser -Me

        Gets current user information.
    .EXAMPLE
        Get-IMUser -Id 'user-id'

        Gets specific user details.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'FP, evaluated as part of parameterset check')]
    [CmdletBinding(DefaultParameterSetName = 'list')]
    param(
        [Parameter()]
        [ImmichSession]
        $Session = $null,

        [Parameter(Mandatory, ParameterSetName = 'id', ValueFromPipelineByPropertyName, ValueFromPipeline)]
        [ValidatePattern('^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$')]
        [string[]]
        $id,

        [Parameter(ParameterSetName = 'list')]
        [switch]
        $IncludeDeleted,

        [Parameter(Mandatory, ParameterSetName = 'me')]
        [switch]
        $Me
    )

    process
    {
        switch ($PSCmdlet.ParameterSetName)
        {
            'list'
            {
                $ApiArguments = @{ ImmichSession = $Session }
                if ($IncludeDeleted) { $ApiArguments.WithDeleted = $true }
                Invoke-ImmichApiSearchUsersAdmin @ApiArguments | ForEach-Object { [UserAdminResponseDto]::new($PSItem) }
            }
            'id'
            {
                $id | ForEach-Object {
                    Invoke-ImmichApiGetUserAdmin -Id $PSItem -ImmichSession $Session | ForEach-Object { [UserAdminResponseDto]::new($PSItem) }
                }
            }
            'me'
            {
                Invoke-ImmichApiGetMyUser -ImmichSession $Session | ForEach-Object { [UserAdminResponseDto]::new($PSItem) }
            }
        }
    }
}
#endregion
