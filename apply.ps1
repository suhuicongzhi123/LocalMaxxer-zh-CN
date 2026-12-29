#requires -Version 5.1
<#
    LocalMaxxer 简体中文补丁 · 安装脚本
    用法：
      powershell -ExecutionPolicy Bypass -File .\apply.ps1
      powershell -ExecutionPolicy Bypass -File .\apply.ps1 -AppDir "D:\Program Files\LocalMaxxer"
    说明：
      - 仅修改界面层：index.html / pc-overlay.html / dist/main/main.js，并新增 zh-cn.js、zh-cn.css。
      - 原文件备份到 <安装目录>\zh-cn-backup，可用 uninstall.ps1 完整还原。
      - 关闭并重新打开 LocalMaxxer 后生效；建议安装前退出应用。
#>
[CmdletBinding()]
param(
  [string]$AppDir = '',
  [switch]$Force
)

$ErrorActionPreference = 'Stop'
$PatchRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$FilesDir = Join-Path $PatchRoot 'files'
$PatchVersion = '0.3.0'

function Write-Step([string]$msg) { Write-Host "[中文补丁] $msg" }

function Find-AppDir {
  param([string]$Hint)
  $cands = New-Object System.Collections.Generic.List[string]
  if ($Hint) { $cands.Add($Hint) }
  $keys = @(
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
  )
  foreach ($k in $keys) {
    try {
      Get-ItemProperty -Path $k -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -eq 'LocalMaxxer' -and $_.InstallLocation } |
        ForEach-Object { $cands.Add($_.InstallLocation.TrimEnd('\')) }
    } catch { }
  }
  try {
    Get-Process -Name 'LocalMaxxer' -ErrorAction SilentlyContinue | ForEach-Object {
      if ($_.Path) { $cands.Add((Split-Path -Parent $_.Path)) }
    }
  } catch { }
  foreach ($p in @(
      (Join-Path $env:ProgramFiles 'LocalMaxxer'),
      (Join-Path ${env:ProgramFiles(x86)} 'LocalMaxxer'),
      (Join-Path $env:LOCALAPPDATA 'Programs\LocalMaxxer'),
      'D:\Program Files\LocalMaxxer'
    )) { $cands.Add($p) }
  foreach ($c in $cands) {
    if (-not $c) { continue }
    try {
      if (Test-Path -LiteralPath (Join-Path $c 'resources\app\package.json')) {
        return (Resolve-Path -LiteralPath $c).Path
      }
    } catch { }
  }
  return $null
}

function Count-Text([string]$text, [string]$sub) {
  $n = 0; $i = 0
  while (($i = $text.IndexOf($sub, $i, [System.StringComparison]::Ordinal)) -ge 0) {
    $n++; $i += $sub.Length
  }
  return $n
}

function Get-Sha256([string]$path) {
  return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}

# ---------- 1. 定位安装目录 ----------
$AppDir = Find-AppDir -Hint $AppDir
if (-not $AppDir) {
  Write-Host '找不到 LocalMaxxer 安装目录。请用 -AppDir 参数手动指定，例如：' -ForegroundColor Yellow
  Write-Host '  powershell -ExecutionPolicy Bypass -File apply.ps1 -AppDir "D:\Program Files\LocalMaxxer"'
  exit 1
}
$AppRes = Join-Path $AppDir 'resources\app'
$PkgPath = Join-Path $AppRes 'package.json'
$uiDir = Join-Path $AppRes 'ui'
$jsDir = Join-Path $uiDir 'js'
$indexPath = Join-Path $uiDir 'index.html'
$overlayPath = Join-Path $uiDir 'pc-overlay.html'
$mainPath = Join-Path $AppRes 'dist\main\main.js'
$backupDir = Join-Path $AppDir 'zh-cn-backup'

Write-Step "安装目录：$AppDir"
$pkg = Get-Content -LiteralPath $PkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($pkg.version -ne $PatchVersion) {
  $msg = "此补丁针对 LocalMaxxer $PatchVersion，检测到的版本是 $($pkg.version)。版本不一致可能补丁失败或界面异常。"
  if (-not $Force) { Write-Host $msg -ForegroundColor Red; Write-Host '如确认要尝试，请加 -Force 参数。'; exit 1 }
  Write-Host $msg -ForegroundColor Yellow
}

foreach ($f in @($indexPath, $overlayPath, $mainPath, (Join-Path $FilesDir 'zh-cn.js'), (Join-Path $FilesDir 'zh-cn.css'))) {
  if (-not (Test-Path -LiteralPath $f)) { Write-Host "缺少文件：$f" -ForegroundColor Red; exit 1 }
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$indexText = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
if (Count-Text $indexText 'zh-cn.js' -gt 0) {
  if (Test-Path -LiteralPath (Join-Path $backupDir 'manifest.json')) {
    Write-Step '补丁已经安装过，无需重复安装。'
    Write-Step '若界面仍是英文，请完全退出并重新打开 LocalMaxxer。'
    exit 0
  }
  Write-Host '检测到界面里已有 zh-cn 引用，但找不到原始备份（zh-cn-backup）。' -ForegroundColor Red
  Write-Host '请先重装 LocalMaxxer 0.3.0，或手动清理后再运行本脚本。'
  exit 1
}

# ---------- 2. 生成所有修改后的内容（先验证，后写入） ----------
$newIndex = $indexText
$pairs = @(
  @('    <link rel="stylesheet" href="styles.css" />', "    <link rel=`"stylesheet`" href=`"styles.css`" />`r`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />"),
  @('    <script type="module" src="js/app.js"></script>', "    <script src=`"js/zh-cn.js`"></script>`r`n    <script type=`"module`" src=`"js/app.js`"></script>")
)
foreach ($p in $pairs) {
  if ((Count-Text $newIndex $p[0]) -ne 1) { Write-Host "index.html 结构与预期不符，未找到唯一的：$($p[0])" -ForegroundColor Red; exit 1 }
  $newIndex = $newIndex.Replace($p[0], $p[1])
}
if ((Count-Text $newIndex '<html lang="en">') -ne 1) { Write-Host 'index.html 的 <html lang="en"> 与预期不符。' -ForegroundColor Red; exit 1 }
$newIndex = $newIndex.Replace('<html lang="en">', '<html lang="zh-CN">')

$overlayText = [System.IO.File]::ReadAllText($overlayPath, [System.Text.Encoding]::UTF8)
$newOverlay = $overlayText
$pairs = @(
  @('    <link rel="stylesheet" href="pc-overlay.css" />', "    <link rel=`"stylesheet`" href=`"pc-overlay.css`" />`r`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />"),
  @('    <script type="module" src="js/pcmaxxer.js"></script>', "    <script src=`"js/zh-cn.js`"></script>`r`n    <script type=`"module`" src=`"js/pcmaxxer.js`"></script>")
)
foreach ($p in $pairs) {
  if ((Count-Text $newOverlay $p[0]) -ne 1) { Write-Host "pc-overlay.html 结构与预期不符，未找到唯一的：$($p[0])" -ForegroundColor Red; exit 1 }
  $newOverlay = $newOverlay.Replace($p[0], $p[1])
}
if ((Count-Text $newOverlay '<html lang="en">') -ne 1) { Write-Host 'pc-overlay.html 的 <html lang="en"> 与预期不符。' -ForegroundColor Red; exit 1 }
$newOverlay = $newOverlay.Replace('<html lang="en">', '<html lang="zh-CN">')

$mainText = [System.IO.File]::ReadAllText($mainPath, [System.Text.Encoding]::UTF8)
$newMain = $mainText
$mainPairs = @(
  @("title: 'Choose the folder the agent works in'", "title: '选择 AI 智能体工作的文件夹'"),
  @("title: 'Add files to the chat'", "title: '向对话添加文件'"),
  @("title: 'Choose a skill file', filters: [{ name: 'Skill files',", "title: '选择技能文件', filters: [{ name: '技能文件',"),
  @("title: 'Choose a folder for model files'", "title: '选择模型文件文件夹'")
)
foreach ($p in $mainPairs) {
  if ((Count-Text $newMain $p[0]) -ne 1) {
    Write-Host "main.js 结构与预期不符（可能已更新）。未找到唯一的：$($p[0])" -ForegroundColor Red
    Write-Host '为安全起见未做任何修改。'
    exit 1
  }
  $newMain = $newMain.Replace($p[0], $p[1])
}

# ---------- 3. 备份原文件 ----------
if (-not (Test-Path -LiteralPath $backupDir)) {
  New-Item -ItemType Directory -Path $backupDir | Out-Null
  New-Item -ItemType Directory -Path (Join-Path $backupDir 'ui\js') | Out-Null
  Copy-Item -LiteralPath $indexPath -Destination (Join-Path $backupDir 'ui\index.html') -Force
  Copy-Item -LiteralPath $overlayPath -Destination (Join-Path $backupDir 'ui\pc-overlay.html') -Force
  New-Item -ItemType Directory -Path (Join-Path $backupDir 'dist\main') | Out-Null
  Copy-Item -LiteralPath $mainPath -Destination (Join-Path $backupDir 'dist\main\main.js') -Force
  $manifest = [ordered]@{
    patch       = 'LocalMaxxer 简体中文补丁'
    patchTarget = $PatchVersion
    installedAt = (Get-Date).ToString('o')
    files       = [ordered]@{
      'ui/index.html'        = (Get-Sha256 (Join-Path $backupDir 'ui\index.html'))
      'ui/pc-overlay.html'   = (Get-Sha256 (Join-Path $backupDir 'ui\pc-overlay.html'))
      'dist/main/main.js'    = (Get-Sha256 (Join-Path $backupDir 'dist\main\main.js'))
    }
    patched     = [ordered]@{
      'ui/index.html'        = (Get-Sha256 $indexPath)
      'ui/pc-overlay.html'   = (Get-Sha256 $overlayPath)
      'dist/main/main.js'    = (Get-Sha256 $mainPath)
    }
  }
  [System.IO.File]::WriteAllText((Join-Path $backupDir 'manifest.json'), ($manifest | ConvertTo-Json -Depth 5), $utf8)
}

# ---------- 4. 写入补丁 ----------
try {
  Copy-Item -LiteralPath (Join-Path $FilesDir 'zh-cn.js') -Destination (Join-Path $jsDir 'zh-cn.js') -Force
  Copy-Item -LiteralPath (Join-Path $FilesDir 'zh-cn.css') -Destination (Join-Path $uiDir 'zh-cn.css') -Force
  [System.IO.File]::WriteAllText($indexPath, $newIndex, $utf8)
  [System.IO.File]::WriteAllText($overlayPath, $newOverlay, $utf8)
  [System.IO.File]::WriteAllText($mainPath, $newMain, $utf8)
} catch {
  Write-Host "写入补丁时出错：$($_.Exception.Message)" -ForegroundColor Red
  Write-Host '正在从 zh-cn-backup 还原原始文件...'
  if (Test-Path -LiteralPath (Join-Path $backupDir 'ui\index.html')) {
    Copy-Item -LiteralPath (Join-Path $backupDir 'ui\index.html') -Destination $indexPath -Force
    Copy-Item -LiteralPath (Join-Path $backupDir 'ui\pc-overlay.html') -Destination $overlayPath -Force
    Copy-Item -LiteralPath (Join-Path $backupDir 'dist\main\main.js') -Destination $mainPath -Force
    Remove-Item -LiteralPath (Join-Path $jsDir 'zh-cn.js') -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath (Join-Path $uiDir 'zh-cn.css') -Force -ErrorAction SilentlyContinue
  }
  Write-Host '已还原，补丁未安装。请先完全退出 LocalMaxxer 后再重试。' -ForegroundColor Yellow
  exit 1
}

Write-Step '汉化补丁安装完成！'
Write-Step '请完全退出 LocalMaxxer（包括托盘/后台进程），然后重新打开即可看到简体中文界面。'
Write-Step '卸载方法：运行 uninstall.ps1 或 uninstall-zh.cmd。'
exit 0
