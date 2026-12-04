function Invoke-TTGpUpdate {
    <#
    .SYNOPSIS
        Force l'application des stratégies de groupe sur un ou plusieurs postes.
    .DESCRIPTION
        Si la console GPMC est installée, utilise Invoke-GPUpdate : stratégies ordinateur ET
        utilisateurs connectés (via une tâche planifiée sur le poste ; règles de pare-feu
        « Gestion à distance des tâches planifiées » nécessaires).
        Sinon, gpupdate /target:computer via WinRM : à distance, gpupdate /target:user
        s'appliquerait à la session du technicien, pas à celle de l'utilisateur.
    .EXAMPLE
        Invoke-TTGpUpdate -ComputerName PC07
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        if (-not $PSCmdlet.ShouldProcess(($all -join ', '), 'Appliquer les stratégies de groupe')) { return }
        $useGpmc = [bool](Get-Command Invoke-GPUpdate -ErrorAction SilentlyContinue)
        foreach ($c in $all) {
            if ($useGpmc -and -not (Test-TTLocalComputer $c)) {
                try {
                    Invoke-GPUpdate -Computer $c -Force -RandomDelayInMinutes 0 -ErrorAction Stop
                    [PSCustomObject]@{ ComputerName = $c; Methode = 'Invoke-GPUpdate (ordinateur + utilisateurs)'; Resultat = 'OK' }
                } catch {
                    Write-TTLog -Level Warning -Target $c -Message "Invoke-GPUpdate : $($_.Exception.Message)"
                    [PSCustomObject]@{ ComputerName = $c; Methode = 'Invoke-GPUpdate'; Resultat = 'KO' }
                }
            } else {
                $sb = {
                    $o = gpupdate.exe /target:computer /force /wait:120 2>&1
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Methode = 'gpupdate /target:computer'; Resultat = $(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'KO' }); Detail = (($o | Where-Object { $_ -match '\S' }) -join ' ') }
                }
                Invoke-TTCommand -ComputerName $c -ScriptBlock $sb -Credential $Credential
            }
        }
        Write-TTLog -Level Action -Target ($all -join ',') -Message 'Mise à jour des stratégies de groupe'
    }
}

function Get-TTGpResult {
    <#
    .SYNOPSIS
        Résumé lisible des stratégies appliquées ou refusées sur un poste, et pourquoi.
    .DESCRIPTION
        Analyse le rapport XML de gpresult : GPO appliquées, refusées (droits, filtre WMI,
        désactivée, lien désactivé, vide), plus les erreurs de traitement des dernières 24 h
        du journal GroupPolicy. -UserName ajoute la partie utilisateur (l'utilisateur doit
        avoir déjà ouvert une session sur le poste).
    .EXAMPLE
        Get-TTGpResult -ComputerName PC07
    .EXAMPLE
        Get-TTGpResult -ComputerName PC07 -UserName CORP\marie.dupont | Where-Object Statut -ne 'Appliquée'
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string]$ComputerName = $env:COMPUTERNAME,
        [string]$UserName,
        [switch]$IncludeEvents,
        [pscredential]$Credential
    )
    $sb = {
        param($User, $Events)
        $file = Join-Path $env:TEMP ("tt_gpresult_{0}.xml" -f [guid]::NewGuid().ToString('N'))
        $arguments = if ($User) { @('/user', $User, '/scope', 'user', '/x', $file, '/f') } else { @('/scope', 'computer', '/x', $file, '/f') }
        $null = & gpresult.exe @arguments 2>&1
        if (-not (Test-Path $file)) {
            [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Portee = $(if ($User) { 'Utilisateur' } else { 'Ordinateur' }); GPO = '-'; Statut = 'KO'; Raison = 'gpresult a échoué (droits admin, ou utilisateur jamais connecté sur ce poste)'; OU = ''; Ordre = $null }
            return
        }
        [xml]$x = Get-Content -LiteralPath $file -Raw
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        $scope = if ($User) { 'UserResults' } else { 'ComputerResults' }
        $gpos = $x.SelectNodes("//*[local-name()='$scope']/*[local-name()='GPO']")
        foreach ($g in $gpos) {
            $val = { param($n) $node = $g.SelectSingleNode("*[local-name()='$n']"); if ($node) { $node.InnerText } }
            $link = $g.SelectSingleNode("*[local-name()='Link']")
            $linkVal = { param($n) if ($link) { $node = $link.SelectSingleNode("*[local-name()='$n']"); if ($node) { $node.InnerText } } }
            $raison = ''
            $statut = 'Appliquée'
            if ((& $val 'AccessDenied') -eq 'true') { $statut = 'Refusée'; $raison = 'Droits : le compte n''a pas « Appliquer la stratégie de groupe » (filtrage de sécurité)' }
            elseif ((& $val 'FilterAllowed') -eq 'false') { $statut = 'Refusée'; $raison = "Filtre WMI non vérifié : $(& $val 'FilterName')" }
            elseif ((& $val 'Enabled') -eq 'false') { $statut = 'Refusée'; $raison = 'Partie de la GPO désactivée' }
            elseif ((& $linkVal 'Enabled') -eq 'false') { $statut = 'Refusée'; $raison = 'Lien désactivé' }
            elseif ((& $val 'IsValid') -eq 'false') { $statut = 'Refusée'; $raison = 'GPO invalide ou inaccessible (SYSVOL ?)' }
            elseif ((& $linkVal 'AppliedOrder') -eq '0') { $statut = 'Non appliquée'; $raison = 'GPO vide pour cette partie ou remplacée' }
            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME
                Portee       = if ($User) { "Utilisateur $User" } else { 'Ordinateur' }
                GPO          = & $val 'Name'
                Statut       = $statut
                Raison       = $raison
                OU           = & $linkVal 'SOMPath'
                Ordre        = & $linkVal 'AppliedOrder'
            }
        }
        if ($Events) {
            Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-GroupPolicy/Operational'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-1) } -MaxEvents 20 -ErrorAction SilentlyContinue |
                ForEach-Object {
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Portee = 'Journal'; GPO = "Événement $($_.Id)"; Statut = 'Erreur'; Raison = ($_.Message -split "`n")[0]; OU = ''; Ordre = $_.TimeCreated }
                }
        }
    }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $UserName, $IncludeEvents.IsPresent -Credential $Credential |
        Sort-Object Portee, Statut, Ordre
    Write-TTLog -Message 'Résultat des stratégies de groupe' -Target $ComputerName
}
