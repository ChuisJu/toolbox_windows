function ConvertTo-TTAscii {
    # Minuscules, sans accent ni ligature, uniquement a-z 0-9 . -
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    if ($Text -match 'Ã|Â') { Write-Warning "Encodage suspect : '$Text' (fichier ou CSV lu en ANSI ?)" }
    $t = $Text.ToLower()
    $map = @{ 'œ' = 'oe'; 'æ' = 'ae'; 'ß' = 'ss'; 'ø' = 'o'; 'ł' = 'l'; 'đ' = 'd' }
    foreach ($k in $map.Keys) { $t = $t.Replace($k, $map[$k]) }
    $t = $t.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', ''
    $t = $t -replace "[\s'’``]", '' -replace '[^a-z0-9.\-]', ''
    return $t.Trim('.', '-')
}

function ConvertTo-TTLogin {
    <#
    .SYNOPSIS
        Fabrique un login normalisé (sans accent, ligature, espace ni apostrophe) selon le format de la configuration.
    .DESCRIPTION
        Jetons du format : {prenom} {nom} {p} (initiale du prénom) {n} (initiale du nom).
        Longueur limitée à AD.LoginMaxLength (20 par défaut, limite du sAMAccountName).
    .EXAMPLE
        ConvertTo-TTLogin -Prenom 'Hélène' -Nom "D'Arc"                 # helene.darc
    .EXAMPLE
        ConvertTo-TTLogin -Prenom 'Marie' -Nom 'Dupont' -Format '{p}{nom}'  # mdupont
    #>
    param(
        [Parameter(Mandatory)][string]$Prenom,
        [Parameter(Mandatory)][string]$Nom,
        [string]$Format,
        [int]$MaxLength
    )
    $cfg = Get-TTConfig
    if (-not $Format)    { $Format = $cfg.AD.LoginFormat }
    if (-not $MaxLength) { $MaxLength = [int]$cfg.AD.LoginMaxLength }
    $p = ConvertTo-TTAscii $Prenom
    $n = ConvertTo-TTAscii $Nom
    $login = $Format.Replace('{prenom}', $p).Replace('{nom}', $n)
    $login = $login.Replace('{p}', $(if ($p) { $p.Substring(0, 1) } else { '' }))
    $login = $login.Replace('{n}', $(if ($n) { $n.Substring(0, 1) } else { '' }))
    if ($login.Length -gt $MaxLength) { $login = $login.Substring(0, $MaxLength) }
    return $login.Trim('.', '-')
}

function Format-TTDisplayName {
    param([string]$Prenom, [string]$Nom)
    $fmt = (Get-TTConfig).AD.DisplayNameFormat
    $prenomCap = (Get-Culture).TextInfo.ToTitleCase($Prenom.ToLower())
    return $fmt.Replace('{Prenom}', $prenomCap).Replace('{NOM}', $Nom.ToUpper()).Replace('{Nom}', $Nom).Replace('{prenom}', $Prenom)
}

function New-TTPassword {
    <#
    .SYNOPSIS
        Génère un mot de passe aléatoire robuste (générateur cryptographique, sans caractères ambigus).
    .DESCRIPTION
        Au moins une majuscule, une minuscule, un chiffre et un caractère spécial.
        Jeux de caractères et longueur par défaut : section Password de la configuration.
    .EXAMPLE
        New-TTPassword
    .EXAMPLE
        New-TTPassword -Length 20 | Set-Clipboard
    #>
    param([int]$Length, [switch]$AsSecureString)
    $pc = (Get-TTConfig).Password
    if (-not $Length) { $Length = [int]$pc.Length }
    if ($Length -lt 8) { $Length = 8 }
    $sets = @($pc.Upper, $pc.Lower, $pc.Digits, $pc.Special) | Where-Object { $_ }
    $all = -join $sets
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $byte = New-Object byte[] 4
    $pick = {
        param([string]$s)
        $rng.GetBytes($byte)
        $s[[BitConverter]::ToUInt32($byte, 0) % $s.Length]
    }
    $chars = New-Object System.Collections.Generic.List[char]
    foreach ($s in $sets) { $chars.Add((& $pick $s)) }
    while ($chars.Count -lt $Length) { $chars.Add((& $pick $all)) }
    # Mélange de Fisher-Yates
    for ($i = $chars.Count - 1; $i -gt 0; $i--) {
        $rng.GetBytes($byte)
        $j = [BitConverter]::ToUInt32($byte, 0) % ($i + 1)
        $tmp = $chars[$i]; $chars[$i] = $chars[$j]; $chars[$j] = $tmp
    }
    $rng.Dispose()
    $pwd = -join $chars
    if ($AsSecureString) { return (ConvertTo-SecureString $pwd -AsPlainText -Force) }
    return $pwd
}

function Get-TTCNFromDN {
    param([string]$DistinguishedName)
    if ($DistinguishedName -match '^CN=((?:[^,\\]|\\.)+),') { return ($Matches[1] -replace '\\(.)', '$1') }
    return $DistinguishedName
}
