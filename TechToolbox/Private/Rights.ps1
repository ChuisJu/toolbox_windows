function ConvertTo-TTFileRight {
    # Convertit un masque d'accès (droits génériques compris) en droits NTFS spécifiques
    param([int64]$Mask)
    $m = $Mask
    if ($m -lt 0) { $m += [int64]4294967296 }                             # masque 32 bits non signé
    $r = $m -band 0x01FFFFFF
    if ($m -band 0x10000000) { $r = $r -bor 0x1F01FF }                    # GENERIC_ALL
    if ($m -band [int64]2147483648) { $r = $r -bor 0x120089 }             # GENERIC_READ
    if ($m -band 0x40000000) { $r = $r -bor 0x120116 }                    # GENERIC_WRITE
    if ($m -band 0x20000000) { $r = $r -bor 0x1200A0 }                    # GENERIC_EXECUTE
    return [int64]$r
}

function Get-TTRightsLabel {
    # Libellé lisible d'un masque de droits NTFS effectif
    param([int64]$Mask)
    $full = 0x1F01FF; $modify = 0x1301BF; $rx = 0x1200A9; $read = 0x120089; $write = 0x100116
    if (($Mask -band $full) -eq $full) { return 'Contrôle total' }
    if (($Mask -band $modify) -eq $modify) { return 'Modification' }
    $parts = @()
    if (($Mask -band $rx) -eq $rx) { $parts += 'Lecture et exécution' }
    elseif (($Mask -band $read) -eq $read) { $parts += 'Lecture' }
    elseif ($Mask -band 0x1) { $parts += 'Liste du dossier' }
    if (($Mask -band $write) -eq $write) { $parts += 'Écriture' }
    elseif ($Mask -band 0x6) { $parts += 'Création de fichiers/dossiers' }
    if ($Mask -band 0x10000) { $parts += 'Suppression' }
    if ($parts.Count -eq 0) { return 'Aucun accès' }
    return $parts -join ' + '
}

function Get-TTShareRightsLabel {
    param([string[]]$AllowRights, [string[]]$DenyRights)
    $order = @{ 'Full' = 3; 'Change' = 2; 'Read' = 1 }
    $best = ($AllowRights | ForEach-Object { $order["$_"] } | Measure-Object -Maximum).Maximum
    $deny = ($DenyRights | ForEach-Object { $order["$_"] } | Measure-Object -Maximum).Maximum
    if ($deny -and $deny -ge 1) { return 'Refusé' }
    switch ([int]$best) { 3 { 'Contrôle total' } 2 { 'Modification' } 1 { 'Lecture' } default { 'Aucun accès' } }
}
