param([switch]$Demo, [switch]$DemoOptimize, [switch]$DemoVram, [int]$Width = 0)

# colibri-cli.ps1 - интерактивный выбор модели: стрелки, H - подробное описание.
# Запуск: colibri-cli.bat. Старый colibri-launcher.bat не изменяется.

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

function Find-Coli {
    $c = Get-Command coli -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $rt = Join-Path $env:LOCALAPPDATA 'colibri\runtime'
    if (Test-Path $rt) {
        $d = Get-ChildItem $rt -Directory -Filter 'colibri-v*' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($d) { $p = Join-Path $d.FullName 'coli.cmd'; if (Test-Path $p) { return $p } }
    }
    return $null
}
$Coli = Find-Coli
if (-not $Coli) {
    Write-Host 'colibri не найден: нет coli.cmd в PATH и в %LOCALAPPDATA%\colibri\runtime' -ForegroundColor Red
    exit 1
}

. "$PSScriptRoot\colibri-cli-extras.ps1"

$About = @{}
$About[1] = @(
    'ЧТО ЭТО: универсальная чат-модель без цензуры, 35B MoE (3B активных на токен), thinking + инструменты.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - диалоги, объяснения, тексты, суммаризация;',
    ' - вопросы по документу до ~100k токенов;',
    ' - лёгкие tool-calls и thinking-режим.',
    '',
    'СЛАБО:',
    ' - узкий код (KAT-Coder сильнее);',
    ' - очень длинные многошаговые рассуждения (Flint стабильнее).',
    '',
    'ПРАКТИКА: 128k контекст для документов, 32k для скорости.',
    'Первый ответ после старта холодный - эксперты читаются с диска.'
)
$About[2] = @(
    'ЧТО ЭТО: модель для рассуждений и агентных сценариев, 40B всего / 2.5B активных, контекст до 262k.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - многошаговые задачи: планы, миграции, разбор багов по шагам;',
    ' - код в связке с инструментами;',
    ' - длинный контекст (у нас стоит 128k).',
    '',
    'СЛАБО:',
    ' - избыточен для простых вопросов;',
    ' - любит длинные рассуждения, иногда переусердствует.',
    '',
    'ПРАКТИКА: держать thinking включённым; лучший "мозг" для агентских цепочек.'
)
$About[3] = @(
    'ЧТО ЭТО: кодерская MoE на базе Qwen3.6-35B-A3B, специализирована под код и вызовы функций.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - генерация и правка кода, рефакторинг;',
    ' - объяснение ошибок;',
    ' - function calling / tool-use, работа с большими файлами (128k).',
    '',
    'СЛАБО:',
    ' - свободный чат и творчество слабее, чем у Qwen/Flint.',
    '',
    'ПРАКТИКА: подключать в VS Code / Continue / Cline:',
    ' OpenAI base URL http://127.0.0.1:8000/v1, ключ любой,',
    ' model id печатает `coli status` (сейчас kat-coder-v2.5-abliterated-35b-colibri).'
)
$About[4] = @(
    'ЧТО ЭТО: мультимодальная модель (картинки + инструменты), 26B / 3.4B активных, средние слои трижды.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - прочитать скриншот, описать фото;',
    ' - вытащить текст с картинки, вопросы по изображению;',
    ' - параллельно умеет tool-calls.',
    '',
    'СЛАБО:',
    ' - текстовая глубина меньше, чем у 35B/Flint;',
    ' - зрение работает, только если рядом лежит mmproj (у нас так и есть).',
    '',
    'ПРАКТИКА: 64k контекста достаточно. Пока НЕ УСТАНОВЛЕНА - нужен colibri-night-install.cmd.'
)
$About[5] = @(
    'ЧТО ЭТО: плотная 27B (без MoE), thinking + MTP-голова.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - один сложный вопрос без спешки;',
    ' - эссе, аккуратные развёрнутые ответы;',
    ' - второе мнение на Flint/35B.',
    '',
    'СЛАБО:',
    ' - всего 6-8 tok/s: плотная 27B упирается в 32 ГБ RAM;',
    ' - дорогой контекст, практический предел ~32k;',
    ' - в обычном чате проигрывает 35B-A3B по времени.',
    '',
    'ПРАКТИКА: можно вообще не качать - 17 ГБ и медленно; нишу почти закрывают модели 1 и 2.'
)
$About[6] = @(
    'ЧТО ЭТО: тернарная dense 9B (веса -1/0/+1), 2.6 ГБ - целиком помещается в VRAM.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - мгновенные короткие ответы, перевод;',
    ' - переписать фразу, черновик;',
    ' - быстрая проверка, как модель вообще отвечает.',
    '',
    'СЛАБО:',
    ' - сложные задачи и большие знания не тянет.',
    '',
    'ПРАКТИКА: почти не грузит диск и RAM - хорош как зажигалка.'
)

