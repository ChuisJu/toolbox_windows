function Test-TTNetwork {
    <#
    .SYNOPSIS
        Diagnostic réseau complet du poste local, du câble jusqu'au domaine et à Internet.
    .DESCRIPTION
        Carte active, passerelle, serveurs DNS, résolution, découverte des contrôleurs de domaine (SRV),
        ports du domaine, canal sécurisé, décalage horaire avec le DC (Kerberos), proxy, Internet,
        applications métier de la configuration (Network.ExtraTargets).
        Chaque test renvoie OK / AVERT / KO avec un conseil.
    .EXAMPLE
        Test-TTNetwork
    .EXAMPLE
        Test-TTNetwork -Html
    .EXAMPLE
        Test-TTNetwork | Where-Object Resultat -ne 'OK'
    #>
    [CmdletBinding()]
    param([switch]$Html)
    $cfg = (Get-TTConfig).Network
    $out = New-Object System.Collections.Generic.List[object]
    $add = {
        param($Test, $Cible, $Resultat, $Detail, $Conseil)
        $out.Add([PSCustomObject]@{ Test = $Test; Cible = $Cible; Resultat = $Resultat; Detail = $Detail; Conseil = $Conseil })
    }
    $port = {
        param($h, $p)
        try {
            $c = New-Object Net.Sockets.TcpClient
            $ok = $c.ConnectAsync($h, $p).Wait(2000) -and $c.Connected
            $c.Close(); $ok
        } catch { $false }
    }

    # 1. Carte réseau
    $cfgIp = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.NetAdapter.Status -eq 'Up' })
    if ($cfgIp.Count -eq 0) {
        & $add 'Carte réseau' '-' 'KO' 'Aucune carte connectée' 'Câble, Wi-Fi, carte désactivée (Get-NetAdapter)'
        return $out
    }
    $main = $cfgIp | Where-Object IPv4DefaultGateway | Select-Object -First 1
    if (-not $main) { $main = $cfgIp[0] }
    $ip = $main.IPv4Address.IPAddress | Select-Object -First 1
    & $add 'Carte réseau' $main.InterfaceAlias 'OK' ("{0} - {1}" -f $ip, $main.NetAdapter.LinkSpeed) ''
    if ($ip -like '169.254.*') { & $add 'Adresse IP' $ip 'KO' 'Adresse APIPA : pas de réponse DHCP' 'Vérifier le DHCP, le VLAN, la prise réseau' }

    # 2. Passerelle
    $gw = $main.IPv4DefaultGateway.NextHop | Select-Object -First 1
    if ($gw) {
        $r = Test-Connection -ComputerName $gw -Count 2 -Quiet -ErrorAction SilentlyContinue
        & $add 'Passerelle' $gw $(if ($r) { 'OK' } else { 'AVERT' }) $(if ($r) { 'Répond au ping' } else { 'Pas de réponse au ping' }) $(if ($r) { '' } else { 'Peut être normal (ICMP filtré) si la suite fonctionne' })
    } else {
        & $add 'Passerelle' '-' 'KO' 'Aucune passerelle par défaut' 'Configuration IP incomplète'
    }

    # 3. DNS
    $dnsServers = @($main.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object { $_.ServerAddresses })
    & $add 'Serveurs DNS' ($dnsServers -join ', ') $(if ($dnsServers) { 'OK' } else { 'KO' }) '' $(if ($dnsServers) { '' } else { 'Aucun serveur DNS configuré' })
    try {
        $res = Resolve-DnsName -Name $cfg.DnsTestName -ErrorAction Stop -QuickTimeout | Where-Object IPAddress | Select-Object -First 1
        & $add 'Résolution DNS' $cfg.DnsTestName 'OK' $res.IPAddress ''
    } catch {
        & $add 'Résolution DNS' $cfg.DnsTestName 'KO' $_.Exception.Message 'Clear-DnsClientCache, vérifier les serveurs DNS'
    }

    # 4. Domaine
    $cs = Get-CimInstance Win32_ComputerSystem
    if ($cs.PartOfDomain) {
        $domain = $cs.Domain
        $dcs = @()
        try {
            $dcs = @(Resolve-DnsName -Type SRV "_ldap._tcp.dc._msdcs.$domain" -ErrorAction Stop | Where-Object NameTarget | Sort-Object Priority | Select-Object -ExpandProperty NameTarget -Unique)
            & $add 'Contrôleurs de domaine (SRV)' $domain 'OK' ($dcs -join ', ') ''
        } catch {
            & $add 'Contrôleurs de domaine (SRV)' $domain 'KO' 'Enregistrement SRV introuvable' 'Le poste doit utiliser les DNS du domaine (pas de DNS public)'
        }
        if ($dcs) {
            $dc = $dcs[0]
            foreach ($p in $cfg.DomainPorts) {
                $ok = & $port $dc $p
                & $add "Port $p" $dc $(if ($ok) { 'OK' } else { 'KO' }) '' $(if ($ok) { '' } else { 'Pare-feu, VPN ou DC indisponible' })
            }
            $sc = try { Test-ComputerSecureChannel -ErrorAction Stop } catch { $null }
            if ($null -eq $sc) {
                & $add 'Canal sécurisé' $domain 'AVERT' 'Test impossible (Windows PowerShell 5.1 requis)' 'nltest /sc_verify:<domaine>'
            } else {
                & $add 'Canal sécurisé' $domain $(if ($sc) { 'OK' } else { 'KO' }) '' $(if ($sc) { '' } else { 'Test-ComputerSecureChannel -Repair -Credential DOMAINE\admin' })
            }
            $w = w32tm.exe /stripchart /computer:$dc /samples:1 /dataonly 2>$null
            $m = [regex]::Match(($w -join ' '), '([+-]\d+[\.,]\d+)s')
            if ($m.Success) {
                $off = [math]::Abs([double]($m.Groups[1].Value -replace ',', '.'))
                $st = if ($off -gt 300) { 'KO' } elseif ($off -gt $cfg.MaxTimeOffsetSeconds) { 'AVERT' } else { 'OK' }
                & $add 'Décalage horaire' $dc $st ('{0:N1} s' -f $off) $(if ($st -ne 'OK') { 'w32tm /resync /force (Kerberos échoue au-delà de 5 min)' } else { '' })
            }
        }
    } else {
        & $add 'Domaine' '-' 'AVERT' 'Poste hors domaine (groupe de travail)' ''
    }

    # 5. Proxy
    $ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    $wh = (netsh.exe winhttp show proxy) -join ' '
    $proxy = if ($ie.ProxyEnable -eq 1) { "Utilisateur : $($ie.ProxyServer)" } elseif ($ie.AutoConfigURL) { "PAC : $($ie.AutoConfigURL)" } else { 'Aucun (utilisateur)' }
    & $add 'Proxy' '-' 'OK' ("$proxy ; WinHTTP : " + $(if ($wh -match 'Direct') { 'direct' } else { 'configuré' })) ''

    # 6. Internet
    foreach ($t in $cfg.InternetTargets) {
        $ok = & $port $t 443
        & $add 'Internet (443)' $t $(if ($ok) { 'OK' } else { 'KO' }) '' $(if ($ok) { '' } else { 'Proxy, pare-feu ou filtrage' })
    }

    # 7. Applications métier
    foreach ($e in $cfg.ExtraTargets) {
        $ok = & $port $e.Host ([int]$e.Port)
        & $add "Appli : $($e.Name)" "$($e.Host):$($e.Port)" $(if ($ok) { 'OK' } else { 'KO' }) '' $(if ($ok) { '' } else { 'Serveur ou flux réseau à vérifier' })
    }

    $ko = @($out | Where-Object Resultat -eq 'KO').Count
    Write-TTLog -Message "Diagnostic réseau : $ko test(s) en échec"
    if ($Html) { Export-TTReport -Title "Diagnostic réseau $env:COMPUTERNAME" -Sections ([ordered]@{ 'Tests' = $out }) -BaseName "Reseau_$env:COMPUTERNAME" -NoCsv -Open | Out-Null }
    $out
}

