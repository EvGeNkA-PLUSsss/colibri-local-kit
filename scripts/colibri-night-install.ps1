# colibri-night-install.ps1  (v2)
# Flint: orcarouter's repo is gated (401) - using the ungated mirror johnlockejrr/Flint-v1.1-abliterated-GGUF
# Ночная установка пяти abliterated-моделей на F: без участия пользователя.
# Запуск: двойной клик по colibri-night-install.cmd (оба файла в одной папке).
# Идемпотентно: повторный запуск докачивает недокачанное и пропускает готовое.
# Сервер не запускает: только скачивает, импортирует и настраивает движок.

$ErrorActionPreference = 'Continue'

$Desktop = [Environment]::GetFolderPath('Desktop')
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmm'
$Log     = Join-Path $Desktop ('colibri-install-{0}.log' -f $Stamp)
$Root    = 'F:\colibri-models'
$script:Failed = New-Object System.Collections.ArrayList

function Log {
    param([string]$Text)
    $line = '[{0:HH:mm:ss}] {1}' -f (Get-Date), $Text
    Write-Host $line
    Add-Content -Path $Log -Value $line -Encoding UTF8
}

function Invoke-Native {
    param([string]$Exe, [string[]]$Arguments)
    $out  = & $Exe @Arguments 2>&1
    $code = $LASTEXITCODE
    foreach ($line in $out) {
        $text = ($line | Out-String).TrimEnd()
        if ($text -ne '') { Write-Host $text; Add-Content -Path $Log -Value $text -Encoding UTF8 }
    }
    return $code
}

function Invoke-Py {
    param([string[]]$PyArguments)
    & $Python @PyArguments | Out-Host
    return $LASTEXITCODE
}