$About[7] = @(
    'ЧТО ЭТО: security-файнтюн Huihui Qwen3.6-35B-A3B abliterated (дистилляция Claude-4.7-Opus) под pentest, bug bounty и red team: tool-calling, MCP, RATH, CVSS/CWE/MITRE.',
    '',
    'ЛУЧШЕ ВСЕГО:',
    ' - методология тестирования, план работ, цепочки атак;',
    ' - разбор вывода nmap / ffuf / sqlmap / Burp, приоритизация находок;',
    ' - PoC и эксплойты, payload-логика, обходы фильтров;',
    ' - bug bounty и red-team сценарии, агентные цепочки.',
    '',
    'СЛАБО:',
    ' - как любой abliterated/файнтюн, выдумывает CVE-номера и версии - проверяй;',
    ' - обычный чат и творчество хуже, чем у Huihui;',
    ' - tool-calling в формате Qwen-XML - проверь совместимость своего агента.',
    '',
    'ПРАКТИКА: 32k контекста, подключение через OpenAI API (http://127.0.0.1:8000/v1).',
    'Только авторизованные цели. Скорость как у KAT/Huihui: 15-21 tok/s.'
)

$HelpLines = @(
    'ОБЩИЕ ПРАВИЛА',
    '',
    '1) Одна модель за раз. Сервер держит всю модель в RAM, переключение = рестарт (10-30 с).',
    '2) VRAM: закрой Chrome / Yandex / Steam / Telegram перед запуском 35B и Flint.',
    '   Иначе эксперты уходят на CPU, и скорость падает с ~50 до ~15 tok/s.',
    '3) Контекст = RAM и VRAM-кэш экспертов: чем меньше контекст, тем больше экспертов на GPU и тем быстрее. Скорости в таблице - реальные для 8 ГБ VRAM, не оценки планировщика. 128k для 35B-A3B стоит примерно 2.5 ГБ KV, 256k - около 5 ГБ.',
    '   Если простыни не нужны - ставь меньше, будет быстрее.',
    '4) API: OpenAI base URL http://127.0.0.1:8000/v1 , Anthropic http://127.0.0.1:8000 .',
    '   Ключ любой, model id печатает `coli status`.',
    '5) Abliterated: отказов нет, но иногда страдает формат tool-calls.',
    '   Если модель путает формат - сравни с обычной версией (Qwen3.6-35B-A3B, Qwen3-Coder).',
    '6) Установка недостающих моделей: colibri-night-install.cmd (докачивает с места обрыва).',
    '7) Имена моделей: после обновления colibri патч имён слетает. Бэкап: family_registry.py.orig-bak.',
    '',
    'ГОРЯЧИЕ КЛАВИШИ',
    '  Up / Down  - выбор модели',
    '  Enter      - запустить выбранную',
    '  H          - подробное описание выбранной',
    '  S          - остановить сервер',
    '  R          - обновить статусы',
    '  V          - контекст/VRAM: 16k..128k профили, ручной бюджет VRAM (G)',
    '  O          - оптимизация: заморозить (по умолчанию) или закрыть лишние приложения',
    '  U          - разморозить приложения, замороженные кнопкой O',
    '  1..7       - быстрый запуск по номеру',
    '  Q / Esc    - выход',
    '',
    'ОПТИМИЗАЦИЯ: ЧТО ЕЩЁ ПОМОГАЕТ',
    '- кнопка O (или вручную) закрывает браузеры, Steam, Telegram - освобождает VRAM;',
    '- меньше контекст = больше экспертов на GPU (уже настроено: 64k / 32k);',
    '- KAT в Q4_K_M вместо Q5_K_M: +10-15% скорости;',
    '- MTP-вариант KAT (спекулятивное декодирование): +20-40%;',
    '- папку F:\colibri-models в исключения Defender - чтение экспертов быстрее;',
    '- план питания Windows: Высокая производительность;',
    '- закрыть лишние вкладки браузера и фоновые игры;',
    '- прогрев: первый ответ холодный, дальше быстрее (кэш экспертов).'
)

