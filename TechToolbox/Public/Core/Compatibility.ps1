function Test-TTCompatibility {
    <#
    .SYNOPSIS
        Indique ce que la boîte à outils peut faire sur un poste : versions de Windows et de PowerShell, WinRM, composants présents.
    .DESCRIPTION
        Niveau Complet  : Windows 8.1 / Server 2012 R2 et suivants avec PowerShell 4+ (tout fonctionne).
        Niveau Dégradé  : Windows 7 / Server 2008 R2 / Windows 8 avec PowerShell 3+ : les commandes
                          utilisent automatiquement des équivalents WMI (réseau, disques, imprimantes,
                          BitLocker, antivirus) ; les tâches planifiées ne sont pas analysées.
        Non supporté    : PowerShell 2.0 (installer WMF 5.1), ou WinRM inaccessible.
        -Self contrôle le poste du technicien : édition de PowerShell, modules AD / GPMC / LAPS, grille graphique.
    .EXAMPLE
        Test-TTCompatibility -ComputerName PC07, SRV-OLD01
    .EXAMPLE
        Test-TTCompatibility -Self
    .EXAMPLE
        Get-ADComputer -Filter * -SearchBase 'OU=Postes,DC=corp,DC=local' | Test-TTCompatibility | Where-Object Niveau -ne 'Complet'
    #>
    [CmdletBinding(DefaultParameterSetName = 'Target')]
    param(
        [Parameter(ParameterSetName = 'Target', ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [Parameter(ParameterSetName = 'Target')][pscredential]$Credential,
        [Parameter(ParameterSetName = 'Self')][switch]$Self
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { if (-not $Self) { foreach ($c in $ComputerName) { $all.Add($c) } } }
    end {
        if ($Self) {
            $has = { param($n) [bool](Get-Command $n -ErrorAction SilentlyContinue) }
            $mod = { param($n) [bool](Get-Module $n -ListAvailable) }
            $osi = Get-TTcOSInfo
            $checks = @(
                ,@('Système', $osi.Caption + ' ' + $osi.Version, $(if ($osi.Build -ge 14393) { 'OK' } else { 'AVERT' }), 'Poste du technicien : Windows 10 / Server 2016 ou plus récent recommandé')
                ,@('PowerShell', "$($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))", $(if ($PSVersionTable.PSVersion.Major -eq 5) { 'OK' } elseif ($PSVersionTable.PSVersion.Major -ge 7) { 'AVERT' } else { 'KO' }), 'Windows PowerShell 5.1 recommandé (module AD natif, Test-ComputerSecureChannel)')
                ,@('Console administrateur', $(if (Test-TTAdmin) { 'oui' } else { 'non' }), $(if (Test-TTAdmin) { 'OK' } else { 'AVERT' }), 'Nécessaire pour les actions sur les postes')
                ,@('Module ActiveDirectory', $(if (& $mod ActiveDirectory) { 'présent' } else { 'absent' }), $(if (& $mod ActiveDirectory) { 'OK' } else { 'AVERT' }), 'RSAT « Outils AD DS » : commandes AD')
                ,@('Console GPMC', $(if (& $mod GroupPolicy) { 'présente' } else { 'absente' }), $(if (& $mod GroupPolicy) { 'OK' } else { 'AVERT' }), 'Invoke-TTGpUpdate pour les utilisateurs connectés')
                ,@('Windows LAPS', $(if (& $has Get-LapsADPassword) { 'présent' } else { 'absent' }), $(if (& $has Get-LapsADPassword) { 'OK' } else { 'AVERT' }), 'Sinon lecture de l''ancien LAPS (ms-Mcs-AdmPwd)')
                ,@('Grille graphique', $(if (& $has Out-GridView) { 'disponible' } else { 'absente' }), $(if (& $has Out-GridView) { 'OK' } else { 'AVERT' }), 'Sinon affichage en tableau et sélection par numéros')
                ,@('Assistance à distance', $(if (& $has msra.exe) { 'disponible' } else { 'absente' }), $(if (& $has msra.exe) { 'OK' } else { 'AVERT' }), 'Fonctionnalité « Assistance à distance » (Connect-TTRemote -Mode Assistance)')
            )
            return $checks | ForEach-Object { [PSCustomObject]@{ Controle = $_[0]; Valeur = $_[1]; Resultat = $_[2]; Usage = $_[3] } }
        }

        # Bloc compatible PowerShell 2.0 (pas de [PSCustomObject], pas de syntaxe simplifiée)
        $probe = {
            $cmds = 'Get-NetIPConfiguration', 'Get-Volume', 'Get-Printer', 'Get-ScheduledTask', 'Get-BitLockerVolume', 'Get-MpComputerStatus', 'Get-LocalGroupMember', 'Resolve-DnsName', 'Get-CimInstance', 'quser.exe', 'msg.exe'
            $present = @(); $missing = @()
            foreach ($c in $cmds) { if (Get-Command $c -ErrorAction SilentlyContinue) { $present += $c } else { $missing += $c } }
            $os = if (Get-Command Get-CimInstance -ErrorAction SilentlyContinue) { Get-CimInstance Win32_OperatingSystem } else { Get-WmiObject Win32_OperatingSystem }
            $nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
            $net = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
            New-Object PSObject -Property @{
                ComputerName = $env:COMPUTERNAME
                OS           = $os.Caption
                Build        = [int]$os.BuildNumber
                Version      = $(if ($nt.DisplayVersion) { $nt.DisplayVersion } elseif ($nt.ReleaseId) { $nt.ReleaseId } else { '' })
                Edition      = $nt.EditionID
                Serveur      = ($os.ProductType -ne 1)
                PowerShell   = $PSVersionTable.PSVersion.ToString()
                DotNet4      = $net
                Absents      = ($missing -join ', ')
            }
        }
        foreach ($c in $all) {
            $isLocal = Test-TTLocalComputer $c
            $r = $null; $err = $null
            try {
                if ($isLocal) { $r = & $probe }
                else {
                    $p = @{ ComputerName = $c; ScriptBlock = $probe; ErrorAction = 'Stop' }
                    if ($Credential) { $p.Credential = $Credential }
                    $r = Invoke-Command @p
                }
            } catch { $err = $_.Exception.Message }

            if (-not $r) {
                [PSCustomObject]@{ ComputerName = $c; OS = ''; Version = ''; Build = $null; PowerShell = ''; WinRM = 'KO'; Niveau = 'Non supporté'; Support = ''; Limites = "Injoignable : $err"; Resultat = 'KO' }
                continue
            }
            $ps = [version]$r.PowerShell
            $b = [int]$r.Build
            $limits = @()
            $niveau = 'Complet'
            if ($ps.Major -lt 3) { $niveau = 'Non supporté'; $limits += 'PowerShell 2.0 : installer WMF 5.1' }
            elseif ($b -lt 9600 -or $ps.Major -lt 4) {
                $niveau = 'Dégradé'
                $limits += 'Équivalents WMI pour réseau, disques, imprimantes, BitLocker, antivirus'
                if ($r.Absents -match 'Get-ScheduledTask') { $limits += 'tâches planifiées non analysées' }
            }
            if ($r.Absents -match 'quser') { $limits += 'pas de quser (sessions RDP invisibles)' }
            if ($r.Absents -match 'msg') { $limits += 'pas de msg.exe (messages impossibles)' }
            if ($r.Absents -match 'Get-MpComputerStatus' -and -not $r.Serveur) { $limits += 'antivirus lu via le Centre de sécurité' }

            $support = switch ($true) {
                ($b -lt 9200)  { 'Hors support Microsoft (Windows 7 / Server 2008 R2)'; break }
                ($b -lt 10240) { 'Hors support Microsoft (Windows 8.x / Server 2012) ou support étendu payant'; break }
                ((-not $r.Serveur) -and $b -lt 22000) { 'Windows 10 : fin de support le 14/10/2025 (ESU payant)'; break }
                ((-not $r.Serveur) -and $b -lt [int](Get-TTConfig).OS.MinimumClientBuild) { 'Version de Windows 11 à mettre à jour'; break }
                default { 'Supporté' }
            }
            [PSCustomObject]@{
                ComputerName = $r.ComputerName
                OS           = $r.OS -replace '^Microsoft\s+', ''
                Version      = $r.Version
                Build        = $b
                PowerShell   = $r.PowerShell
                WinRM        = if ($isLocal) { 'local' } else { 'OK' }
                Niveau       = $niveau
                Support      = $support
                Limites      = $limits -join ' ; '
                Resultat     = switch ($niveau) { 'Complet' { if ($support -eq 'Supporté') { 'OK' } else { 'AVERT' } } 'Dégradé' { 'AVERT' } default { 'KO' } }
            }
        }
    }
}
