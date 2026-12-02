param(
    [string]$InstallRoot = 'D:\QuickTranslateOverlay',
    [switch]$SkipApiKey,
    [switch]$SkipStartup,
    [switch]$SkipLaunch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    $sourceExe = Join-Path $PSScriptRoot 'QuickTranslateOverlay.exe'
    if (-not (Test-Path -LiteralPath $sourceExe)) {
        throw 'QuickTranslateOverlay.exe is missing. Extract the complete ZIP before installing.'
    }

    $installRoot = [IO.Path]::GetFullPath($InstallRoot)
    if ($InstallRoot -eq 'D:\QuickTranslateOverlay' -and -not (Test-Path -LiteralPath 'D:\')) {
        throw 'Drive D: does not exist. This build requires a D: drive.'
    }

    if (-not $SkipApiKey) {
        Write-Host 'Paste your own DeepSeek API key below. Input is hidden.' -ForegroundColor Cyan
        $secureKey = Read-Host 'DeepSeek API key' -AsSecureString
        $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKey)
        try {
            $apiKey = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
        }
        finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
        }
        $apiKey = $apiKey.Trim()

        if ([string]::IsNullOrWhiteSpace($apiKey) -or -not $apiKey.StartsWith('sk-') -or $apiKey.Length -lt 12) {
            throw 'The API key format is invalid. Create a DeepSeek API key beginning with sk-.'
        }
        [Environment]::SetEnvironmentVariable('DEEPSEEK_API_KEY', $apiKey, 'User')
        $env:DEEPSEEK_API_KEY = $apiKey
        $apiKey = $null
    }

    $appDirectory = Join-Path $installRoot 'app'
    $configDirectory = Join-Path $installRoot 'config'
    $targetExe = Join-Path $appDirectory 'QuickTranslateOverlay.exe'
    New-Item -ItemType Directory -Path $appDirectory, $configDirectory -Force | Out-Null

    foreach ($process in @(Get-Process -Name 'QuickTranslateOverlay' -ErrorAction SilentlyContinue)) {
        $processPath = $null
        try { $processPath = [IO.Path]::GetFullPath($process.Path) } catch { }
        if ($processPath -and $processPath -eq $targetExe) {
            Stop-Process -Id $process.Id -Force
            $process.WaitForExit(5000) | Out-Null
        }
        elseif ($processPath) {
            throw "Another QuickTranslateOverlay is running at $processPath. Exit it before installing."
        }
    }

    if ([IO.Path]::GetFullPath($sourceExe) -ne [IO.Path]::GetFullPath($targetExe)) {
        Copy-Item -LiteralPath $sourceExe -Destination $targetExe -Force
    }

    $settings = [ordered]@{
        deepSeekEndpoint = 'https://api.deepseek.com/chat/completions'
        deepSeekModel = 'deepseek-flash'
        deepSeekApiKey = $null
        hotkey = 'Ctrl+Alt+Q'
        maxNearbyCharacters = 5000
    }
    $settings | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $configDirectory 'settings.json') -Encoding UTF8

    if (-not $SkipStartup) {
        $startupDirectory = [Environment]::GetFolderPath([Environment+SpecialFolder]::Startup)
        $shortcutPath = Join-Path $startupDirectory 'QuickTranslateOverlay.lnk'
        $shell = New-Object -ComObject WScript.Shell
        $shortcut = $shell.CreateShortcut($shortcutPath)
        $shortcut.TargetPath = $targetExe
        $shortcut.WorkingDirectory = $appDirectory
        $shortcut.Description = 'Quick Translate Overlay - Ctrl+Alt+Q'
        $shortcut.IconLocation = "$targetExe,0"
        $shortcut.Save()
    }

    if (-not $SkipLaunch) {
        Start-Process -FilePath $targetExe -WorkingDirectory $appDirectory -WindowStyle Hidden
    }

    Write-Host "Installed: $targetExe" -ForegroundColor Green
    Write-Host 'The API key is stored in the current Windows user environment, not in the application files.'
    exit 0
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