$Models = @(
    [pscustomobject]@{ Num = 1; Name = 'Huihui Qwen3.6-35B-A3B abliterated'; Speed = '15-20 tok/s'; Tasks = 'чат, thinking, tools'; Examples = 'объясни, спланируй'; Dir = 'F:\colibri-models\huihui-qwen36-35b-model'; Ctx = 65536 },
    [pscustomobject]@{ Num = 2; Name = 'Flint-v1.1 abliterated 40B-A2.5B'; Speed = '20-30 tok/s'; Tasks = 'ризонинг, код, агенты'; Examples = 'реши задачу, план'; Dir = 'F:\colibri-models\flint-v11-abl-model'; Ctx = 65536 },
    [pscustomobject]@{ Num = 3; Name = 'KAT-Coder-V2.5 abliterated 35B'; Speed = '15-21 tok/s'; Tasks = 'код, tool-calls'; Examples = 'функция, рефакторинг'; Dir = 'F:\colibri-models\kat-coder-abl-model'; Ctx = 32768 },
    [pscustomobject]@{ Num = 4; Name = 'Inkling-2-Mini abliterated 26B'; Speed = '20-25 tok/s'; Tasks = 'картинки, инструменты'; Examples = 'что на скриншоте'; Dir = 'F:\colibri-models\inkling-mini-abl-model'; Ctx = 32768 },
    [pscustomobject]@{ Num = 5; Name = 'Qwen3.8-27B abliterated dense'; Speed = '6-8 tok/s'; Tasks = 'сложные вопросы'; Examples = 'разбор, эссе, объяснение'; Dir = 'F:\colibri-models\qwen38-27b-abl-model'; Ctx = 32768 },
    [pscustomobject]@{ Num = 6; Name = 'Ternary-Bonsai-2-9B'; Speed = '~50 tok/s'; Tasks = 'быстрые мелочи'; Examples = 'перевод, короткий ответ'; Dir = 'F:\colibri-models\bonsai-9b'; Ctx = 65536 }
    [pscustomobject]@{ Num = 7; Name = 'RavenX-CyberAgent 35B v5.1'; Speed = '15-21 tok/s'; Tasks = 'пентест, PoC, агент'; Examples = 'план атаки, разбор логов'; Dir = 'F:\colibri-models\ravenx-pentest-model'; Ctx = 32768 }
)

function Read-Key {
    try { return [Console]::ReadKey($true) } catch { exit 0 }
}

function Get-Installed([object]$m) { return (Test-Path (Join-Path $m.Dir 'gguf.json')) }

function Get-Current {
    $p = Join-Path $env:LOCALAPPDATA 'colibri\setup.json'
    if (-not (Test-Path $p)) { return '' }
    try {
        $j = Get-Content $p -Raw | ConvertFrom-Json
        return ([string]$j.model.name + '  [' + [string]$j.model_dir + ']')
    } catch { return '' }
}

function Get-ConsoleWidth {
    if ($script:ForcedWidth -gt 0) { return $script:ForcedWidth }
    $w = 120
    try { $w = [Console]::WindowWidth } catch { }
    if (-not $w -or $w -lt 60) { $w = 120 }
    return $w
}