function Repair-TTNetwork {
    <#
    .SYNOPSIS
        Réparation réseau du poste local : niveau Light (sans coupure durable) ou Full (redémarrage requis).
    .DESCRIPTION
        Light : vidage du cache DNS, réenregistrement DNS, renouvellement DHCP.
        Full  : Light + réinitialisation Winsock et pile TCP/IP (redémarrage nécessaire).
        À lancer sur le poste concerné : le renouvellement DHCP coupe une session distante.
    .EXAMPLE
        Repair-TTNetwork
    .EXAMPLE
        Repair-TTNetwork -Level Full -Confirm:$false
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param([ValidateSet('Light', 'Full')][string]$Level = 'Light')
    if (-not (Test-TTAdmin)) { throw 'Console administrateur requise.' }
    if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Réparation réseau ($Level)")) { return }
    $steps = @(
        @{ N = 'Vidage du cache DNS';      A = { Clear-DnsClientCache } }
        @{ N = 'Réenregistrement DNS';     A = { Register-DnsClient } }
        @{ N = 'Renouvellement DHCP';      A = { ipconfig.exe /release | Out-Null; ipconfig.exe /renew | Out-Null } }
    )
    if ($Level -eq 'Full') {
        $steps += @{ N = 'Réinitialisation Winsock'; A = { netsh.exe winsock reset | Out-Null } }
        $steps += @{ N = 'Réinitialisation TCP/IP';  A = { netsh.exe int ip reset | Out-Null } }
    }
    foreach ($s in $steps) {
        try { & $s.A; [PSCustomObject]@{ Etape = $s.N; Resultat = 'OK' } }
        catch { [PSCustomObject]@{ Etape = $s.N; Resultat = "KO : $($_.Exception.Message)" } }
    }
    Write-TTLog -Level Action -Message "Réparation réseau $Level"
    if ($Level -eq 'Full') { Write-Warning 'Redémarrage nécessaire pour terminer la réinitialisation.' }
}
