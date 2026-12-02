param([switch]$BuildOnly)

$ErrorActionPreference = 'Stop'
$tag = 'v2026.12.02'
$root = Split-Path -Parent $PSScriptRoot
$artifacts = Join-Path $root 'artifacts'
$publish = Join-Path $artifacts 'publish'
$bundle = Join-Path $artifacts 'QuickTranslateOverlay_DeepSeekV4.1Flash'
$zipName = 'QuickTranslateOverlay_DeepSeekV4.1Flash_Windows_x64_2026-12-02.zip'
$zipPath = Join-Path $artifacts $zipName
$checksumPath = Join-Path $artifacts 'SHA256SUMS.txt'
$notesPath = Join-Path $artifacts 'release-notes.md'

function Assert-NoApiKey([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $pattern = 'sk-(?:[0-9a-f]{32}|proj-[A-Za-z0-9_-]{20,}|[A-Za-z0-9]{40,})'
    if ([Text.Encoding]::ASCII.GetString($bytes) -match $pattern -or
        [Text.Encoding]::Unicode.GetString($bytes) -match $pattern) {
        throw "Possible API key in $Path"
    }
}

Set-Location -LiteralPath $root
$null = New-Item -ItemType Directory -Path $artifacts, $bundle -Force
foreach ($directory in 'src', 'tests', 'package') {
    Get-ChildItem -LiteralPath (Join-Path $root $directory) -File |
        ForEach-Object { Assert-NoApiKey $_.FullName }
}

dotnet build ./tests/TranslationRegression.csproj -c Release
if ($LASTEXITCODE -ne 0) { throw 'Regression build failed' }
dotnet ./tests/bin/Release/net8.0/TranslationRegression.dll
if ($LASTEXITCODE -ne 0) { throw 'Offline regression tests failed' }
dotnet publish ./src/QuickTranslateOverlay.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=false -p:DebugType=embedded -o $publish
if ($LASTEXITCODE -ne 0) { throw 'Application build failed' }

$exePath = Join-Path $publish 'QuickTranslateOverlay.exe'
Copy-Item -LiteralPath $exePath -Destination $bundle -Force
foreach ($name in 'install.ps1', '安装并设置API密钥.cmd', '使用说明.txt') {
    Copy-Item -LiteralPath (Join-Path (Join-Path $root 'package') $name) -Destination $bundle -Force
}

$installer = Join-Path $bundle 'install.ps1'
$parseErrors = $null
$null = [Management.Automation.Language.Parser]::ParseFile($installer, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count) { throw 'Installer parse failed' }
$testInstall = Join-Path $artifacts ('install-test-' + [Guid]::NewGuid().ToString('N'))
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer -InstallRoot $testInstall -SkipApiKey -SkipStartup -SkipLaunch
if ($LASTEXITCODE -ne 0) { throw 'Installer smoke test failed' }
$settings = Get-Content -LiteralPath (Join-Path $testInstall 'config\settings.json') -Raw | ConvertFrom-Json
if ($settings.deepSeekModel -ne 'deepseek-flash' -or $settings.deepSeekApiKey) {
    throw 'Unexpected installer settings'
}
$exeHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash
if ((Get-FileHash -LiteralPath (Join-Path $testInstall 'app\QuickTranslateOverlay.exe')).Hash -ne $exeHash) {
    throw 'Installer executable hash mismatch'
}

$checksum = "QuickTranslateOverlay.exe`r`nSHA256: $exeHash`r`n"
[IO.File]::WriteAllText((Join-Path $bundle '文件校验值.txt'), $checksum, [Text.UTF8Encoding]::new($true))
$allowed = @('QuickTranslateOverlay.exe', 'install.ps1', '安装并设置API密钥.cmd', '使用说明.txt', '文件校验值.txt')
if (@(Compare-Object $allowed @(Get-ChildItem -LiteralPath $bundle -File | Select-Object -ExpandProperty Name)).Count) {
    throw 'Unexpected package contents'
}
Get-ChildItem -LiteralPath $bundle -File | ForEach-Object { Assert-NoApiKey $_.FullName }

# Only this script's previously generated ZIP is replaced on a rerun.
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($bundle, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $true)
$zipHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText($checksumPath, "$zipHash  $zipName`n", [Text.UTF8Encoding]::new($false))
$notes = @"
- 翻译模型升级为 DeepSeek V4.1 Flash，API 型号为 deepseek-flash，启动时自动迁移旧 Flash 配置。
- 包含 Ctrl+Alt+Q 防连发、取词重试和请求取消修复。
- Windows 10/11 x64，需要 D: 盘。下载并解压 ZIP，运行“安装并设置API密钥.cmd”，按提示输入自己的 DeepSeek API 密钥。
- ZIP 包含程序、安装脚本、中文使用说明和校验值。
- ZIP SHA-256 为 $zipHash。
"@
[IO.File]::WriteAllText($notesPath, $notes, [Text.UTF8Encoding]::new($false))
Write-Output "Package verified: $zipName"
Write-Output "SHA-256: $zipHash"
if ($BuildOnly) { return }

if (!$env:GITHUB_REPOSITORY -or !$env:GITHUB_SHA -or !$env:GH_TOKEN) {
    throw 'Publishing requires the GitHub Actions repository, commit, and job token'
}
$repo = $env:GITHUB_REPOSITORY
$releasesJson = gh api "repos/$repo/releases?per_page=100"
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect existing releases' }
$existing = @($releasesJson | ConvertFrom-Json | Where-Object tag_name -eq $tag)
if ($existing.Count -eq 0) {
    gh release create $tag $zipPath $checksumPath --repo $repo --target $env:GITHUB_SHA --title "Quick Translate Overlay $tag - DeepSeek V4.1 Flash" --notes-file $notesPath --draft
    if ($LASTEXITCODE -ne 0) { throw 'Draft release creation failed' }
} elseif ($existing[0].draft) {
    gh release upload $tag $zipPath $checksumPath --repo $repo --clobber
    if ($LASTEXITCODE -ne 0) { throw 'Draft asset upload failed' }
}

# Draft releases are queried by ID because their git tags are not created yet.
$remoteJson = gh api "repos/$repo/releases?per_page=100"
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect the draft release' }
$matchingReleases = @($remoteJson | ConvertFrom-Json | Where-Object tag_name -eq $tag)
if ($matchingReleases.Count -ne 1) { throw 'Expected one release for the requested tag' }
$releaseId = $matchingReleases[0].id
$remoteJson = gh api "repos/$repo/releases/$releaseId"
if ($LASTEXITCODE -ne 0) { throw 'Could not verify release assets' }
$remote = $remoteJson | ConvertFrom-Json
$asset = @($remote.assets | Where-Object name -eq $zipName)
if ($asset.Count -ne 1 -or $asset[0].state -ne 'uploaded' -or
    $asset[0].size -ne (Get-Item -LiteralPath $zipPath).Length -or $asset[0].digest -ne "sha256:$zipHash") {
    throw 'GitHub asset digest or size verification failed'
}
$sumsAsset = @($remote.assets | Where-Object name -eq 'SHA256SUMS.txt')
$sumsHash = (Get-FileHash -LiteralPath $checksumPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($sumsAsset.Count -ne 1 -or $sumsAsset[0].digest -ne "sha256:$sumsHash") {
    throw 'GitHub checksum file verification failed'
}
if ($remote.draft) {
    gh api --method PATCH "repos/$repo/releases/$releaseId" -F draft=false -f make_latest=true -f target_commitish=$env:GITHUB_SHA -F "body=@$notesPath" --silent
    if ($LASTEXITCODE -ne 0) { throw 'Release publication failed' }
}
Write-Output "Published https://github.com/$repo/releases/tag/$tag"