$Sleep = $null
try {
    Log '===== colibri: ночная установка (5 abliterated-моделей) ====='
    Log ('Лог: ' + $Log)

    if (-not (Test-Path $Root)) { New-Item -ItemType Directory -Force -Path $Root | Out-Null }

    $sig   = '[DllImport("kernel32.dll", SetLastError=true)] public static extern uint SetThreadExecutionState(uint esFlags);'
    $Sleep = Add-Type -Name PowerKeepAwake -Namespace Win32 -MemberDefinition $sig -PassThru
    [void]$Sleep::SetThreadExecutionState([uint32]2147483649)
    Log 'Сон Windows заблокирован на время установки.'

    $Coli = (Get-Command coli -ErrorAction SilentlyContinue).Source
    if (-not $Coli) {
        $rt = Join-Path $env:LOCALAPPDATA 'colibri\runtime'
        if (Test-Path $rt) {
            $d = Get-ChildItem $rt -Directory -Filter 'colibri-v*' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
            if ($d) { $c = Join-Path $d.FullName 'coli.cmd'; if (Test-Path $c) { $Coli = $c } }
        }
    }
    if (-not $Coli) { throw 'команда coli не найдена, открой новый cmd и проверь where coli' }
    Log ('coli: ' + $Coli)

    $Python = 'python'
    & $Python -c "import sys" 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'python не найден в PATH' }
    & $Python -c "import huggingface_hub" 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Log 'Ставлю huggingface_hub...'
        & $Python -m pip install -U --quiet --disable-pip-version-check "huggingface_hub[hf_xet]"
        if ($LASTEXITCODE -ne 0) { & $Python -m pip install -U --quiet --disable-pip-version-check huggingface_hub }
    }
    $hv = (& $Python -c "import huggingface_hub;print(huggingface_hub.__version__)" 2>$null) -join ''
    Log ('huggingface_hub: ' + $hv)

    $FetchPy = Join-Path $env:TEMP 'colibri_hf_fetch.py'
    $pyLines = @(
        'import sys',
        'from huggingface_hub import snapshot_download',
        '',
        'def main():',
        '    repo, dest = sys.argv[1], sys.argv[2]',
        '    patterns = sys.argv[3:]',
        '    kwargs = dict(repo_id=repo, local_dir=dest, allow_patterns=patterns)',
        '    try:',
        '        path = snapshot_download(max_workers=8, **kwargs)',
        '    except TypeError:',
        '        path = snapshot_download(**kwargs)',
        '    print("FETCHED " + path)',
        '',
        'main()'
    )
    Set-Content -Path $FetchPy -Value $pyLines -Encoding ASCII

    $Models = @(
        @{
            Name       = 'Flint-v1.1 abliterated Mix-22G (40B-A2.5B, быстрая умная)'
            Repo       = 'johnlockejrr/Flint-v1.1-abliterated-GGUF'
            Patterns   = @('Flint-v1.1-abliterated-Mix-22G-loom.gguf')
            Dir        = (Join-Path $Root 'flint-v11-abl')
            Gguf       = (Join-Path $Root 'flint-v11-abl\Flint-v1.1-abliterated-Mix-22G-loom.gguf')
            Out        = (Join-Path $Root 'flint-v11-abl-model')
            ImportArgs = @()
            MinBytes   = 21000000000
            Status     = 'не начато'
        },
        @{
            Name       = 'KAT-Coder-V2.5 abliterated Q5_K_M (35B-A3B, код)'
            Repo       = 'PhillyLabs/KAT-Coder-V2.5-Dev-35B-A3B-ABLITERATED-UNCENSORED-PHILADELPHIA-CLASS'
            Patterns   = @('Q5_K_M-KAT-Coder-V2.5-Dev-35B-A3B-ABLITERATED-UNCENSORED-PHILADELPHIA-CLASS.gguf')
            Dir        = (Join-Path $Root 'kat-coder-abl')
            Gguf       = (Join-Path $Root 'kat-coder-abl\Q5_K_M-KAT-Coder-V2.5-Dev-35B-A3B-ABLITERATED-UNCENSORED-PHILADELPHIA-CLASS.gguf')
            Out        = (Join-Path $Root 'kat-coder-abl-model')
            ImportArgs = @()
            MinBytes   = 24000000000
            Status     = 'не начато'
        },
        @{
            Name       = 'Inkling-2-Mini abliterated UD-Q4_K_XL (26B-A3.4B, зрение)'
            Repo       = 'huihui-ai/Huihui-Inkling-2-Mini-abliterated-GGUF'
            Patterns   = @('unsloth/Inkling-2-Mini-UD-Q4_K_XL.gguf', 'unsloth/mmproj-BF16.gguf')
            Dir        = (Join-Path $Root 'inkling-mini-abl')
            Gguf       = (Join-Path $Root 'inkling-mini-abl\unsloth\Inkling-2-Mini-UD-Q4_K_XL.gguf')
            Out        = (Join-Path $Root 'inkling-mini-abl-model')
            ImportArgs = @()
            MinBytes   = 17500000000
            Status     = 'не начато'
        },
        @{
            Name       = 'Qwen3.8-27B abliterated UD-Q4_K_XL (dense 27B, компактная умная)'
            Repo       = 'huihui-ai/Huihui-Qwen3.8-27B-abliterated-GGUF'
            Patterns   = @('Huihui-Qwen3.8-27B-abliterated-UD-Q4_K_XL.gguf')
            Dir        = (Join-Path $Root 'qwen38-27b-abl')
            Gguf       = (Join-Path $Root 'qwen38-27b-abl\Huihui-Qwen3.8-27B-abliterated-UD-Q4_K_XL.gguf')
            Out        = (Join-Path $Root 'qwen38-27b-abl-model')
            ImportArgs = @('--no-mtp')
            MinBytes   = 17000000000
            Status     = 'не начато'
        }
        @{
            Name       = 'RavenX-CyberAgent 35B v5.1 Q4_K_M (pentest / red team)'
            Repo       = 'deadbydawn101/RavenX-CyberAgent-Qwen3.6-35B-A3B-Opus-4.7-OpenMythos-Pentester-BugHunter-RATH-GGUF'
            Patterns   = @('RavenX-CyberAgent-35B-v5.1-Q4_K_M.gguf')
            Dir        = (Join-Path $Root 'ravenx-pentest')
            Gguf       = (Join-Path $Root 'ravenx-pentest\RavenX-CyberAgent-35B-v5.1-Q4_K_M.gguf')
            Out        = (Join-Path $Root 'ravenx-pentest-model')
            ImportArgs = @()
            Friendly   = 'RavenX-CyberAgent 35B v5.1'
            FriendlySize = '35B-A3B'
            MinBytes   = 21000000000
            Status     = 'не начато'
        }
    )

    $FriendlyNames = @{
        'flint-v11-abl-model'     = @('Flint-v1.1 abliterated 40B', '40B-A2.5B')
        'kat-coder-abl-model'     = @('KAT-Coder-V2.5 abliterated 35B', '35B-A3B')
        'inkling-mini-abl-model'  = @('Inkling-2-Mini abliterated 26B', '26B-A3.4B')
        'qwen38-27b-abl-model'    = @('Qwen3.8-27B abliterated', '27B')
        'ravenx-pentest-model'    = @('RavenX-CyberAgent 35B v5.1', '35B-A3B')
    }
    # место: считаем только то, что реально надо докачать
    $needBytes = 0
    foreach ($m in $Models) {
        $have = 0
        if (Test-Path $m.Gguf) { try { $have = (Get-Item $m.Gguf).Length } catch { } }
        if ($have -lt $m.MinBytes) { $needBytes += $m.MinBytes }
    }
    $freeGb = [math]::Round((Get-PSDrive F).Free / 1GB, 1)
    if ($needBytes -eq 0) {
        Log ('Все файлы уже скачаны, место не нужно. Свободно на F: {0:N1} ГиБ' -f $freeGb)
    } else {
        $needGb = [math]::Round($needBytes / 1GB, 1)
        Log ('Место: надо докачать ~{0:N1} ГиБ, свободно {1:N1} ГиБ' -f $needGb, $freeGb)
        if (($freeGb - $needGb) -lt 3) {
            throw ('мало места на F: свободно {0:N1} ГиБ, надо {1:N1} ГиБ + запас 3 ГиБ' -f $freeGb, $needGb)
        }
    }

    foreach ($m in $Models) {
        Log ''
        Log ('=== ' + $m.Name + ' ===')
        try {
            if (Test-Path $m.Gguf) {
                Log 'GGUF уже на месте, проверяю размер.'
            } else {
                Log ('Качаю ' + $m.Repo)
                Log ('  в ' + $m.Dir)
                Log '  (обрыв не страшен: запусти скрипт снова, докачает)'
                $dl   = @($FetchPy, $m.Repo, $m.Dir) + $m.Patterns
                $code = Invoke-Py $dl
                if ($code -ne 0) { throw ('скачивание завершилось с кодом ' + $code) }
            }

            $files = Get-ChildItem $m.Dir -Recurse -File -Filter '*.gguf' -ErrorAction SilentlyContinue
            $total = ($files | Measure-Object Length -Sum).Sum
            Log ('Файлов: {0}, всего {1:N1} ГБ' -f $files.Count, ($total / 1GB))
            if ($total -lt $m.MinBytes) { throw ('недокачано: {0:N1} ГБ меньше ожидаемых {1:N1} ГБ' -f ($total / 1GB), ($m.MinBytes / 1GB)) }

            if (Test-Path (Join-Path $m.Out 'gguf.json')) {
                Log 'Импорт уже есть, пропускаю.'
            } else {
                Log 'Импортирую в colibri (веса не копируются, mode link)...'
                $ia   = @('import', $m.Gguf, '--out', $m.Out) + $m.ImportArgs
                $code = Invoke-Native $Coli $ia
                if ($code -ne 0) { throw ('coli import вернул код ' + $code) }
            }

            $leaf = Split-Path $m.Out -Leaf
            if ($FriendlyNames.ContainsKey($leaf)) {
                $cf = Join-Path $m.Out 'config.json'
                if (Test-Path $cf) {
                    try {
                        $cj = Get-Content $cf -Raw | ConvertFrom-Json
                        if ($cj.colibri_gguf) {
                            $cj.colibri_gguf.name = $FriendlyNames[$leaf][0]
                            $cj.colibri_gguf.size = $FriendlyNames[$leaf][1]
                            [System.IO.File]::WriteAllText($cf, ($cj | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
                            Log ('Имя модели: ' + $FriendlyNames[$leaf][0])
                        }
                    } catch { Log ('ВНИМАНИЕ: не удалось прописать имя модели: ' + $_.Exception.Message) }
                }
            }
            Log 'Настраиваю движок под модель...'
            $sa   = @('setup', '--model-dir', $m.Out, '--yes', '--no-start', '--no-browser', '--ctx', '131072')
            $code = Invoke-Native $Coli $sa
            if ($code -ne 0) { Log ('ВНИМАНИЕ: coli setup вернул код ' + $code + ', модель всё равно импортирована') }

            $m.Status = 'ГОТОВО'
        } catch {
            $m.Status = 'ОШИБКА: ' + $_.Exception.Message
            [void]$script:Failed.Add($m.Name)
            Log ('ОШИБКА: ' + $_.Exception.Message)
        }
    }

    if ($script:Failed.Count -eq 0) {
        Log ''
        Log 'Возвращаю быструю модель моделью по умолчанию (coli start)...'
        $code = Invoke-Native $Coli @('setup', '--model-dir', (Join-Path $Root 'huihui-qwen36-35b-model'), '--yes', '--no-start', '--no-browser', '--ctx', '131072')
        if ($code -ne 0) { Log ('ВНИМАНИЕ: код ' + $code) }
    }

    Log ''
    Log 'Текущее состояние:'
    [void](Invoke-Native $Coli @('status'))
}
catch {
    [void]$script:Failed.Add('КРИТИЧЕСКАЯ ОШИБКА')
    Log ('КРИТИЧЕСКАЯ ОШИБКА: ' + $_.Exception.Message)
}
finally {
    Log ''
    Log '===== ИТОГ ====='
    if ($Models) { foreach ($m in $Models) { Log ('{0}: {1}' -f $m.Name, $m.Status) } }
    if ($script:Failed.Count -eq 0) {
        Log 'Все модели готовы. Переключаться: colibri-cli.bat (двойной клик).'
    } else {
        Log ('Проблемы: ' + ($script:Failed -join '; '))
        Log 'Запусти этот скрипт ещё раз: докачает и доимпортирует.'
    }
    Log ('Лог сохранён: ' + $Log)
    if ($Sleep) { try { [void]$Sleep::SetThreadExecutionState([uint32]2147483648) } catch { } }
}
