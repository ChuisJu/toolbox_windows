@{
    RootModule           = 'TechToolbox.psm1'
    ModuleVersion        = '1.0.0'
    GUID                 = '1ff9cadd-e11f-4bb4-ba0b-f0bb408fc1fb'
    Author               = 'Julien Dubois'
    CompanyName          = 'Formation PowerShell - techniciens de proximité'
    Copyright            = '(c) 2026. Libre d''utilisation et de modification.'
    Description          = 'Boîte à outils du technicien de proximité : inventaire et dépannage des postes Windows (local ou à distance), support Active Directory, rapports, journalisation. Configuration externe par organisation.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport    = @(
        'Clear-TTTempFile',
        'ConvertTo-TTLogin',
        'Copy-TTUserGroup',
        'Disable-TTUser',
        'Find-TTLockoutSource',
        'Find-TTUser',
        'Get-TTADReport',
        'Get-TTAppCrash',
        'Get-TTComputerReport',
        'Get-TTConfig',
        'Get-TTDiskSpace',
        'Get-TTInstalledSoftware',
        'Get-TTLocalAdmin',
        'Get-TTLog',
        'Get-TTLoggedOnUser',
        'Get-TTPasswordExpiry',
        'Get-TTRestartHistory',
        'Get-TTStaleAccount',
        'Get-TTUser',
        'Import-TTUser',
        'Invoke-TTFleetReport',
        'New-TTConfigFile',
        'New-TTPassword',
        'New-TTUser',
        'Repair-TTNetwork',
        'Repair-TTPrintSpooler',
        'Reset-TTUserPassword',
        'Reset-TTWindowsUpdate',
        'Restart-TTComputer',
        'Restore-TTUser',
        'Send-TTUserMessage',
        'Set-TTConfig',
        'Start-TechToolbox',
        'Stop-TTRestart',
        'Test-TTNetwork',
        'Test-TTPendingReboot',
        'Unlock-TTUser'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @('tt')
    FileList             = @()
    PrivateData          = @{
        PSData = @{
            Tags         = @('Support', 'Helpdesk', 'ActiveDirectory', 'Inventaire', 'Windows')
            ReleaseNotes = '1.0.0 - première version.'
        }
    }
}
