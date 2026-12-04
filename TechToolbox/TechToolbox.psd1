@{
    RootModule           = 'TechToolbox.psm1'
    ModuleVersion        = '1.3.0'
    GUID                 = '1ff9cadd-e11f-4bb4-ba0b-f0bb408fc1fb'
    Author               = 'Julien Dubois'
    CompanyName          = 'Formation PowerShell - techniciens de proximité'
    Copyright            = '(c) 2026. Libre d''utilisation et de modification.'
    Description          = 'Boîte à outils du technicien de proximité : inventaire et dépannage des postes Windows (local ou à distance), support Active Directory, rapports, journalisation. Configuration externe par organisation.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport    = @(
        'Clear-TTAppCache',
        'Clear-TTTempFile',
        'Compare-TTUserGroup',
        'Connect-TTRemote',
        'ConvertTo-TTLogin',
        'Copy-TTFileToComputer',
        'Copy-TTUserGroup',
        'Disable-TTUser',
        'Find-TTComputer',
        'Find-TTLockoutSource',
        'Find-TTUser',
        'Get-TTADReport',
        'Get-TTAppCrash',
        'Get-TTBatteryHealth',
        'Get-TTBitLockerKey',
        'Get-TTCertificate',
        'Get-TTComputerReport',
        'Get-TTConfig',
        'Get-TTDiskSpace',
        'Get-TTEmptyGroup',
        'Get-TTGpResult',
        'Get-TTGroupMember',
        'Get-TTHelp',
        'Get-TTInstalledSoftware',
        'Get-TTLapsPassword',
        'Get-TTLocalAdmin',
        'Get-TTLog',
        'Get-TTLoggedOnUser',
        'Get-TTMappedDrive',
        'Get-TTOSReport',
        'Get-TTPasswordExpiry',
        'Get-TTPerformance',
        'Get-TTPrinterStatus',
        'Get-TTRestartHistory',
        'Get-TTStaleAccount',
        'Get-TTStartupItem',
        'Get-TTUpdateStatus',
        'Get-TTUser',
        'Get-TTUserProfile',
        'Get-TTWifiInfo',
        'Import-TTUser',
        'Invoke-TTFleetReport',
        'Invoke-TTGpUpdate',
        'Invoke-TTScript',
        'New-TTConfigFile',
        'New-TTPassword',
        'New-TTUser',
        'Repair-TTNetwork',
        'Repair-TTOffice',
        'Repair-TTPrintSpooler',
        'Reset-TTOneDrive',
        'Reset-TTUserPassword',
        'Reset-TTUserProfile',
        'Reset-TTWindowsUpdate',
        'Restart-TTComputer',
        'Restart-TTService',
        'Restore-TTUser',
        'Search-TTEvent',
        'Send-TTUserMessage',
        'Send-TTWakeOnLan',
        'Set-TTConfig',
        'Start-TechToolbox',
        'Stop-TTRestart',
        'Sync-TTTime',
        'Test-TTCompatibility',
        'Test-TTFolderAccess',
        'Test-TTNetwork',
        'Test-TTPendingReboot',
        'Uninstall-TTSoftware',
        'Unlock-TTUser'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @('tt')
    FileList             = @()
    HelpInfoURI          = 'https://github.com/ChuisJu/toolbox_windows'
    PrivateData          = @{
        PSData = @{
            Tags         = @('Support', 'Helpdesk', 'ActiveDirectory', 'Inventaire', 'Windows')
            ProjectUri   = 'https://github.com/ChuisJu/toolbox_windows'
            ReleaseNotes = 'Voir CHANGELOG.md'
        }
    }
}
