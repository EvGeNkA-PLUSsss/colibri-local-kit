# colibri-local-kit

Локальный запуск больших MoE-моделей (в том числе **abliterated**) на обычном ПК через
[colibri](https://github.com/JustVugg/colibri): интерактивный CLI с описаниями моделей,
профилями VRAM/контекста, «заморозкой» лишних приложений и ночным установщиком моделей.

Проверено на:

| Компонент | Значение |
|---|---|
| GPU | NVIDIA GeForce RTX 4060, 8 ГБ VRAM (CUDA) |
| CPU | AMD Ryzen 9 9900X (12C/24T, AVX2/AVX-512) |
| RAM | 32 ГБ DDR5-8000 (~82 ГБ/с замерено) |
| ОС | Windows 11 IoT LTSC |
| Модели | `F:\colibri-models` (NVMe, ~1.6 ТБ) |

Главная идея: MoE-модели на 35–40B с 3B активных параметров реально работают на 8 ГБ VRAM —
dense-часть на карте, эксперты частично в VRAM/RAM, остальное стримится с NVMe.
Реалистичная скорость — **15–25 tok/s**, а не «45+» из оценок планировщика (см. раздел «Скорость»).

## Что внутри

| Файл | Что делает |
|---|---|
| `scripts/colibri-cli.bat` | запуск CLI (двойной клик) |
| `scripts/colibri-cli.ps1` | интерактивный выбор модели: стрелки, `H` — описание, `V` — VRAM/контекст, `O` — оптимизация, `U` — разморозка |
| `scripts/colibri-cli-extras.ps1` | настройки, профили контекста, заморозка/закрытие процессов, запуск сервера |
| `scripts/colibri-night-install.cmd` + `.ps1` | ночная установка набора моделей с докачкой и логом |
| `scripts/legacy-colibri-launcher.bat` | простая версия лаунчера (таблица + цифры), без описаний |
| `tools/fix-model-names.ps1` | правит отображаемые имена GGUF-моделей после обновления colibri |

## Быстрый старт

1. **colibri**: скачать релиз `colibri-v*-windows-x86_64.zip` и `...-windows-x86_64-cuda.zip`
   со [страницы релизов](https://github.com/JustVugg/colibri/releases), распаковать оба в `D:\colibri`
   (CUDA-архив — поверх, он добавляет `coli_cuda.dll`).
2. **Команда `coli`**: создать `%USERPROFILE%\bin`, положить туда `coli.cmd`-обёртку
   (пример ниже) и добавить папку в `PATH`.
3. **Модели**: запустить `scripts\colibri-night-install.cmd` (качает и импортирует 5 моделей, ~104 ГБ),
   или импортировать вручную любые GGUF: `coli import <file.gguf> --out F:\colibri-models\<name>-model`.
4. **Запуск**: `scripts\colibri-cli.bat` → выбрать модель стрелками → `Enter`.

## Установка colibri (подробно)

```powershell
New-Item -ItemType Directory -Force D:\colibri | Out-Null
$u = "https://github.com/JustVugg/colibri/releases/download/v2.3.0"
curl.exe -L -o "$env:TEMP\coli.zip"      "$u/colibri-v2.3.0-windows-x86_64.zip"
curl.exe -L -o "$env:TEMP\coli-cuda.zip" "$u/colibri-v2.3.0-windows-x86_64-cuda.zip"
Expand-Archive "$env:TEMP\coli.zip"      D:\colibri -Force
Expand-Archive "$env:TEMP\coli-cuda.zip" D:\colibri -Force
```

Обёртка `%USERPROFILE%\bin\coli.cmd` (позволяет писать `coli ...` из любого окна):

```bat
@echo off
setlocal enabledelayedexpansion
set "COLI_EXE="
if exist "D:\colibri\coli.cmd" set "COLI_EXE=D:\colibri\coli.cmd"
if not defined COLI_EXE (
  for /f "delims=" %%D in ('dir /b /ad /o-d "%LOCALAPPDATA%\colibri\runtime\colibri-v*" 2^>nul') do (
    if not defined COLI_EXE if exist "%LOCALAPPDATA%\colibri\runtime\%%D\coli.cmd" (
      set "COLI_EXE=%LOCALAPPDATA%\colibri\runtime\%%D\coli.cmd"
    )
  )
)
if not defined COLI_EXE (
  echo coli: colibri is not installed.
  exit /b 1
)
call "%COLI_EXE%" %*
exit /b %ERRORLEVEL%
```

Путь к моделям: по умолчанию colibri использует `%USERPROFILE%\colibri-models`.
Чтобы держать модели на другом диске — junction:

```powershell
New-Item -ItemType Junction -Path "$env:USERPROFILE\colibri-models" -Target "F:\colibri-models"
```

## Модели

Все модели — GGUF, импортируются без конвертации (`coli import`, режим link — веса не копируются).
Скорости — реальные на 8 ГБ VRAM / 32 ГБ RAM, контекст 32k, при закрытых браузерах.

| Модель | Размер | Скорость | Для чего |
|---|---|---|---|
| Huihui-Qwen3.6-35B-A3B abliterated (Q5_K) | 25 ГБ | 15–21 tok/s | универсальный чат, тексты, вопросы по документу |
| Flint-v1.1 abliterated (40B-A2.5B) | 22 ГБ | 20–30 tok/s | рассуждения, планы, агентные сценарии |
| KAT-Coder-V2.5 abliterated (35B-A3B) | 25 ГБ | 15–21 tok/s | код, tool-calls, рефакторинг |
| Inkling-2-Mini abliterated (26B-A3.4B) | 18 ГБ | 20–25 tok/s | картинки/скриншоты + инструменты |
| Qwen3.8-27B abliterated (dense) | 17 ГБ | 6–8 tok/s | один сложный вопрос без спешки |
| Ternary-Bonsai-2-9B | 2.6 ГБ | ~50 tok/s | быстрые мелочи, перевод, целиком в VRAM |
| RavenX-CyberAgent 35B v5.1 (Q4_K_M) | 21.7 ГБ | 15–21 tok/s | пентест/red team: методология, PoC, разбор логов, tool-calling |

Ссылки на репозитории и точные имена файлов — в `scripts/colibri-night-install.ps1`
(там же размеры для проверки докачки).

## CLI

```
 Up/Down   - выбор модели        Enter - запустить
 H         - полное описание     V     - VRAM/контекст
 O         - оптимизация         U     - разморозить приложения
 S         - остановить сервер   R     - обновить статусы
 1..7      - быстрый запуск      ?     - справка        Q/Esc - выход
```

`V` — профили контекста (0 = как у модели, 1 = 16k, 2 = 32k, 3 = 64k, 4 = 128k; `G` — ручной бюджет
VRAM 0–8 ГБ). Чем меньше контекст, тем больше экспертов помещается в VRAM и тем быстрее ответы.
Выбор запоминается в `%LOCALAPPDATA%\colibri\cli-settings.json`.

`O` — список лишних приложений (все окна пользовательской сессии + процессы >150 МБ + GPU-хелперы),
сгруппированный по именам. По умолчанию — **заморозка** (`Z` или Enter, данные не теряются),
`K` — закрыть насовсем (освобождает RAM), `U` — разморозить всё. Системные процессы, explorer,
DWM, сам CLI и DeepSeek Harness исключены. Список замороженных — `%LOCALAPPDATA%\colibri\cli-frozen.json`.

## Ночной установщик

`scripts\colibri-night-install.cmd` — ставит 5 моделей (~104 ГБ; если 4 уже стоят — докачает ~57 ГБ) без участия пользователя:
скачивает с докачкой (`huggingface_hub`), проверяет размеры, импортирует, настраивает движок,
блокирует сон Windows, пишет лог на рабочий стол. Повторный запуск продолжает с места обрыва.

Если репозиторий модели **gated (401)** — заменить `Repo`/`Patterns` в массиве `$Models` на
незакрытое зеркало (пример: `orcarouter/Flint-v1.1-abliterated-GGUF` → `johnlockejrr/Flint-v1.1-abliterated-GGUF`,
файл `Flint-v1.1-abliterated-Mix-22G-loom.gguf`).

## Скорость и оптимизация

Замеры на этой машине (KAT-Coder, 8 ГБ VRAM):

| Контекст | Экспертов в VRAM | Время экспертов/токен | Скорость |
|---|---|---|---|
| 128k | 708 из 10240 | 154 мс | 6–13 tok/s |
| 64k | ~1100 | 70 мс | ~13 tok/s |
| **32k** | **1605** | **56–60 мс** | **16–21 tok/s** |
| 16k | ~1800 | 55 мс | ~18 tok/s |

Почему не 45+ tok/s: у 35B-A3B ~22 ГБ экспертов, в 8 ГБ VRAM влезает ~15% — остальное
считает CPU, это и есть потолок. Что помогает:

1. профиль контекста 16k/32k (`V`);
2. закрыть браузеры/Steam/Telegram (`O`) — больше VRAM под экспертов;
3. KAT в Q4_K_M вместо Q5_K_M (+10–15%);
4. MTP-вариант модели (спекулятивное декодирование, +20–40%);
5. исключение `F:\colibri-models` в Defender (кнопка в `O`);
6. план питания Windows «Высокая производительность»;
7. NVIDIA: «Режим управления электропитанием» → «Предпочитайте максимальную производительность»,
   «CUDA — Sysmem Fallback Policy» → «Prefer No Sysmem Fallback»;
8. больше RAM (64 ГБ) — самый большой прирост после VRAM: кэш экспертов растёт с ~12 до ~30 ГБ.

## Патч имён моделей

colibri подписывает импортированные GGUF именем семейства движка, поэтому KAT-Coder и Huihui
показываются как «Qwen3.6-35B-A3B». `tools/fix-model-names.ps1`:

- правит `family_registry.py` в установленном runtime (с бэкапом `family_registry.py.orig-bak`),
  чтобы импортированный GGUF показывал собственное имя;
- прописывает человеческие имена в `config.json` моделей.

Запуск: `powershell -ExecutionPolicy Bypass -File tools\fix-model-names.ps1`.
После обновления colibri (новая папка runtime) патч нужно применить снова.


## Пентест и red team

Основная модель — **RavenX-CyberAgent 35B v5.1** (Q4_K_M, 21.7 ГБ):
security-файнтюн Huihui Qwen3.6-35B-A3B abliterated (дистилляция Claude-4.7-Opus),
архитектура `qwen35moe` — импортируется в colibri как есть, ~15–21 tok/s на 8 ГБ VRAM.
Tool-calling, MCP, RATH, CVSS/CWE/MITRE.

Распределение задач:

| Этап | Модель |
|---|---|
| методология, план, разбор сканов, цепочки атак | RavenX или Flint |
| PoC, эксплойты, скрипты, парсеры | KAT-Coder + RavenX |
| отчёт, CVSS, рекомендации | Huihui Qwen3.6-35B |
| быстрые команды/синтаксис | Bonsai |
| скриншоты Burp/консоли | Inkling-2-Mini |

Подключение: OpenAI API `http://127.0.0.1:8000/v1` (model id — `coli status`) в Cline / Continue /
Open WebUI / свой агент. Только авторизованные цели; CVE и версии из локальных abliterated-моделей
всегда проверяй.

## Известные проблемы

| Симптом | Причина / решение |
|---|---|
| `401 Unauthorized`, `GatedRepoError` | репозиторий модели закрыт: взять зеркало или `hf auth login` |
| «Открывается Qwen» вместо KAT/Flint | имя семейства движка; запустить `tools/fix-model-names.ps1` |
| `.bat` мгновенно закрывается | вызов `coli.cmd` из `.bat` без `call`; в этом репозитории уже исправлено |
| `coli` не найден в новом окне | `%USERPROFILE%\bin` не в PATH или окно открыто до изменения |
| Порт 8000 занят | `coli stop`, затем запуск снова |
| Первый ответ очень медленный | холодный кэш экспертов: 2–3 ответа и скорость выходит на плато |
| `context_length` не тот | профиль `V` или `coli setup --model-dir ... --ctx N` |

## Кастомизация

- Список моделей и их описания — массив `$Models` и `$About` в `scripts/colibri-cli.ps1`.
- Контексты по умолчанию — поле `Ctx` у модели в `$Models`.
- Пути моделей — `Dir` в `$Models`, каталог загрузки — `$Root` в ночном установщике.
- Профили VRAM/контекста — `Get-CtxPresets` в `colibri-cli-extras.ps1`.

## Лицензия и дисклеймер

Скрипты в этом репозитории — MIT (см. `LICENSE`). Модели распространяются под своими лицензиями
(Qwen community, Apache-2.0 и т.д.), abliterated-версии — на ответственность пользователя:
фильтры отказов удалены, качество на сложных инструкциях может отличаться.
## Репозиторий и обновления

Опубликовано: <https://github.com/EvGeNkA-PLUSsss/colibri-local-kit>

Обновить после правок:

```powershell
cd D:\Users\EvGeN\Desktop\colibri-local-kit
git add -A
git commit -m "update"
git push
```

Git Credential Manager уже сохранил вход — логиниться повторно не нужно.
Первый push на новом ПК: `tools\push-to-github.cmd` (сам подставит remote).