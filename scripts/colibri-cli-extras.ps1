# colibri-cli-extras.ps1 - VRAM/контекст, оптимизация (заморозка/закрытие), доп. функции
# dot-source из colibri-cli.ps1

$SettingsPath = Join-Path $env:LOCALAPPDATA 'colibri\cli-settings.json'
$FrozenPath   = Join-Path $env:LOCALAPPDATA 'colibri\cli-frozen.json'
$script:VramGB = 0
$script:CtxOverride = 0

function Load-Settings {
    if (-not (Test-Path $SettingsPath)) { return }
    try {
        $st = Get-Content $SettingsPath -Raw | ConvertFrom-Json
        if ($null -ne $st.vram) { $script:VramGB = [int]$st.vram }
        if ($null -ne $st.ctxOverride) { $script:CtxOverride = [int]$st.ctxOverride }
    } catch { }
}

function Save-Settings {
    try {
        $dir = Split-Path $SettingsPath -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        [System.IO.File]::WriteAllText($SettingsPath, (@{ vram = $script:VramGB; ctxOverride = $script:CtxOverride } | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function Load-Frozen {
    if (-not (Test-Path $FrozenPath)) { return @() }
    try {
        $f = Get-Content $FrozenPath -Raw | ConvertFrom-Json
        if ($f -eq $null) { return @() }
        return @($f)
    } catch { return @() }
}

function Save-Frozen([object[]]$items) {
    try {
        $dir = Split-Path $FrozenPath -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        [System.IO.File]::WriteAllText($FrozenPath, (ConvertTo-Json -InputObject @($items) -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function Get-VramUsedMb {
    try {
        $v = nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null
        $s = ([string]$v) -replace '[^0-9]', ''
        if ($s) { return [int]$s }
    } catch { }
    return -1
}

function Get-FreeRamGb { return [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB, 1) }

function Start-Model([object]$m) {
    $ctx = [int]$m.Ctx
    if ($script:CtxOverride -gt 0) { $ctx = [int]$script:CtxOverride }
    $launchArgs = @('web', '--model', $m.Dir, '--host', '127.0.0.1', '--port', '8000', '--gpu', 'auto', '--auto-tier', '--ctx', [string]$ctx)
    if ($script:VramGB -gt 0) { $launchArgs += @('--vram', [string]$script:VramGB) }
    & $Coli @launchArgs
}

function Show-VramScreen([int]$sel) {
    $ctxLabel = 'как у модели'
    if ($script:CtxOverride -gt 0) { $ctxLabel = [string][int]($script:CtxOverride / 1024) + 'k' }
    $vramLabel = 'авто'
    if ($script:VramGB -gt 0) { $vramLabel = [string]$script:VramGB + ' ГБ' }
    Clear-Host
    Write-Host ''
    Write-Host '  VRAM и скорость' -ForegroundColor Cyan
    Write-Host '  ==========================================================' -ForegroundColor DarkGray
    Write-Host ('  сейчас: контекст ' + $ctxLabel + ',  VRAM экспертов ' + $vramLabel) -ForegroundColor DarkYellow
    Write-Host ''
    Write-Host '  Меньше контекст = больше экспертов в VRAM = быстрее ответы.' -ForegroundColor Gray
    Write-Host ''
    $presets = Get-CtxPresets
    for ($i = 0; $i -lt $presets.Count; $i++) {
        $pr = $presets[$i]
        $mark = '   '
        if ($i -eq $sel) { $mark = ' > ' }
        $cur = ''
        if ($script:CtxOverride -eq $pr.Ctx) { $cur = '   <- сейчас' }
        $line = '  ' + $mark + $pr.Key + ') ' + $pr.Label + $cur
        if ($i -eq $sel) { Write-Host $line -BackgroundColor DarkCyan -ForegroundColor Black }
        else { Write-Host $line }
    }
    Write-Host ''
    Write-Host ('  VRAM экспертов: ' + $vramLabel + '   [G] задать вручную (0..8 ГБ)') -ForegroundColor Gray
    Write-Host '  стрелки Up/Down + Enter   или цифры 0-4   Esc - назад' -ForegroundColor DarkGray
}

function Show-VramManualScreen([int]$sel) {
    Clear-Host
    Write-Host ''
    Write-Host '  VRAM экспертов вручную' -ForegroundColor Cyan
    Write-Host '  ==========================================================' -ForegroundColor DarkGray
    Write-Host '  Сколько ГБ VRAM отдать горячим экспертам (CUDA_EXPERT_GB).' -ForegroundColor Gray
    Write-Host '  0 = авто; на этой модели движок может сам ограничить бюджет.' -ForegroundColor DarkGray
    Write-Host ''
    for ($i = 0; $i -le 8; $i++) {
        $label = [string]$i + ' ГБ'
        if ($i -eq 0) { $label = 'авто' }
        $mark = '   '
        if ($i -eq $sel) { $mark = ' > ' }
        $cur = ''
        if ($script:VramGB -eq $i) { $cur = '   <- сейчас' }
        $line = '  ' + $mark + $i + ') ' + $label + $cur
        if ($i -eq $sel) { Write-Host $line -BackgroundColor DarkCyan -ForegroundColor Black }
        else { Write-Host $line }
    }
    Write-Host ''
    Write-Host '  стрелки Up/Down + Enter   или цифры 0-8   Esc - назад' -ForegroundColor DarkGray
}

function Get-CtxPresets {
    return @(
        @{ Key = '0'; Ctx = 0;      Label = 'как у модели (по умолчанию)' },
        @{ Key = '1'; Ctx = 16384;  Label = '16k - максимум скорости     (~18 tok/s)' },
        @{ Key = '2'; Ctx = 32768;  Label = '32k - быстрый баланс        (~16 tok/s)' },
        @{ Key = '3'; Ctx = 65536;  Label = '64k - длинные тексты        (~13 tok/s)' },
        @{ Key = '4'; Ctx = 131072; Label = '128k - очень длинные, медленно (~6 tok/s)' }
    )
}

function Show-VramSelector {
    $presets = Get-CtxPresets
    $sel = 0
    for ($i = 0; $i -lt $presets.Count; $i++) { if ($presets[$i].Ctx -eq $script:CtxOverride) { $sel = $i } }
    while ($true) {
        Show-VramScreen $sel
        $k = Read-Key
        $keyName = [string]$k.Key
        $ch = [string]$k.KeyChar
        if ($keyName -eq 'UpArrow') { if ($sel -gt 0) { $sel-- } ; continue }
        if ($keyName -eq 'DownArrow') { if ($sel -lt ($presets.Count - 1)) { $sel++ } ; continue }
        if ($keyName -eq 'Enter') { $script:CtxOverride = [int]$presets[$sel].Ctx; Save-Settings; return }
        if ($keyName -eq 'Escape') { return }
        if ($keyName -eq 'G') { Show-VramManual; return }
        if ($ch -match '^[0-4]$') { $script:CtxOverride = [int]$presets[[int]$ch].Ctx; Save-Settings; return }
    }
}

function Show-VramManual {
    $sel = $script:VramGB
    if ($sel -lt 0 -or $sel -gt 8) { $sel = 0 }
    while ($true) {
        Show-VramManualScreen $sel
        $k = Read-Key
        $keyName = [string]$k.Key
        $ch = [string]$k.KeyChar
        if ($keyName -eq 'UpArrow') { if ($sel -gt 0) { $sel-- } ; continue }
        if ($keyName -eq 'DownArrow') { if ($sel -lt 8) { $sel++ } ; continue }
        if ($keyName -eq 'Enter') { $script:VramGB = $sel; Save-Settings; return }
        if ($keyName -eq 'Escape') { return }
        if ($ch -match '^[0-8]$') { $script:VramGB = [int]$ch; Save-Settings; return }
    }
}

Load-Settings {
    if (-not (Test-Path $SettingsPath)) { return }
    try {
        $st = Get-Content $SettingsPath -Raw | ConvertFrom-Json
        if ($null -ne $st.vram) { $script:VramGB = [int]$st.vram }
        if ($null -ne $st.ctxOverride) { $script:CtxOverride = [int]$st.ctxOverride }
    } catch { }
}

function Save-Settings {
    try {
        $dir = Split-Path $SettingsPath -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        [System.IO.File]::WriteAllText($SettingsPath, (@{ vram = $script:VramGB; ctxOverride = $script:CtxOverride } | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function Load-Frozen {
    if (-not (Test-Path $FrozenPath)) { return @() }
    try {
        $f = Get-Content $FrozenPath -Raw | ConvertFrom-Json
        if ($f -eq $null) { return @() }
        return @($f)
    } catch { return @() }
}

function Save-Frozen([object[]]$items) {
    try {
        $dir = Split-Path $FrozenPath -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        [System.IO.File]::WriteAllText($FrozenPath, (ConvertTo-Json -InputObject @($items) -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function Get-VramUsedMb {
    try {
        $v = nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null
        $s = ([string]$v) -replace '[^0-9]', ''
        if ($s) { return [int]$s }
    } catch { }
    return -1
}

function Get-FreeRamGb { return [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB, 1) }

function Start-Model([object]$m) {
    $ctx = [int]$m.Ctx
    if ($script:CtxOverride -gt 0) { $ctx = [int]$script:CtxOverride }
    $launchArgs = @('web', '--model', $m.Dir, '--host', '127.0.0.1', '--port', '8000', '--gpu', 'auto', '--auto-tier', '--ctx', [string]$ctx)
    if ($script:VramGB -gt 0) { $launchArgs += @('--vram', [string]$script:VramGB) }
    & $Coli @launchArgs
}

function Show-VramSelector {
    while ($true) {
        Clear-Host
        $ctxLabel = 'как у модели'
        if ($script:CtxOverride -gt 0) { $ctxLabel = [string][int]($script:CtxOverride / 1024) + 'k' }
        $vramLabel = 'авто'
        if ($script:VramGB -gt 0) { $vramLabel = [string]$script:VramGB + ' ГБ' }
        Write-Host ''
        Write-Host '  VRAM и скорость' -ForegroundColor Cyan
        Write-Host '  ==========================================================' -ForegroundColor DarkGray
        Write-Host ('  сейчас: контекст ' + $ctxLabel + ',  VRAM экспертов ' + $vramLabel) -ForegroundColor DarkYellow
        Write-Host ''
        Write-Host '  Меньше контекст = больше экспертов в VRAM = быстрее ответы.' -ForegroundColor Gray
        Write-Host ''
        $presets = @(
            @{ Key = '0'; Ctx = 0;      Label = 'как у модели (по умолчанию)' },
            @{ Key = '1'; Ctx = 16384;  Label = '16k - максимум скорости (~18 tok/s)' },
            @{ Key = '2'; Ctx = 32768;  Label = '32k - быстрый баланс (~16 tok/s)' },
            @{ Key = '3'; Ctx = 65536;  Label = '64k - длинные тексты (~13 tok/s)' },
            @{ Key = '4'; Ctx = 131072; Label = '128k - очень длинные, медленно (~6 tok/s)' }
        )
        foreach ($pr in $presets) {
            $mark = '   '
            if ($script:CtxOverride -eq $pr.Ctx) { $mark = ' > ' }
            $line = '  ' + $mark + $pr.Key + ') ' + $pr.Label
            if ($script:CtxOverride -eq $pr.Ctx) { Write-Host $line -BackgroundColor DarkCyan -ForegroundColor Black }
            else { Write-Host $line }
        }
        Write-Host ''
        Write-Host ('  VRAM экспертов: ' + $vramLabel + '   [G] задать вручную (0..8 ГБ)') -ForegroundColor Gray
        Write-Host '  нажми 0-4 или G,  Esc - назад' -ForegroundColor DarkGray
        $k = Read-Key
        $keyName = [string]$k.Key
        $ch = [string]$k.KeyChar
        if ($keyName -eq 'Escape') { return }
        if ($ch -match '^[0-4]$') {
            $script:CtxOverride = [int]$presets[[int]$ch].Ctx
            Save-Settings
            return
        }
        if ($keyName -eq 'G') {
            Clear-Host
            Write-Host ''
            Write-Host '  Сколько ГБ VRAM отдать экспертам? (0 = авто, 3-8 = вручную)' -ForegroundColor Cyan
            Write-Host '  На движке qwen36 движок может сам ограничить бюджет по свободной VRAM.' -ForegroundColor DarkGray
            Write-Host ''
            $k2 = Read-Key
            $c2 = [string]$k2.KeyChar
            if ($c2 -match '^[0-8]$') { $script:VramGB = [int]$c2; Save-Settings }
        }
    }
}

Load-Settings
# ---- заморозка / разморозка процессов (NtSuspendProcess) ----
try {
    if (-not ('Win32.Nt' -as [type])) {
        Add-Type -Namespace Win32 -Name Nt -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr processHandle); [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr processHandle);'
    }
} catch { }

function Suspend-Proc([int]$procId) {
    try { $p = Get-Process -Id $procId -ErrorAction Stop; [void][Win32.Nt]::NtSuspendProcess($p.Handle); return $true } catch { return $false }
}
function Resume-Proc([int]$procId) {
    try { $p = Get-Process -Id $procId -ErrorAction Stop; [void][Win32.Nt]::NtResumeProcess($p.Handle); return $true } catch { return $false }
}
function Get-FrozenIds { return @((Load-Frozen) | Where-Object { $_ } | ForEach-Object { [int]$_.id }) }

function Get-OptimizeCandidates {
    $selfSid = (Get-Process -Id $PID).SessionId
    $keep = '^(explorer|dwm|winlogon|csrss|lsass|smss|wininit|services|svchost|System|Idle|Registry|fontdrvhost|ctfmon|RuntimeBroker|ShellExperienceHost|StartMenuExperienceHost|SearchHost|TextInputHost|ApplicationFrameHost|SecurityHealthSystray|MsMpEng|NisSrv|nvcontainer|NVDisplay.Container|DeepSeek Harness|powershell|pwsh|cmd|conhost|WmiPrvSE|taskhostw|sihost|dllhost|audiodg|spoolsv|smartscreen|WidgetService|Widgets|taskmgr|mmc|regedit|notepad|mstsc|LogonUI|ShellHost|OpenConsole|WindowsTerminal|SystemSettings|SecurityHealth|SearchApp|LockApp|Video.UI|PhoneExperienceHost|GameBar|XboxPcApp|NVIDIA Share|NVIDIA Overlay|LightingService|armourycrate|ArmouryCrate|RazerCenteral|Razer Synapse|MSIAfterburner|RTSS|LogiOptionsPlus|LogiOptions|LGHUB)$'
    $gpuHelpers = '^(steamwebhelper|msedgewebview2|nvsphelper|nvsphelper64|GameBarPresenceWriter|XboxGameBarWidgets|wallpaper32|wallpaper64)$'
    $frozen = Get-FrozenIds
    $all = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
    $selfChain = @()
    $cur = $PID
    for ($i = 0; $i -lt 10; $i++) {
        $selfChain += [int]$cur
        $me = $all | Where-Object { $_.ProcessId -eq $cur } | Select-Object -First 1
        if (-not $me) { break }
        $cur = [int]$me.ParentProcessId
        if ($cur -le 0) { break }
    }
    $out = @()
    foreach ($proc in $all) {
        if (-not $proc.Name) { continue }
        if ($selfChain -contains [int]$proc.ProcessId) { continue }
        if ($null -ne $proc.SessionId -and $proc.SessionId -ne $selfSid) { continue }
        $nm = [System.IO.Path]::GetFileNameWithoutExtension($proc.Name)
        if ($nm -match $keep) { continue }
        $rp = $null
        try { $rp = Get-Process -Id $proc.ProcessId -ErrorAction Stop } catch { continue }
        $mb = [math]::Round($rp.WorkingSet64 / 1MB, 0)
        $visible = ($rp.MainWindowHandle -ne 0)
        $gpulike = ($nm -match $gpuHelpers)
        if ((-not $visible) -and (-not $gpulike) -and ($mb -lt 150)) { continue }
        $state = ''
        if ($frozen -contains [int]$proc.ProcessId) { $state = 'заморожен' }
        $out += [pscustomobject]@{ Id = [int]$proc.ProcessId; Name = $nm; MB = $mb; Visible = $visible; State = $state }
    }
    return @($out | Sort-Object MB -Descending)
}

function Show-Grouped([object[]]$list) {
    $groups = @($list | Group-Object Name | Sort-Object { ($_.Group | Measure-Object MB -Sum).Sum } -Descending)
    foreach ($g in $groups) {
        $sum = ($g.Group | Measure-Object MB -Sum).Sum
        $gb = [math]::Round($sum / 1024, 2)
        $frozenCount = @($g.Group | Where-Object { $_.State -eq 'заморожен' }).Count
        $extra = ''
        if ($frozenCount -gt 0) { $extra = '  (' + $frozenCount + ' заморожено)' }
        Write-Host ('   ' + $g.Name.PadRight(24) + [string]$g.Count + ' проц.   ' + [string]$gb + ' ГБ' + $extra)
    }
}

function Show-Unfreeze {
    $items = @((Load-Frozen) | Where-Object { $_ })
    Clear-Host
    Write-Host ''
    Write-Host '  Разморозить приложения' -ForegroundColor Cyan
    Write-Host '  ==========================================================' -ForegroundColor DarkGray
    if ($items.Count -eq 0) {
        Write-Host '  Нет замороженных приложений.' -ForegroundColor Green
        Pause-Key 'любая клавиша - назад'
        return
    }
    $alive = @()
    foreach ($it in $items) {
        $procId = [int]$it.id
        $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
        $nm = [string]$it.name
        if ($p) { Write-Host ('   ' + $procId.ToString().PadRight(7) + $nm + '   (жив)') ; $alive += $it }
        else { Write-Host ('   ' + $procId.ToString().PadRight(7) + $nm + '   (уже закрыт)') -ForegroundColor DarkGray }
    }
    Write-Host ''
    Write-Host '  Разморозить всё? [Y] да   [N] отмена' -ForegroundColor White
    $k = Read-Key
    if ([string]$k.Key -ne 'Y') { return }
    $resumed = 0
    foreach ($it in $alive) {
        if (Resume-Proc ([int]$it.id)) { $resumed++ }
    }
    Save-Frozen @()
    Write-Host ''
    Write-Host ('  Разморожено: ' + $resumed + ' процессов.') -ForegroundColor Green
    Pause-Key 'любая клавиша - назад'
}
function Show-Optimize {
    $list = Get-OptimizeCandidates
    Clear-Host
    $ramBefore = Get-FreeRamGb
    $vramBefore = Get-VramUsedMb
    Write-Host ''
    Write-Host '  ОПТИМИЗАЦИЯ: заморозить лишнее' -ForegroundColor Cyan
    Write-Host '  ==========================================================' -ForegroundColor DarkGray
    if ($vramBefore -ge 0) { Write-Host ('  свободно RAM: ' + $ramBefore + ' ГБ    VRAM занято: ' + $vramBefore + ' МиБ') -ForegroundColor DarkGray }
    else { Write-Host ('  свободно RAM: ' + $ramBefore + ' ГБ') -ForegroundColor DarkGray }
    Write-Host ''
    if ($list.Count -eq 0) {
        Write-Host '  Лишних приложений не найдено - всё уже чисто.' -ForegroundColor Green
        Pause-Key 'любая клавиша - назад'
        return
    }
    Show-Grouped $list
    $groups = @($list | Group-Object Name)
    $totalGb = [math]::Round((($list | Measure-Object MB -Sum).Sum) / 1024, 2)
    Write-Host ''
    Write-Host ('  Кандидатов: ' + $list.Count + ' процессов в ' + $groups.Count + ' приложениях, ' + [string]$totalGb + ' ГБ памяти.') -ForegroundColor Yellow
    Write-Host '  [Z] заморозить (по умолчанию - Enter)  -  данные сохранятся, ресурсы освободятся частично' -ForegroundColor White
    Write-Host '  [K] закрыть насовсем  -  освободит RAM/VRAM больше, но несохранённое потеряется' -ForegroundColor White
    Write-Host '  [Esc] отмена' -ForegroundColor DarkGray
    $k = Read-Key
    $mode = [string]$k.Key
    if ($mode -eq 'Escape') { return }
    if ($mode -eq 'K') {
        foreach ($c in $list) {
            try { $pr = Get-Process -Id $c.Id -ErrorAction Stop; [void]$pr.CloseMainWindow() } catch { }
        }
        Start-Sleep -Seconds 3
        foreach ($c in $list) {
            try { $pr = Get-Process -Id $c.Id -ErrorAction Stop; if (-not $pr.HasExited) { $pr | Stop-Process -Force -ErrorAction SilentlyContinue } } catch { }
        }
        $action = 'закрыто'
    } else {
        $done = @()
        foreach ($c in $list) {
            if ($c.State -eq 'заморожен') { continue }
            if (Suspend-Proc $c.Id) { $done += [pscustomobject]@{ id = $c.Id; name = $c.Name } }
        }
        $existing = @((Load-Frozen) | Where-Object { $_ })
        Save-Frozen (@($existing) + @($done))
        $action = 'заморожено'
    }
    Start-Sleep -Seconds 2
    $ramAfter = Get-FreeRamGb
    $vramAfter = Get-VramUsedMb
    Clear-Host
    Write-Host ''
    Write-Host ('  Готово: ' + $action + ' процессов.') -ForegroundColor Green
    Write-Host ('  RAM свободно: ' + $ramBefore + ' ГБ -> ' + $ramAfter + ' ГБ') -ForegroundColor Gray
    if ($vramBefore -ge 0 -and $vramAfter -ge 0) { Write-Host ('  VRAM занято: ' + $vramBefore + ' МиБ -> ' + $vramAfter + ' МиБ') -ForegroundColor Gray }
    if ($action -eq 'заморожено') {
        Write-Host ''
        Write-Host '  Разморозить: клавиша U в главном меню (или эта же кнопка O).' -ForegroundColor DarkCyan
    }
    Write-Host ''
    Write-Host '  Добавить папку F:\colibri-models в исключения Defender? [Y] да  [N] нет' -ForegroundColor Yellow
    Write-Host '  (нужны права администратора)' -ForegroundColor DarkGray
    $k2 = Read-Key
    if ([string]$k2.Key -eq 'Y') {
        try { Add-MpPreference -ExclusionPath 'F:\colibri-models' -ErrorAction Stop; Write-Host '  Исключение добавлено.' -ForegroundColor Green }
        catch { Write-Host '  Не удалось: запусти bat от имени администратора.' -ForegroundColor Red }
    }
    Write-Host ''
    Write-Host '  Ещё: план питания Windows - Высокая производительность.' -ForegroundColor DarkGray
    Pause-Key 'любая клавиша - назад'
}

function Show-OptimizePreview {
    $list = Get-OptimizeCandidates
    Write-Host '  --- DEMO: кандидаты (сгруппировано) ---'
    Show-Grouped $list
    Write-Host ('  всего процессов: ' + $list.Count)
}