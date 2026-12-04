# Tests unitaires (Pester 5) - fonctions sans dépendance au système ni à l'AD
#   Install-Module Pester -MinimumVersion 5.0 -Scope CurrentUser -Force -SkipPublisherCheck
#   Invoke-Pester .\Tests -Output Detailed

BeforeAll {
    $env:TECHTOOLBOX_CONFIG = Join-Path $TestDrive 'absent.psd1'
    Import-Module (Join-Path $PSScriptRoot '..\TechToolbox.psd1') -Force
}

Describe 'ConvertTo-TTLogin' {
    It 'retire accents et apostrophes : <Prenom> <Nom> -> <Attendu>' -ForEach @(
        @{ Prenom = 'Hélène';   Nom = "D'Arc";     Attendu = 'helene.darc' }
        @{ Prenom = 'Léa';      Nom = 'Garnier';   Attendu = 'lea.garnier' }
        @{ Prenom = 'François'; Nom = 'Lefèvre';   Attendu = 'francois.lefevre' }
        @{ Prenom = 'Cœur';     Nom = 'Ørsted';    Attendu = 'coeur.orsted' }
        @{ Prenom = 'Anne Marie'; Nom = 'Du Pont'; Attendu = 'annemarie.dupont' }
        @{ Prenom = 'Zoë';      Nom = 'Müller';    Attendu = 'zoe.muller' }
    ) {
        ConvertTo-TTLogin -Prenom $Prenom -Nom $Nom | Should -Be $Attendu
    }
    It 'respecte la longueur maximale (20) sans finir par un séparateur' {
        $l = ConvertTo-TTLogin -Prenom 'Jean-Christophe' -Nom 'De La Fontaine-Martin'
        $l.Length | Should -BeLessOrEqual 20
        $l | Should -Not -Match '[.\-]$'
    }
    It 'applique un format personnalisé' {
        ConvertTo-TTLogin -Prenom 'Marie' -Nom 'Dupont' -Format '{p}{nom}' | Should -Be 'mdupont'
    }
}

Describe 'New-TTPassword' {
    It 'a la longueur demandée et toutes les familles de caractères' {
        1..20 | ForEach-Object {
            $p = New-TTPassword -Length 14
            $p.Length | Should -Be 14
            $p | Should -MatchExactly '[A-Z]'
            $p | Should -MatchExactly '[a-z]'
            $p | Should -Match '\d'
            $p | Should -Match '[^A-Za-z0-9]'
        }
    }
    It 'ne contient aucun caractère ambigu' {
        (1..50 | ForEach-Object { New-TTPassword }) -join '' | Should -Not -MatchExactly '[0O1lI|]'
    }
    It 'renvoie un SecureString sur demande' {
        New-TTPassword -AsSecureString | Should -BeOfType [securestring]
    }
}

Describe 'Configuration' {
    It 'charge les valeurs par défaut' {
        (Get-TTConfig -Reload).AD.LoginMaxLength | Should -Be 20
    }
    It 'fusionne un fichier d''organisation sans perdre les autres clés' {
        $f = Join-Path $TestDrive 'org.psd1'
        "@{ Organisation = 'Client A'; Thresholds = @{ UptimeDaysWarning = 3 } }" | Set-Content $f -Encoding UTF8
        Set-TTConfig -Path $f 6>$null
        $c = Get-TTConfig
        $c.Organisation | Should -Be 'Client A'
        $c.Thresholds.UptimeDaysWarning | Should -Be 3
        $c.Thresholds.DiskFreePercentWarning | Should -Be 15
        Set-TTConfig -Reset 6>$null
    }
}

Describe 'Fonctions internes' {
    It 'reconnaît le poste local' {
        InModuleScope TechToolbox {
            Test-TTLocalComputer 'localhost' | Should -BeTrue
            Test-TTLocalComputer '' | Should -BeTrue
            Test-TTLocalComputer 'POSTE-INEXISTANT-42' | Should -BeFalse
        }
    }
    It 'extrait le CN d''un DN, virgule échappée comprise' {
        InModuleScope TechToolbox {
            Get-TTCNFromDN 'CN=Dupont\, Marie,OU=Users,DC=corp,DC=local' | Should -Be 'Dupont, Marie'
        }
    }
    It 'met en forme le nom affiché' {
        InModuleScope TechToolbox {
            Format-TTDisplayName -Prenom 'hélène' -Nom "d'arc" | Should -Be "Hélène D'ARC"
        }
    }
}

Describe 'Droits NTFS' {
    It 'convertit les droits génériques' {
        InModuleScope TechToolbox {
            Get-TTRightsLabel -Mask (ConvertTo-TTFileRight -Mask 268435456) | Should -Be 'Contrôle total'          # GENERIC_ALL
            Get-TTRightsLabel -Mask (ConvertTo-TTFileRight -Mask -1610612736) | Should -Be 'Lecture et exécution' # GENERIC_READ|EXECUTE
        }
    }
    It 'reconnaît les droits standards : <Mask> -> <Label>' -ForEach @(
        @{ Mask = 2032127; Label = 'Contrôle total' }
        @{ Mask = 1245631; Label = 'Modification' }
        @{ Mask = 1179817; Label = 'Lecture et exécution' }
        @{ Mask = 0;       Label = 'Aucun accès' }
    ) {
        InModuleScope TechToolbox -Parameters @{ M = $Mask; L = $Label } { param($M, $L) Get-TTRightsLabel -Mask $M | Should -Be $L }
    }
    It 'applique la priorité du refus sur le partage' {
        InModuleScope TechToolbox {
            Get-TTShareRightsLabel -AllowRights 'Full' -DenyRights 'Read' | Should -Be 'Refusé'
            Get-TTShareRightsLabel -AllowRights 'Read', 'Change' | Should -Be 'Modification'
        }
    }
}
