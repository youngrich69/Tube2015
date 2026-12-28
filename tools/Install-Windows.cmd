@echo off
setlocal DisableDelayedExpansion
set "TUBE_SETUP=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "$s=[IO.File]::ReadAllText($env:TUBE_SETUP); & ([scriptblock]::Create($s.Substring($s.LastIndexOf('# Tube2015 setup'))))"
if errorlevel 1 (
    pause
    exit /b 1
)
exit /b 0

# Tube2015 setup
$ErrorActionPreference = 'Stop'
$archive = Join-Path (Split-Path -LiteralPath $env:TUBE_SETUP) 'Tube2015-Chrome-Opera.zip'
$local = [Environment]::GetFolderPath('LocalApplicationData')
$root = Join-Path $local 'Tube2015'
$dest = Join-Path $root 'Extension'
$uid = [guid]::NewGuid().ToString('N')
$stage = Join-Path $root "Stage-$uid"
$backup = Join-Path $root "Backup-$uid"

function Read-TubeManifest($dir) {
    $path = Join-Path $dir 'manifest.json'
    $spec = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($spec.name -cne 'Tube2015' -or $spec.manifest_version -ne 3 -or $spec.version -notmatch '^\d+(\.\d+){1,3}$') {
        throw "Не удалось проверить manifest.json в папке $dir."
    }
    return $spec
}

try {
    if (-not [IO.File]::Exists($archive)) {
        throw 'Сначала извлеките оба файла из архива установки. Оставьте Tube2015-Chrome-Opera.zip рядом с Install-Windows.cmd.'
    }
    foreach ($item in @($root, $dest, (Join-Path $dest 'manifest.json'))) {
        if ((Test-Path -LiteralPath $item) -and ((Get-Item -LiteralPath $item -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Обнаружена ссылка. Проверьте путь $item."
        }
    }
    $update = [IO.Directory]::Exists($dest)
    if ($update) { $prior = Read-TubeManifest $dest }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $files = @(
        'manifest.json','ratings-api.js','fonts.js','samovar-art.js','ratings.js','content.js',
        'theme.css','feed.css','watch.css','dark.css','guide.css','classic-watch.css',
        'related.css','comments.css','samovar.css','actions.css','popup.js','popup.css','popup.html',
        'icons/icon-48.png','icons/icon-96.png','icons/icon-128.png','icons/icon-256.png','icons/icon-512.png',
        'icons/toolbar-16.png','icons/toolbar-32.png','icons/toolbar-48.png','icons/toolbar-64.png'
    )
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $remaining = [Collections.Generic.HashSet[string]]::new([string[]]$files)
        foreach ($entry in $zip.Entries) {
            if (-not $remaining.Remove($entry.FullName) -or $entry.Length -lt 1 -or $entry.Length -gt 8MB) {
                throw 'Неожиданный или повторяющийся файл в архиве Tube2015.'
            }
        }
        if ($remaining.Count) { throw 'В архиве Tube2015 отсутствуют файлы.' }
        [void][IO.Directory]::CreateDirectory((Join-Path $stage 'icons'))
        foreach ($entry in $zip.Entries) {
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $stage $entry.FullName), $false)
        }
    } finally { $zip.Dispose() }

    $next = Read-TubeManifest $stage
    if ($update) {
        if ([version]$prior.version -gt [version]$next.version) { throw 'Уже установлена более новая версия Tube2015.' }
        [IO.Directory]::Move($dest, $backup)
    }
    try { [IO.Directory]::Move($stage, $dest) }
    catch {
        if ($update) { [IO.Directory]::Move($backup, $dest) }
        throw
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
} finally {
    if ([IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage, $true) }
}

function Find-TubeBrowser($name, $url, $paths) {
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $local, (Join-Path $local 'Programs'))) {
        if (!$base) { continue }
        foreach ($path in $paths) {
            $file = Join-Path $base $path
            if ([IO.File]::Exists($file)) { return @{Name=$name; Url=$url; File=$file} }
        }
    }
}

Write-Host "Tube2015 $($next.version)    $dest" -ForegroundColor Green
if ($update) { Write-Host "Предыдущая версия сохранена в $backup" }
$browsers = @(
    Find-TubeBrowser 'Chrome' 'chrome://extensions/' 'Google\Chrome\Application\chrome.exe'
    Find-TubeBrowser 'Edge' 'edge://extensions/' 'Microsoft\Edge\Application\msedge.exe'
    Find-TubeBrowser 'Opera' 'opera://extensions/' @('Opera\opera.exe','Opera\launcher.exe')
    Find-TubeBrowser 'Opera GX' 'opera://extensions/' @('Opera GX\opera.exe','Opera GX\launcher.exe')
    Find-TubeBrowser 'Brave' 'brave://extensions/' 'BraveSoftware\Brave-Browser\Application\brave.exe'
)
for ($i = 0; $i -lt $browsers.Count; $i++) { Write-Host "$($i+1). $($browsers[$i].Name)" }
if ($browsers.Count) {
    $choice = Read-Host 'Номер браузера (Enter для первого, 0 для ручной настройки)'
    if (!$choice) { $choice = '1' }
    if ($choice -match '^[1-5]$' -and [int]$choice -le $browsers.Count) {
        $browser = $browsers[([int]$choice - 1)]
        Write-Host "Страница расширений    $($browser.Url)"
        Start-Process -FilePath $browser.File -ArgumentList $browser.Url -ErrorAction Continue
    }
}
Write-Host 'В браузере откройте страницу расширений и включите «Режим разработчика».'
Write-Host 'Нажмите «Загрузить распакованное расширение» и выберите папку Extension.'
Write-Host 'Путь для вставки    %LOCALAPPDATA%\Tube2015\Extension' -ForegroundColor Cyan
if ($update) { Write-Host 'Если этот путь уже подключён, нажмите «Обновить» на карточке Tube2015.' }
Write-Host 'Обновите вкладку YouTube. Не удаляйте папку Extension.'
Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList ('/select,"' + $dest + '"') -ErrorAction Continue
[void](Read-Host 'Нажмите Enter, чтобы закрыть это окно')