function Show-Table([int]$idx) {
    $cur = Get-Current
    $curDir = ''
    if ($cur -match '\[(.+)\]$') { $curDir = $Matches[1] }
    $W = Get-ConsoleWidth
    $wide = ($W -ge 100)
    Clear-Host
    Write-Host ''
    Write-Host '  colibri - выбери модель' -ForegroundColor White
    Write-Host ('  ' + ('=' * 100)) -ForegroundColor DarkGray
    if ($cur) { Write-Host ('  Сейчас настроена: ' + $cur) -ForegroundColor DarkYellow }
    $vramLabel = 'авто'
    if ($script:VramGB -gt 0) { $vramLabel = [string]$script:VramGB + ' ГБ' }
    $ctxLabel = 'как у модели'
    if ($script:CtxOverride -gt 0) { $ctxLabel = [string][int]($script:CtxOverride / 1024) + 'k' }
    Write-Host ('  VRAM: ' + $vramLabel + '   контекст: ' + $ctxLabel + '   [V - изменить]') -ForegroundColor DarkCyan
    Write-Host ''
    if ($wide) {
        Write-Host ('  {0}{1,-3}{2,-36}{3,-12}{4,-22}{5,-26}{6}' -f ' ', '№', 'НАЗВАНИЕ', 'СКОРОСТЬ', 'ЗАДАЧИ', 'ПРИМЕРЫ', 'СТАТУС') -ForegroundColor DarkGray
        Write-Host ('  ' + ('-' * [Math]::Min(100, $W - 2))) -ForegroundColor DarkGray
    } else {
        Write-Host ('  {0}{1,-3}{2,-30}{3}' -f ' ', '№', 'НАЗВАНИЕ', 'СТАТУС') -ForegroundColor DarkGray
        Write-Host ('  ' + ('-' * [Math]::Min(48, $W - 2))) -ForegroundColor DarkGray
    }
    for ($i = 0; $i -lt $Models.Count; $i++) {
        $m = $Models[$i]
        $mark = '  '
        if ($curDir -and $m.Dir -eq $curDir) { $mark = '> ' }
        $st = 'есть'
        if (-not (Get-Installed $m)) { $st = 'нет' }
        $line2 = $null
        if ($wide) {
            $line = '{0}{1,-3}{2,-36}{3,-12}{4,-22}{5,-26}{6}' -f $mark, $m.Num, $m.Name, $m.Speed, $m.Tasks, $m.Examples, $st
        } else {
            $nm = $m.Name
            if ($nm.Length -gt 28) { $nm = $nm.Substring(0, 26) + '..' }
            $line = '{0}{1,-3}{2,-30}{3}' -f $mark, $m.Num, $nm, $st
            $line2 = '       ' + $m.Speed + ' | ' + $m.Tasks
        }
        if ($i -eq $idx) {
            Write-Host $line -BackgroundColor DarkCyan -ForegroundColor Black
            if ($line2) { Write-Host $line2 -BackgroundColor DarkCyan -ForegroundColor Black }
        } elseif (-not (Get-Installed $m)) {
            Write-Host $line -ForegroundColor DarkGray
            if ($line2) { Write-Host $line2 -ForegroundColor DarkGray }
        } else {
            Write-Host $line
            if ($line2) { Write-Host $line2 }
        }
    }
    Write-Host ''
    Write-Host ('  ' + ('=' * 100)) -ForegroundColor DarkGray
    Write-Host '  Up/Down - выбор   Enter - запустить   H - описание   S - стоп серверу   R - обновить' -ForegroundColor Gray
    Write-Host '  1..7 - запуск  V - VRAM/контекст  O - заморозить/закрыть лишнее  U - разморозить  ? - справка  Q - выход' -ForegroundColor Gray
}

function Wrap([string]$text, [int]$width) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($para in ($text -split "`n")) {
        if ($para.Trim().Length -eq 0) { $out.Add(''); continue }
        $line = ''
        foreach ($word in ($para -split ' ')) {
            if (($line.Length + $word.Length + 1) -gt $width) { $out.Add($line); $line = $word }
            else { if ($line) { $line = $line + ' ' + $word } else { $line = $word } }
        }
        if ($line) { $out.Add($line) }
    }
    return $out
}

function Show-Lines([string[]]$lines, [int]$width) { foreach ($l in $lines) { foreach ($w in (Wrap $l $width)) { Write-Host ('  ' + $w) } } }

function Show-Details([object]$m, [bool]$waitKey) {
    Clear-Host
    Write-Host ''
    Write-Host ('  ' + $m.Name) -ForegroundColor Cyan
    $st = 'установлена'
    if (-not (Get-Installed $m)) { $st = 'НЕ установлена' }
    Write-Host ('  скорость: ' + $m.Speed + '   контекст: ' + [string]$m.Ctx + ' токенов   ' + $st) -ForegroundColor DarkGray
    Write-Host ('  ' + ('=' * 100)) -ForegroundColor DarkGray
    Show-Lines $About[$m.Num] ([Math]::Max(60, [Math]::Min(100, (Get-ConsoleWidth) - 4)))
    Write-Host ''
    if (-not (Get-Installed $m)) { Write-Host '  Эта модель ещё не скачана: запусти colibri-night-install.cmd' -ForegroundColor Yellow; Write-Host '' }
    if ($waitKey) { Write-Host '  любая клавиша - назад' -ForegroundColor DarkGray; $null = Read-Key }
}

