# fix-model-names.ps1
# Патчит отображаемые имена импортированных GGUF-моделей в colibri:
#  1) family_registry.py в установленном runtime - импортированный GGUF показывает своё имя;
#  2) config.json моделей - человеческие имена.
# Запуск: powershell -ExecutionPolicy Bypass -File tools\fix-model-names.ps1
# Идемпотентен: повторный запуск ничего не ломает.
# ВАЖНО: после обновления colibri (новая папка runtime) патч нужно применить снова.

param([string]$ModelsRoot = 'F:\colibri-models')

$ErrorActionPreference = 'Continue'

function Find-Runtime {
    $base = Join-Path $env:LOCALAPPDATA 'colibri\runtime'
    if (-not (Test-Path $base)) { return $null }
    $d = Get-ChildItem $base -Directory -Filter 'colibri-v*' -ErrorAction SilentlyContinue |
         Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($d) { return $d.FullName }
    return $null
}

$rt = Find-Runtime
if (-not $rt) { Write-Host 'colibri runtime не найден в %LOCALAPPDATA%\colibri\runtime' -ForegroundColor Red; exit 1 }
Write-Host ('runtime: ' + $rt) -ForegroundColor Cyan

$reg = Join-Path $rt 'family_registry.py'
if (-not (Test-Path $reg)) { Write-Host 'family_registry.py не найден' -ForegroundColor Red; exit 1 }
$bak = $reg + '.orig-bak'
if (-not (Test-Path $bak)) { Copy-Item $reg $bak -Force; Write-Host ('бэкап: ' + $bak) -ForegroundColor DarkGray }

$text = [System.IO.File]::ReadAllText($reg)
$patched = $text.Contains('imported GGUF keeps its own name') -or $text.Contains('names itself (colibri_gguf.name')
if ($patched) {
    Write-Host 'патч имён уже применён - пропускаю registry' -ForegroundColor Green
} else {
    $insert = "    if name:   # imported GGUF keeps its own name`r`n        return name, size`r`n"
    $before = $text
    $text = [regex]::Replace($text, '(?m)^(    name, size = _gguf_name\(resolved\))\r?$', ('$1' + "`r`n" + '    if name:   # imported GGUF keeps its own name' + "`r`n" + '        return name, size'))
    $text = $text.Replace('    if slug and family.display_variants and not matched:   # one-model families keep their id',
                          '    if slug:   # an imported GGUF keeps its own id')
    if ($text -eq $before) {
        Write-Host 'не нашёл что патчить (другая версия colibri?) - пропускаю' -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($reg, $text, (New-Object System.Text.UTF8Encoding($false)))
        Write-Host 'registry пропатчен' -ForegroundColor Green
    }
}

$names = @{
    'huihui-qwen36-35b-model' = @('Huihui Qwen3.6-35B-A3B abliterated', '35B-A3B')
    'flint-v11-abl-model'     = @('Flint-v1.1 abliterated 40B', '40B-A2.5B')
    'kat-coder-abl-model'     = @('KAT-Coder-V2.5 abliterated 35B', '35B-A3B')
    'inkling-mini-abl-model'  = @('Inkling-2-Mini abliterated 26B', '26B-A3.4B')
    'qwen38-27b-abl-model'    = @('Qwen3.8-27B abliterated', '27B')
    'bonsai-9b'               = @('Ternary-Bonsai-2-9B', '9B')
}
foreach ($leaf in $names.Keys) {
    $cf = Join-Path (Join-Path $ModelsRoot $leaf) 'config.json'
    if (-not (Test-Path $cf)) { continue }
    try {
        $j = Get-Content $cf -Raw | ConvertFrom-Json
        if ($null -eq $j.colibri_gguf) { continue }
        $j.colibri_gguf.name = $names[$leaf][0]
        $j.colibri_gguf.size = $names[$leaf][1]
        [System.IO.File]::WriteAllText($cf, ($j | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
        Write-Host ('имя: ' + $leaf + ' -> ' + $names[$leaf][0]) -ForegroundColor Green
    } catch {
        Write-Host ('не удалось прописать имя для ' + $leaf + ': ' + $_.Exception.Message) -ForegroundColor Yellow
    }
}
Write-Host ''
Write-Host 'Готово. Проверь: coli status  (имя модели) или /v1/models в запущенном сервере.' -ForegroundColor Cyan