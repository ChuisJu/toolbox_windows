function Get-TTComputerReport {
    <#
    .SYNOPSIS
        Fiche complète d'un ou plusieurs postes, avec alertes calculées.
    .DESCRIPTION
        Matériel, numéro de série, OS et version (23H2, 24H2...), mémoire, disque système,
        réseau, utilisateur connecté, dernier démarrage, redémarrage en attente,
        dernier correctif, BitLocker, Defender. Local ou à distance (WinRM), en parallèle.
    .EXAMPLE
        Get-TTComputerReport
    .EXAMPLE
        Get-TTComputerReport -ComputerName PC01, PC02 | Format-Table ComputerName, Modele, OS, UptimeJours, Alertes
    .EXAMPLE
        Get-ADComputer -Filter * -SearchBase 'OU=Postes,DC=corp,DC=local' | Get-TTComputerReport -Html
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN', 'DNSHostName')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential,
        [switch]$Html
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $t = (Get-TTConfig).Thresholds
        $sb = {
            param($DiskWarn, $DiskCrit, $UptimeWarn, $DefDays)
            $os   = Get-CimInstance Win32_OperatingSystem
            $osi  = Get-TTcOSInfo
            $cs   = Get-CimInstance Win32_ComputerSystem
            $bios = Get-CimInstance Win32_BIOS
            $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
            $sys  = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
            $net  = Get-TTcNet | Where-Object { $_.Gateway } | Select-Object -First 1
            $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
                       (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
                       [bool](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue)
            $hf = Get-HotFix -ErrorAction SilentlyContinue | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1
            $bl = Get-TTcBitLocker
            $av = Get-TTcAntivirus

            $freePct = if ($sys.Size) { [math]::Round($sys.FreeSpace / $sys.Size * 100) } else { $null }
            $uptime  = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1)
            $alerts = @()
            if ($null -ne $freePct -and $freePct -lt $DiskCrit) { $alerts += "Disque $env:SystemDrive critique ($freePct %)" }
            elseif ($null -ne $freePct -and $freePct -lt $DiskWarn) { $alerts += "Disque $env:SystemDrive bas ($freePct %)" }
            if ($uptime -gt $UptimeWarn) { $alerts += "Pas redémarré depuis $uptime j" }
            if ($pending) { $alerts += 'Redémarrage en attente' }
            if ($bl -eq 'Off') { $alerts += 'BitLocker inactif' }
            if ($av) {
                if (-not $av.TempsReel) { $alerts += "Protection temps réel désactivée ($($av.Produit))" }
                if ($av.SignaturesJours -gt $DefDays) { $alerts += "Signatures antivirus anciennes ($($av.Produit))" }
            } else { $alerts += 'Aucun antivirus détecté' }
            if ($osi.Build -lt 10240) { $alerts += "Système hors support ($($osi.Caption))" }

            [PSCustomObject]@{
                ComputerName   = $env:COMPUTERNAME
                Utilisateur    = $cs.UserName
                Fabricant      = $cs.Manufacturer
                Modele         = $cs.Model
                NumeroSerie    = $bios.SerialNumber
                OS             = $osi.Caption
                Version        = $osi.Version
                Build          = '{0}.{1}' -f $osi.Build, $osi.UBR
                Edition        = $osi.Edition
                PowerShell     = $osi.PSVersion
                Processeur     = ($cpu.Name -replace '\s+', ' ').Trim()
                RAMGo          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
                DisqueGo       = [math]::Round($sys.Size / 1GB)
                LibreGo        = [math]::Round($sys.FreeSpace / 1GB, 1)
                LibrePct       = $freePct
                IPv4           = ($net.IPv4 -join ', ')
                MAC            = $net.MAC
                Passerelle     = ($net.Gateway -join ', ')
                DNS            = ($net.DNS -join ', ')
                Domaine        = $cs.Domain
                DernierBoot    = $os.LastBootUpTime
                UptimeJours    = $uptime
                RebootAttente  = $pending
                DernierKB      = $hf.HotFixID
                DernierKBDate  = $hf.InstalledOn
                BitLocker      = $bl
                Antivirus      = if ($av) { '{0} ({1})' -f $av.Produit, $(if ($av.TempsReel) { 'actif' } else { 'inactif' }) } else { 'Aucun détecté' }
                SignaturesJours = if ($av) { $av.SignaturesJours } else { $null }
                Alertes        = $alerts -join ' | '
            }
        }
        $res = Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential `
            -ArgumentList $t.DiskFreePercentWarning, $t.DiskFreePercentCritical, $t.UptimeDaysWarning, $t.DefenderSignatureDays
        Write-TTLog -Message "Fiche poste : $($all -join ', ')" -Target ($all -join ',')
        if ($Html) {
            $sections = [ordered]@{ 'Postes' = $res; 'Postes en alerte' = @($res | Where-Object Alertes | Select-Object ComputerName, Utilisateur, Alertes) }
            Export-TTReport -Title 'Inventaire des postes' -Sections $sections -BaseName 'Inventaire' -Open | Out-Null
        }
        $res
    }
}

function Get-TTInstalledSoftware {
    <#
    .SYNOPSIS
        Logiciels installés (machine 64/32 bits et profils utilisateurs), sans Win32_Product.
    .EXAMPLE
        Get-TTInstalledSoftware -Name '*Office*'
    .EXAMPLE
        Get-TTInstalledSoftware -ComputerName PC01, PC02 -Name '*Chrome*' | Select-Object ComputerName, Nom, Version
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('CN', 'DNSHostName')][string[]]$ComputerName = $env:COMPUTERNAME,
        [Alias('Filter')][string]$Name = '*',
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($Pattern)
            $u = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
            $keys = @("HKLM:\$u", "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*", "Registry::HKEY_USERS\*\$u")
            Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
                Where-Object { $_.DisplayName -and $_.DisplayName -like $Pattern -and -not $_.SystemComponent -and -not $_.ParentKeyName } |
                ForEach-Object {
                    $date = $null
                    if ($_.InstallDate -match '^\d{8}$') { $date = [datetime]::ParseExact($_.InstallDate, 'yyyyMMdd', $null) }
                    [PSCustomObject]@{
                        ComputerName = $env:COMPUTERNAME
                        Nom          = $_.DisplayName
                        Version      = $_.DisplayVersion
                        Editeur      = $_.Publisher
                        InstalleLe   = $date
                        Portee       = if ($_.PSPath -like '*HKEY_USERS*') { 'Utilisateur' } elseif ($_.PSPath -like '*WOW6432Node*') { '32 bits' } else { '64 bits' }
                        Desinstall   = if ($_.QuietUninstallString) { $_.QuietUninstallString } else { $_.UninstallString }
                    }
                } | Sort-Object Nom -Unique
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $Name -Credential $Credential
    }
}

function Get-TTDiskSpace {
    <#
    .SYNOPSIS
        Espace libre des disques locaux, avec état OK / AVERT / KO selon les seuils.
    .EXAMPLE
        Get-TTDiskSpace -ComputerName (Get-Content .\postes.txt) | Where-Object Resultat -ne 'OK'
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $t = (Get-TTConfig).Thresholds
        $sb = {
            param($Warn, $Crit)
            Get-TTcVolume | ForEach-Object {
                $pct = [math]::Round($_.Free / $_.Size * 100)
                [PSCustomObject]@{
                    ComputerName = $env:COMPUTERNAME
                    Lecteur      = $_.Letter
                    Nom          = $_.Label
                    TailleGo     = [math]::Round($_.Size / 1GB, 1)
                    LibreGo      = [math]::Round($_.Free / 1GB, 1)
                    LibrePct     = $pct
                    Sante        = $_.Health
                    Resultat     = if ($pct -lt $Crit) { 'KO' } elseif ($pct -lt $Warn) { 'AVERT' } else { 'OK' }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $t.DiskFreePercentWarning, $t.DiskFreePercentCritical -Credential $Credential
    }
}

function Test-TTPendingReboot {
    <#
    .SYNOPSIS
        Indique si un redémarrage est en attente, et pourquoi.
    .EXAMPLE
        Test-TTPendingReboot -ComputerName PC01, PC02 | Where-Object EnAttente
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            $r = @()
            if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $r += 'Composants Windows (CBS)' }
            if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $r += 'Windows Update' }
            if (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue) { $r += 'Fichiers à remplacer' }
            $a = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ActiveComputerName' -ErrorAction SilentlyContinue).ComputerName
            $p = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' -ErrorAction SilentlyContinue).ComputerName
            if ($a -and $p -and $a -ne $p) { $r += 'Renommage du poste' }
            if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Updates\UpdateExeVolatile') { $r += 'Mise à jour en cours' }
            [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; EnAttente = ($r.Count -gt 0); Raisons = $r -join ', ' }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTLocalAdmin {
    <#
    .SYNOPSIS
        Membres du groupe Administrateurs local (quelle que soit la langue), avec contrôle de la liste autorisée.
    .DESCRIPTION
        Contourne le bug de Get-LocalGroupMember avec les SID orphelins (repli ADSI).
        La liste autorisée vient de la configuration (LocalAdmin.Allowed, jokers acceptés).
    .EXAMPLE
        Get-TTLocalAdmin -ComputerName PC01, PC02 | Where-Object -not Autorise
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            $sid = 'S-1-5-32-544'
            try {
                Get-LocalGroupMember -SID $sid -ErrorAction Stop | ForEach-Object {
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Membre = $_.Name; Type = [string]$_.ObjectClass; Source = [string]$_.PrincipalSource }
                }
            } catch {
                $g = ([Security.Principal.SecurityIdentifier]$sid).Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
                ([ADSI]"WinNT://./$g,group").Invoke('Members') | ForEach-Object {
                    $path = $_.GetType().InvokeMember('ADsPath', 'GetProperty', $null, $_, $null)
                    $cls  = $_.GetType().InvokeMember('Class', 'GetProperty', $null, $_, $null)
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Membre = (($path -replace '^WinNT://', '') -replace '/', '\'); Type = $cls; Source = 'ADSI' }
                }
            }
        }
        $allowed = @((Get-TTConfig).LocalAdmin.Allowed)
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential | ForEach-Object {
            $short = ($_.Membre -split '\\')[-1]
            $ok = $false
            foreach ($a in $allowed) { if ($short -like $a) { $ok = $true; break } }
            $_ | Add-Member -NotePropertyName Autorise -NotePropertyValue $ok -PassThru
        }
    }
}

function Get-TTLoggedOnUser {
    <#
    .SYNOPSIS
        Sessions ouvertes (console et bureau à distance), via quser.
    .EXAMPLE
        Get-TTLoggedOnUser -ComputerName PC02
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            if (-not (Get-Command quser.exe -ErrorAction SilentlyContinue)) {
                # Éditions Famille : pas de quser, seulement l'utilisateur de la console
                $u = (Get-CimInstance Win32_ComputerSystem).UserName
                if ($u) { return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Utilisateur = $u; Session = 'console'; Id = ''; Etat = 'Actif'; Inactivite = ''; Ouverture = ''; Courante = $false } }
                return
            }
            $lines = @(quser.exe 2>$null)
            foreach ($l in ($lines | Select-Object -Skip 1)) {
                $parts = $l.Substring(1).Trim() -split '\s{2,}'
                if ($parts.Count -eq 5) { $parts = @($parts[0], '') + $parts[1..4] }   # session déconnectée : pas de nom de session
                if ($parts.Count -ge 6) {
                    [PSCustomObject]@{
                        ComputerName = $env:COMPUTERNAME
                        Utilisateur  = $parts[0]
                        Session      = $parts[1]
                        Id           = $parts[2]
                        Etat         = $parts[3]
                        Inactivite   = $parts[4]
                        Ouverture    = $parts[5]
                        Courante     = $l.StartsWith('>')
                    }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}