function Show-Help([bool]$waitKey) {
    Clear-Host
    Write-Host ''
    Write-Host '  СПРАВКА' -ForegroundColor Cyan
    Write-Host ('  ' + ('=' * 100)) -ForegroundColor DarkGray
    Show-Lines $HelpLines ([Math]::Max(60, [Math]::Min(100, (Get-ConsoleWidth) - 4)))
    Write-Host ''
    if ($waitKey) { Write-Host '  любая клавиша - назад' -ForegroundColor DarkGray; $null = Read-Key }
}

function Pause-Key([string]$text) {
    if ($text) { Write-Host ('  ' + $text) -ForegroundColor DarkGray }
    $null = Read-Key
}

function Invoke-Launch([object]$m) {
    Clear-Host
    if (-not (Get-Installed $m)) {
        Write-Host ('  ' + $m.Name + ' ещё не скачана.') -ForegroundColor Yellow
        Write-Host '  Запусти colibri-night-install.cmd - он докачает и импортирует.' -ForegroundColor Gray
        Pause-Key 'любая клавиша - назад'
        return
    }
    Write-Host ''
    Write-Host '  Останавливаю сервер...' -ForegroundColor DarkGray
    & $Coli stop 2>$null | Out-Host
    Write-Host ''
    Write-Host ('  Настраиваю: ' + $m.Name + ', контекст ' + [string]$m.Ctx + ' ...') -ForegroundColor DarkGray
    & $Coli setup --model-dir $m.Dir --yes --no-start --no-browser --ctx ([string]$m.Ctx) | Out-Host
    if ($LASTEXITCODE -ne 0) { Write-Host '  Не удалось настроить движок.' -ForegroundColor Red; Pause-Key 'любая клавиша - назад'; return }
    try {
        $p = Join-Path $env:LOCALAPPDATA 'colibri\setup.json'
        $j = Get-Content $p -Raw | ConvertFrom-Json
        $j.model.name = $m.Name
        [System.IO.File]::WriteAllText($p, ($j | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
    Write-Host ''
    Write-Host ('  Запускаю: ' + $m.Name) -ForegroundColor Green
    Write-Host '  Ctrl+C или закрыть окно = остановить сервер.' -ForegroundColor DarkGray
    Write-Host ''
    Start-Model $m
    Write-Host ''
    Write-Host '  Сервер остановлен.' -ForegroundColor DarkGray
    Pause-Key 'любая клавиша - назад в меню'
}

if ($Demo) {
    $script:ForcedWidth = $Width
    Show-Table 0
    Write-Host ''
    Write-Host '  --- DEMO: описание модели 1 ---'
    Show-Details $Models[0] $false
    Write-Host '  --- DEMO: справка ---'
    Show-Help $false
    if ($DemoOptimize) { Show-OptimizePreview }
    if ($DemoVram) { Show-VramScreen 1; Show-VramManualScreen 2 }
    Write-Host '  --- DEMO OK ---'
    exit 0
}

$idx = 0
while ($true) {
    Show-Table $idx
    $k = Read-Key
    switch ([string]$k.Key) {
        'UpArrow'   { if ($idx -gt 0) { $idx-- } }
        'DownArrow' { if ($idx -lt ($Models.Count - 1)) { $idx++ } }
        'Enter'     { Invoke-Launch $Models[$idx] }
        'H'         { Show-Details $Models[$idx] $true }
        'S'         { Clear-Host; Write-Host ''; Write-Host '  Останавливаю сервер...' -ForegroundColor DarkGray; & $Coli stop | Out-Host; Pause-Key 'любая клавиша - назад' }
        'R'         { }
        'V'         { Show-VramSelector }
        'O'         { Show-Optimize }
        'U'         { Show-Unfreeze }
        'Q'         { exit 0 }
        'Escape'    { exit 0 }
        default {
            $c = [string]$k.KeyChar
            if ([string]$k.Key -eq 'OemQuestion') { Show-Help $true }
            elseif ($c -match '^[1-7]$') { $n = [int]$c; Invoke-Launch $Models[$n - 1] }
        }
    }
}
