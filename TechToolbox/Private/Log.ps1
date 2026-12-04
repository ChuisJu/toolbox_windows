function Write-TTLog {
    <#
        Journal centralisé : une ligne par action, séparateur ;
        Date;Niveau;Technicien;Poste du technicien;Fonction;Cible;Message
    #>
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Action')][string]$Level = 'Info',
        [string]$Target = ''
    )
    $caller = (Get-PSCallStack)[1].FunctionName
    $line = '{0};{1};{2};{3};{4};{5};{6}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level,
        "$env:USERDOMAIN\$env:USERNAME", $env:COMPUTERNAME, $caller, $Target, ($Message -replace '[\r\n;]+', ' ')
    try {
        $dir = Expand-TTPath -Path (Get-TTConfig).LogPath -Create
        $file = Join-Path $dir ('TechToolbox_{0}.log' -f (Get-Date -Format 'yyyy-MM'))
        Add-Content -LiteralPath $file -Value $line -Encoding UTF8 -ErrorAction Stop
    } catch {
        Write-Verbose "Journal inaccessible : $($_.Exception.Message)"
    }
    switch ($Level) {
        'Warning' { Write-Warning $Message }
        'Error'   { Write-Host "ERREUR : $Message" -ForegroundColor Red }
        default   { Write-Verbose $Message }
    }
}

function Clear-TTOldLog {
    try {
        $cfg = Get-TTConfig
        $dir = Expand-TTPath -Path $cfg.LogPath
        if (Test-Path -LiteralPath $dir) {
            $limit = (Get-Date).AddDays(-[int]$cfg.LogRetentionDays)
            Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
                Where-Object LastWriteTime -lt $limit |
                Remove-Item -Force -ErrorAction SilentlyContinue
        }
    } catch { Write-Verbose $_.Exception.Message }
}
