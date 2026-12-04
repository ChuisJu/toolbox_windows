# Exemple de configuration d'une organisation : seules les clés à changer sont présentes.
# À copier dans %ProgramData%\TechToolbox\TechToolbox.config.psd1, ou à charger avec :
#   Set-TTConfig -Path .\Exemple-Client.config.psd1
@{
    Organisation = 'Client A - Siège'
    ReportPath   = '\\srv-fichiers\it$\Rapports'
    LogPath      = '\\srv-fichiers\it$\Journaux'

    Network = @{
        InternetTargets = @('www.microsoft.com', 'login.microsoftonline.com')
        ExtraTargets    = @(
            @{ Name = 'ERP';       Host = 'srv-erp.clienta.local'; Port = 443 }
            @{ Name = 'Messagerie'; Host = 'outlook.office365.com'; Port = 443 }
        )
    }

    LocalAdmin = @{ Allowed = @('Administrateur', 'Admins du domaine', 'GRP_Support_Postes', 'LAPS*') }

    AD = @{
        UserOU         = 'OU=Utilisateurs,OU=Siege'
        DisabledUserOU = 'OU=Desactives,OU=Siege'
        SearchBase     = 'OU=Siege'
        LoginFormat    = '{p}{nom}'           # mdupont
        DefaultGroups  = @('GRP_Tous', 'GRP_Imprimantes')
        DepartmentGroups = @{
            'Comptabilite' = @('GRP_Compta', 'GRP_Partage_Finance')
            'RH'           = @('GRP_RH')
            'Logistique'   = @('GRP_Logistique')
        }
        InactiveDays   = 60
    }

    Password = @{ Length = 16 }
    Import   = @{ Encoding = 'Default' }       # CSV fournis par Excel (ANSI)
}
