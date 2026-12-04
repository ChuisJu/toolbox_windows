# =============================================================================
#  TechToolbox - configuration par défaut
#  Ne modifiez pas ce fichier : copiez-le dans
#     %ProgramData%\TechToolbox\TechToolbox.config.psd1   (tous les techniciens du poste)
#  ou pointez la variable d'environnement TECHTOOLBOX_CONFIG vers votre fichier.
#  Seules les clés présentes dans votre fichier remplacent les valeurs ci-dessous.
#  Les variables d'environnement (%ProgramData%, %USERPROFILE%...) sont développées.
# =============================================================================
@{
    Organisation      = 'Mon organisation'

    # ---------------------------------------------------------------- Journaux
    LogPath           = '%ProgramData%\TechToolbox\Logs'
    LogRetentionDays  = 180
    ReportPath        = '%USERPROFILE%\Documents\TechToolbox\Rapports'
    UseTranscript     = $true          # Transcript complet de chaque session du menu

    # ---------------------------------------------------------------- Exécution distante
    Remote = @{
        ThrottleLimit = 32             # Postes traités en parallèle
        PingBeforeRun = $true          # Écarte rapidement les postes éteints
    }

    # ---------------------------------------------------------------- Seuils d'alerte
    Thresholds = @{
        DiskFreePercentWarning  = 15
        DiskFreePercentCritical = 5
        UptimeDaysWarning       = 7
        DefenderSignatureDays   = 3
        TempFileAgeDays         = 7
        PasswordExpiryDays      = 7    # Alerte « mot de passe expire bientôt »
    }

    # ---------------------------------------------------------------- Réseau
    Network = @{
        InternetTargets = @('www.microsoft.com')     # Testés sur le port 443
        DnsTestName     = 'www.microsoft.com'
        DomainPorts     = @(53, 88, 389, 445, 3268)  # DNS, Kerberos, LDAP, SMB, catalogue global
        MaxTimeOffsetSeconds = 120                   # Kerberos refuse au-delà de 300 s
        # Applications métier à tester : @{ Name = 'ERP'; Host = 'srv-erp'; Port = 443 }
        ExtraTargets    = @()
    }

    # ---------------------------------------------------------------- Versions de Windows (Get-TTOSReport)
    # À tenir à jour avec le calendrier de support Microsoft (learn.microsoft.com/lifecycle) :
    # Windows 11 Famille/Professionnel : 24 mois par version ; Entreprise/Éducation : 36 mois.
    OS = @{
        MinimumClientBuild = 26100         # En dessous : « à mettre à jour ». Windows 10 est toujours signalé.
        BuildNames = @{
            '19045' = 'Windows 10 22H2'
            '22000' = 'Windows 11 21H2'
            '22621' = 'Windows 11 22H2'
            '22631' = 'Windows 11 23H2'
            '26100' = 'Windows 11 24H2'
            '26200' = 'Windows 11 25H2'
        }
    }

    # ---------------------------------------------------------------- Postes : administrateurs locaux autorisés
    LocalAdmin = @{
        # Comparaison sur le nom court (après le \), jokers autorisés
        Allowed = @('Administrateur', 'Administrator', 'Admins du domaine', 'Domain Admins', 'support*')
    }

    # ---------------------------------------------------------------- Active Directory
    AD = @{
        # OU relatives (complétées par le DN du domaine) ou DN complets
        UserOU           = 'CN=Users'
        DisabledUserOU   = 'CN=Users'
        SearchBase       = ''              # Vide = tout le domaine
        UpnSuffix        = ''              # Vide = nom DNS du domaine

        # Jetons : {prenom} {nom} {p} (initiale du prénom) {n} (initiale du nom)
        LoginFormat      = '{prenom}.{nom}'
        LoginMaxLength   = 20
        DisplayNameFormat = '{Prenom} {NOM}'

        DefaultGroups    = @()
        # Groupes ajoutés selon le service (clé = valeur de la colonne Service)
        DepartmentGroups = @{
            # 'Comptabilite' = @('GRP_Compta')
            # 'RH'           = @('GRP_RH')
        }

        InactiveDays     = 90
        StaleExclude     = @('krbtgt', 'Administrateur', 'Administrator', 'Invité', 'Guest', 'DefaultAccount')

        # Procédure de départ
        Departure = @{
            RemoveGroups      = $true
            MoveToDisabledOU  = $true
            ScramblePassword  = $true      # Mot de passe aléatoire : coupe les sessions mémorisées
            BackupFolder      = 'Departs'  # Sous-dossier de ReportPath (sauvegarde JSON des groupes)
        }
    }

    # ---------------------------------------------------------------- Mots de passe générés
    Password = @{
        Length      = 14
        # Caractères ambigus exclus (0 O o 1 l I |)
        Upper       = 'ABCDEFGHJKLMNPQRSTUVWXYZ'
        Lower       = 'abcdefghijkmnpqrstuvwxyz'
        Digits      = '23456789'
        Special     = '!#$%*+-=?@_'
    }

    # ---------------------------------------------------------------- Import CSV
    Import = @{
        Delimiter = ';'
        Encoding  = 'UTF8'                 # 'Default' pour un CSV Excel enregistré en ANSI
        # Colonne attendue = nom de la colonne dans VOTRE fichier
        ColumnMap = @{
            Prenom    = 'Prenom'
            Nom       = 'Nom'
            Service   = 'Service'
            Fonction  = 'Fonction'
            Telephone = 'Telephone'
            Manager   = 'Manager'          # Login du responsable (facultatif)
            Modele    = 'Modele'           # Login dont copier les groupes (facultatif)
        }
    }

    # ---------------------------------------------------------------- Menu
    Menu = @{
        Title  = 'Boîte à outils du technicien'
        ShowAD = 'Auto'                    # Auto | Always | Never
    }
}
