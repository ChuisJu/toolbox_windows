function Connect-TTRemote {
    <#
    .SYNOPSIS
        Ouvre l'outil graphique adapté vers un poste : bureau à distance, assistance, C$, gestion, journaux, services.
    .DESCRIPTION
        Rdp        : mstsc /v:poste
        Assistance : msra /offerra poste (proposition d'assistance, l'utilisateur accepte)
        Explorer   : \\poste\c$
        Gestion    : compmgmt.msc /computer:poste
        Journaux   : eventvwr poste
        Services   : services.msc /computer:poste
    .EXAMPLE
        Connect-TTRemote PC07 -Mode Assistance
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)][string]$ComputerName,
        [ValidateSet('Rdp', 'Assistance', 'Explorer', 'Gestion', 'Journaux', 'Services')][string]$Mode = 'Rdp'
    )
    switch ($Mode) {
        'Rdp'        { Start-Process mstsc.exe -ArgumentList "/v:$ComputerName" }
        'Assistance' { Start-Process msra.exe -ArgumentList "/offerra $ComputerName" }
        'Explorer'   { Start-Process explorer.exe -ArgumentList "\\$ComputerName\c$" }
        'Gestion'    { Start-Process compmgmt.msc -ArgumentList "/computer:$ComputerName" }
        'Journaux'   { Start-Process eventvwr.exe -ArgumentList $ComputerName }
        'Services'   { Start-Process services.msc -ArgumentList "/computer:$ComputerName" }
    }
    Write-TTLog -Level Action -Target $ComputerName -Message "Connexion $Mode"
}

function Send-TTWakeOnLan {
    <#
    .SYNOPSIS
        Allume des postes à distance (Wake-on-LAN) à partir de leur adresse MAC.
    .DESCRIPTION
        Accepte le pipeline d'un inventaire (propriété MAC de Get-TTComputerReport ou d'un CSV).
        Le Wake-on-LAN doit être activé dans le BIOS et la carte réseau ; le paquet de diffusion
        ne traverse pas les routeurs : lancer depuis le même réseau, ou préciser -Broadcast.
    .EXAMPLE
        Send-TTWakeOnLan -MacAddress 00-1A-2B-3C-4D-5E
    .EXAMPLE
        Import-Csv .\Inventaire.csv -Delimiter ';' | Send-TTWakeOnLan -Broadcast 192.168.20.255
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('MAC')][string[]]$MacAddress,
        [string]$Broadcast = '255.255.255.255',
        [int]$Port = 9
    )
    begin { $udp = New-Object Net.Sockets.UdpClient; $udp.EnableBroadcast = $true }
    process {
        foreach ($m in ($MacAddress -split ',\s*')) {
            $clean = $m -replace '[^0-9A-Fa-f]', ''
            if ($clean.Length -ne 12) { Write-Warning "Adresse MAC invalide : $m"; continue }
            $mac = [byte[]](0..5 | ForEach-Object { [Convert]::ToByte($clean.Substring($_ * 2, 2), 16) })
            $packet = [byte[]]((@(0xFF) * 6) + ($mac * 16))
            [void]$udp.Send($packet, $packet.Length, $Broadcast, $Port)
            Write-TTLog -Level Action -Target $m -Message "Wake-on-LAN envoyé ($Broadcast)"
            [PSCustomObject]@{ MAC = $m; Broadcast = $Broadcast; Envoye = $true }
        }
    }
    end { $udp.Close() }
}

function Copy-TTFileToComputer {
    <#
    .SYNOPSIS
        Copie des fichiers ou dossiers vers plusieurs postes via WinRM (sans partage administratif).
    .EXAMPLE
        Copy-TTFileToComputer -Path .\Outils\* -Destination C:\Temp\Outils -ComputerName PC07, PC08
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string[]]$Path,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        foreach ($c in $all) {
            if (-not $PSCmdlet.ShouldProcess($c, "Copier $($Path -join ', ') vers $Destination")) { continue }
            try {
                $p = @{ ComputerName = $c; ErrorAction = 'Stop' }
                if ($Credential) { $p.Credential = $Credential }
                $s = New-PSSession @p
                Invoke-Command -Session $s -ScriptBlock { param($d) New-Item -Path $d -ItemType Directory -Force | Out-Null } -ArgumentList $Destination
                Copy-Item -Path $Path -Destination $Destination -ToSession $s -Recurse -Force -ErrorAction Stop
                Remove-PSSession $s
                Write-TTLog -Level Action -Target $c -Message "Copie vers $Destination : $($Path -join ', ')"
                [PSCustomObject]@{ ComputerName = $c; Destination = $Destination; Resultat = 'OK' }
            } catch {
                Write-TTLog -Level Warning -Target $c -Message "Copie impossible : $($_.Exception.Message)"
                [PSCustomObject]@{ ComputerName = $c; Destination = $Destination; Resultat = "KO : $($_.Exception.Message)" }
            }
        }
    }
}

function Invoke-TTScript {
    <#
    .SYNOPSIS
        Exécute un script .ps1 sur plusieurs postes en parallèle, avec trace (empreinte SHA256 du script) et rapport.
    .DESCRIPTION
        Le script est lu localement puis envoyé : il n'a pas besoin d'exister sur les postes.
        Chaque objet renvoyé est complété par ComputerName. -Report produit un CSV dans le dossier des rapports.
    .EXAMPLE
        Invoke-TTScript -Path .\Verif-Antivirus.ps1 -ComputerName (Get-Content .\postes.txt) -Report
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName,
        [object[]]$ArgumentList = @(),
        [switch]$Report,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $code = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
        if (-not $PSCmdlet.ShouldProcess(($all -join ', '), "Exécuter $Path (SHA256 $($hash.Substring(0, 12))…)")) { return }
        $sb = [scriptblock]::Create($code)
        $p = @{ ComputerName = $all; ScriptBlock = $sb; ArgumentList = $ArgumentList; ErrorAction = 'SilentlyContinue'; ErrorVariable = 'errs'; ThrottleLimit = [int](Get-TTConfig).Remote.ThrottleLimit }
        if ($Credential) { $p.Credential = $Credential }
        $res = @(Invoke-Command @p | ForEach-Object {
            if ($_ -is [psobject] -and $_.PSObject.Properties['PSComputerName'] -and -not ($_ -is [string] -or $_ -is [ValueType])) {
                $_ | Add-Member -NotePropertyName ComputerName -NotePropertyValue $_.PSComputerName -Force -PassThru
            } else { [PSCustomObject]@{ ComputerName = $_.PSComputerName; Sortie = "$_" } }
        } | Select-Object * -ExcludeProperty PSComputerName, RunspaceId, PSShowComputerName)
        foreach ($e in $errs) { Write-TTLog -Level Warning -Target "$($e.TargetObject)" -Message "Script $Path : $($e.Exception.Message)" }
        Write-TTLog -Level Action -Target ($all -join ',') -Message "Script exécuté : $Path (SHA256 $hash)"
        if ($Report -and $res) {
            $dir = Expand-TTPath -Path (Get-TTConfig).ReportPath -Create
            $f = Join-Path $dir ('Script_{0}_{1}.csv' -f [IO.Path]::GetFileNameWithoutExtension($Path), (Get-Date -Format 'yyyyMMdd_HHmm'))
            $res | Export-Csv -LiteralPath $f -NoTypeInformation -Delimiter ';' -Encoding UTF8
            Write-Host "Rapport : $f" -ForegroundColor Cyan
        }
        $res
    }
}
