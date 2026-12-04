function Clear-TTTempFile {
    <#
    .SYNOPSIS
        Nettoie les fichiers temporaires (Windows, profils, cache Windows Update, corbeille).
    .DESCRIPTION
        Ne supprime que les fichiers plus anciens que -OlderThanDays (défaut : configuration).
        -WhatIf calcule l'espace récupérable sans rien supprimer, y compris à distance.
    .EXAMPLE
        Clear-TTTempFile -WhatIf
    .EXAMPLE
        Clear-TTTempFile -ComputerName PC07 -IncludeUpdateCache -IncludeRecycleBin
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [int]$OlderThanDays,
        [switch]$IncludeUpdateCache,
        [switch]$IncludeRecycleBin,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        if (-not $OlderThanDays) { $OlderThanDays = [int](Get-TTConfig).Thresholds.TempFileAgeDays }
        $simulate = -not $PSCmdlet.ShouldProcess(($all -join ', '), "Supprimer les fichiers temporaires de plus de $OlderThanDays jours")
        $sb = {
            param($Days, $Simulate, $UpdateCache, $RecycleBin)
            $limit = (Get-Date).AddDays(-$Days)
            $targets = @("$env:SystemRoot\Temp") + @(Get-ChildItem 'C:\Users' -Directory -ErrorAction SilentlyContinue |
                ForEach-Object { Join-Path $_.FullName 'AppData\Local\Temp' } | Where-Object { Test-Path $_ })
            if ($UpdateCache) { $targets += "$env:SystemRoot\SoftwareDistribution\Download" }
            foreach ($t in $targets) {
                $files = @(Get-ChildItem -LiteralPath $t -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object LastWriteTime -lt $limit)
                $size = ($files | Measure-Object Length -Sum).Sum
                $deleted = 0
                if (-not $Simulate) {
                    foreach ($f in $files) {
                        try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $deleted++ } catch { }
                    }
                }
                [PSCustomObject]@{
                    ComputerName = $env:COMPUTERNAME
                    Dossier      = $t
                    Fichiers     = $files.Count
                    Supprimes    = if ($Simulate) { 'simulation' } else { $deleted }
                    Mo           = [math]::Round($size / 1MB, 1)
                }
            }
            if ($RecycleBin -and -not $Simulate) {
                if (Test-TTcCommand Clear-RecycleBin) { Clear-RecycleBin -Force -ErrorAction SilentlyContinue; $st = 'vidée' }
                else { Get-ChildItem "$env:SystemDrive\`$Recycle.Bin" -Force -ErrorAction SilentlyContinue | Get-ChildItem -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; $st = 'vidée (méthode Windows 7)' }
                [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Dossier = 'Corbeille'; Fichiers = $null; Supprimes = $st; Mo = $null }
            }
        }
        $res = Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $OlderThanDays, $simulate, $IncludeUpdateCache.IsPresent, $IncludeRecycleBin.IsPresent -Credential $Credential
        $total = [math]::Round((($res | Measure-Object Mo -Sum).Sum), 1)
        if (-not $simulate) { Write-TTLog -Level Action -Target ($all -join ',') -Message "Nettoyage des temporaires : $total Mo" }
        $res
        Write-Host ("Total {0} : {1} Mo" -f $(if ($simulate) { 'récupérable' } else { 'traité' }), $total) -ForegroundColor Cyan
    }
}

function Repair-TTPrintSpooler {
    <#
    .SYNOPSIS
        Débloque l'impression : arrêt du spouleur, purge des travaux bloqués, redémarrage.
    .EXAMPLE
        Repair-TTPrintSpooler -ComputerName PC07
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        if (-not $PSCmdlet.ShouldProcess(($all -join ', '), 'Purger la file d''impression et redémarrer le spouleur')) { return }
        $sb = {
            $dir = "$env:SystemRoot\System32\spool\PRINTERS"
            Stop-Service Spooler -Force -ErrorAction Stop
            $files = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue)
            $files | Remove-Item -Force -ErrorAction SilentlyContinue
            Start-Service Spooler -ErrorAction Stop
            [PSCustomObject]@{
                ComputerName   = $env:COMPUTERNAME
                FichiersPurges = $files.Count
                Spouleur       = [string](Get-Service Spooler).Status
                Imprimantes    = @(Get-TTcPrinter).Count
            }
        }
        $res = Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
        Write-TTLog -Level Action -Target ($all -join ',') -Message 'Spouleur réparé'
        $res
    }
}

