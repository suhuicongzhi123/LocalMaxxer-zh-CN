#requires -Version 5.1
<#
    LocalMaxxer 简体中文补丁 · 卸载脚本
    用法：
      powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
      powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -AppDir "D:\Program Files\LocalMaxxer"
#>
[CmdletBinding()]
param(
  [string]$AppDir = '',
  [switch]$Force
)

$ErrorActionPreference = 'Stop'
$PatchVersion = '0.3.0'
$utf8 = New-Object System.Text.UTF8Encoding($false)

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

$AppDir = Find-AppDir -Hint $AppDir
if (-not $AppDir) {
  Write-Host '找不到 LocalMaxxer 安装目录，请用 -AppDir 参数手动指定。' -ForegroundColor Yellow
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
$manifestPath = Join-Path $backupDir 'manifest.json'

Write-Step "安装目录：$AppDir"
$pkg = Get-Content -LiteralPath $PkgPath -Raw -Encoding UTF8 | ConvertFrom-Json

if (-not (Test-Path -LiteralPath $manifestPath)) {
  # 没有备份：尝试反向撤销修改
  $indexText = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
  if ((Count-Text $indexText 'zh-cn.js') -eq 0) {
    Write-Step '未发现已安装的汉化补丁，无需卸载。'
    exit 0
  }
  Write-Step '未找到 zh-cn-backup，正在按已知规则反向撤销补丁...'
  try {
    $newIndex = $indexText.Replace("`r`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />", '').Replace("`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />", '')
    $newIndex = $newIndex.Replace("    <script src=`"js/zh-cn.js`"></script>`r`n", '').Replace("    <script src=`"js/zh-cn.js`"></script>`n", '')
    $newIndex = $newIndex.Replace('<html lang="zh-CN">', '<html lang="en">')
    $overlay = [System.IO.File]::ReadAllText($overlayPath, [System.Text.Encoding]::UTF8)
    $newOverlay = $overlay.Replace("`r`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />", '').Replace("`n    <link rel=`"stylesheet`" href=`"zh-cn.css`" />", '')
    $newOverlay = $newOverlay.Replace("    <script src=`"js/zh-cn.js`"></script>`r`n", '').Replace("    <script src=`"js/zh-cn.js`"></script>`n", '')
    $newOverlay = $newOverlay.Replace('<html lang="zh-CN">', '<html lang="en">')
    $mainText = [System.IO.File]::ReadAllText($mainPath, [System.Text.Encoding]::UTF8)
    $mainPairs = @(
      @("title: '选择 AI 智能体工作的文件夹'", "title: 'Choose the folder the agent works in'"),
      @("title: '向对话添加文件'", "title: 'Add files to the chat'"),
      @("title: '选择技能文件', filters: [{ name: '技能文件',", "title: 'Choose a skill file', filters: [{ name: 'Skill files',"),
      @("title: '选择模型文件文件夹'", "title: 'Choose a folder for model files'")
    )
    foreach ($p in $mainPairs) {
      if ((Count-Text $mainText $p[0]) -ne 1) { throw "main.js 内容与预期不符：$($p[0])" }
      $mainText = $mainText.Replace($p[0], $p[1])
    }
    [System.IO.File]::WriteAllText($indexPath, $newIndex, $utf8)
    [System.IO.File]::WriteAllText($overlayPath, $newOverlay, $utf8)
    [System.IO.File]::WriteAllText($mainPath, $mainText, $utf8)
    Remove-Item -LiteralPath (Join-Path $jsDir 'zh-cn.js') -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath (Join-Path $uiDir 'zh-cn.css') -Force -ErrorAction SilentlyContinue
  } catch {
    Write-Host "反向撤销失败：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
  }
  Write-Step '已撤销补丁。重新启动 LocalMaxxer 后恢复英文界面。'
  exit 0
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($manifest.patchTarget -ne $pkg.version -and -not $Force) {
  Write-Host "备份来自 LocalMaxxer $($manifest.patchTarget)，当前安装的是 $($pkg.version)。" -ForegroundColor Yellow
  Write-Host '直接用旧备份还原可能覆盖新版本文件。建议改为重新安装 LocalMaxxer，或加 -Force 强制还原。'
  exit 1
}

try {
  Copy-Item -LiteralPath (Join-Path $backupDir 'ui\index.html') -Destination $indexPath -Force
  Copy-Item -LiteralPath (Join-Path $backupDir 'ui\pc-overlay.html') -Destination $overlayPath -Force
  Copy-Item -LiteralPath (Join-Path $backupDir 'dist\main\main.js') -Destination $mainPath -Force
  Remove-Item -LiteralPath (Join-Path $jsDir 'zh-cn.js') -Force -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath (Join-Path $uiDir 'zh-cn.css') -Force -ErrorAction SilentlyContinue
} catch {
  Write-Host "还原失败：$($_.Exception.Message)" -ForegroundColor Red
  Write-Host '请先完全退出 LocalMaxxer，然后重试。'
  exit 1
}
Remove-Item -LiteralPath $backupDir -Recurse -Force
Write-Step '汉化补丁已卸载，原始文件已还原。重新启动 LocalMaxxer 后恢复英文界面。'
exit 0