function Reset-TTWindowsUpdate {
    <#
    .SYNOPSIS
        Réinitialise les composants Windows Update (mises à jour bloquées, erreurs 0x8024xxxx).
    .DESCRIPTION
        Arrête wuauserv, bits, cryptsvc et msiserver, renomme SoftwareDistribution et catroot2
        (sauvegarde horodatée, pas de suppression), puis redémarre les services.
    .EXAMPLE
        Reset-TTWindowsUpdate -ComputerName PC07 -Confirm:$false
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        if (-not $PSCmdlet.ShouldProcess(($all -join ', '), 'Réinitialiser Windows Update')) { return }
        $sb = {
            $svc = 'wuauserv', 'bits', 'cryptsvc', 'msiserver'
            $stamp = Get-Date -Format 'yyyyMMddHHmm'
            Stop-Service $svc -Force -ErrorAction SilentlyContinue
            $renamed = @()
            foreach ($d in "$env:SystemRoot\SoftwareDistribution", "$env:SystemRoot\System32\catroot2") {
                if (Test-Path -LiteralPath $d) {
                    try { Rename-Item -LiteralPath $d -NewName ("{0}.old_{1}" -f (Split-Path $d -Leaf), $stamp) -ErrorAction Stop; $renamed += (Split-Path $d -Leaf) }
                    catch { $renamed += "$(Split-Path $d -Leaf) (échec : $($_.Exception.Message))" }
                }
            }
            Start-Service 'cryptsvc', 'bits', 'wuauserv' -ErrorAction SilentlyContinue
            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME
                Renommes     = $renamed -join ', '
                Services     = (Get-Service $svc | ForEach-Object { "$($_.Name)=$($_.Status)" }) -join ' '
            }
        }
        $res = Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
        Write-TTLog -Level Action -Target ($all -join ',') -Message 'Windows Update réinitialisé'
        $res
    }
}

function Send-TTUserMessage {
    <#
    .SYNOPSIS
        Affiche un message à tous les utilisateurs connectés d'un ou plusieurs postes.
    .EXAMPLE
        Send-TTUserMessage -ComputerName PC07 -Message 'Intervention dans 10 minutes, enregistrez vos documents.'
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [Parameter(Mandatory)][string]$Message,
        [int]$Seconds = 300,
        [pscredential]$Credential
    )
    if (-not $PSCmdlet.ShouldProcess(($ComputerName -join ', '), "Message : $Message")) { return }
    $sb = {
        param($Text, $Sec)
        if (-not (Get-Command msg.exe -ErrorAction SilentlyContinue)) {
            return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Envoye = $false; Detail = 'msg.exe absent (édition Famille)' }
        }
        msg.exe * /TIME:$Sec $Text 2>$null
        [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Envoye = ($LASTEXITCODE -eq 0); Detail = '' }
    }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $Message, $Seconds -Credential $Credential
    Write-TTLog -Level Action -Target ($ComputerName -join ',') -Message "Message envoyé : $Message"
}

function Restart-TTComputer {
    <#
    .SYNOPSIS
        Redémarrage courtois : vérifie les sessions, prévient l'utilisateur, redémarre après un délai.
    .DESCRIPTION
        Utilise shutdown.exe /r /t : l'utilisateur voit une notification Windows et le compte à rebours.
        Annulation possible avec Stop-TTRestart.
    .EXAMPLE
        Restart-TTComputer -ComputerName PC07 -DelayMinutes 10
    .EXAMPLE
        Restart-TTComputer -ComputerName PC07, PC08 -DelayMinutes 0 -Force -Confirm:$false
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName,
        [ValidateRange(0, 1440)][int]$DelayMinutes = 5,
        [string]$Message = 'Votre poste va redémarrer pour maintenance. Enregistrez vos documents.',
        [switch]$Force,
        [pscredential]$Credential
    )
    $sessions = @(Get-TTLoggedOnUser -ComputerName $ComputerName -Credential $Credential)
    if ($sessions.Count -gt 0) {
        Write-Host 'Sessions ouvertes :' -ForegroundColor Yellow
        $sessions | Format-Table ComputerName, Utilisateur, Session, Etat, Inactivite -AutoSize | Out-Host
    }
    if (-not $PSCmdlet.ShouldProcess(($ComputerName -join ', '), "Redémarrer dans $DelayMinutes min")) { return }
    $sb = {
        param($Sec, $Text, $ForceIt)
        $arguments = @('/r', '/t', $Sec, '/c', $Text, '/d', 'p:0:0')
        if ($ForceIt) { $arguments += '/f' }
        & shutdown.exe @arguments
        [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Programme = ($LASTEXITCODE -eq 0); Heure = (Get-Date).AddSeconds($Sec) }
    }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList ($DelayMinutes * 60), $Message, $Force.IsPresent -Credential $Credential
    Write-TTLog -Level Action -Target ($ComputerName -join ',') -Message "Redémarrage programmé dans $DelayMinutes min"
}

function Stop-TTRestart {
    <#
    .SYNOPSIS
        Annule un redémarrage programmé (shutdown /a).
    .EXAMPLE
        Stop-TTRestart -ComputerName PC07
    #>
    [CmdletBinding()]
    param([Parameter(ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME, [pscredential]$Credential)
    $sb = { shutdown.exe /a 2>$null; [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Annule = ($LASTEXITCODE -eq 0) } }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -Credential $Credential
    Write-TTLog -Level Action -Target ($ComputerName -join ',') -Message 'Redémarrage annulé'
}
