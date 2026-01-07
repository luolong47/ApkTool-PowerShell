param (
    [Parameter(Mandatory=$true)]
    [string]$ApkFile
)

# 1. 检查文件是否存在
if (-not (Test-Path $ApkFile)) {
    Write-Host "错误: 找不到文件 $ApkFile" -ForegroundColor Red
    exit 1
}

# 2. 检查必要的外部命令是否存在
function Check-Command($CommandName) {
    if (-not (Get-Command $CommandName -ErrorAction SilentlyContinue)) {
        Write-Host "错误: 找不到命令 '$CommandName'，请确保已安装并将其路径添加到系统 PATH。" -ForegroundColor Red
        exit 1
    }
}

Check-Command "jadx"
Check-Command "apktool"

# 3. 获取路径信息
$ApkFullPath = (Resolve-Path $ApkFile).Path
$BaseName = [System.IO.Path]::GetFileNameWithoutExtension($ApkFullPath)
$ProjectDir = Join-Path $PSScriptRoot $BaseName
$TempApktoolDir = Join-Path $PSScriptRoot "temp_apktool_res"

Write-Host ">>> 开始反编译: $ApkFullPath" -ForegroundColor Cyan
Write-Host ">>> 目标项目目录: $ProjectDir" -ForegroundColor Cyan

# 4. 清理旧的目录
if (Test-Path $ProjectDir) { Remove-Item -Path $ProjectDir -Recurse -Force }
if (Test-Path $TempApktoolDir) { Remove-Item -Path $TempApktoolDir -Recurse -Force }

# 5. 执行 JADX 反编译 (获取 Java 源码和 Gradle 项目结构)
Write-Host "`n[1/2] 正在生成 Android Studio 项目结构及 Java 源码..." -ForegroundColor Yellow
jadx -d "$ProjectDir" "$ApkFullPath" --export-gradle

# 6. 执行 Apktool 反编译 (获取更准确的资源和 XML)
Write-Host "`n[2/2] 正在使用 Apktool 提取优化资源..." -ForegroundColor Yellow
apktool d "$ApkFullPath" -o "$TempApktoolDir" --force

# 7. 调整目录结构为标准 Android Studio 项目
Write-Host "`n>>> 正在同步资源并调整目录结构..." -ForegroundColor Yellow

$AppMainDir = Join-Path $ProjectDir "app\src\main"
if (-not (Test-Path $AppMainDir)) {
    New-Item -ItemType Directory -Path $AppMainDir -Force | Out-Null
}

# 定义目标路径
$JavaDir = Join-Path $AppMainDir "java"
$ResDir = Join-Path $AppMainDir "res"
$AssetsDir = Join-Path $AppMainDir "assets"
$LibDir = Join-Path $AppMainDir "jniLibs"
$ManifestFile = Join-Path $AppMainDir "AndroidManifest.xml"

# 清理 JADX 自动生成的 resources 文件夹 (通常不完整)
$JadxResDir = Join-Path $AppMainDir "resources"
if (Test-Path $JadxResDir) { Remove-Item -Path $JadxResDir -Recurse -Force }

# 从 Apktool 移动资源到标准位置
if (Test-Path (Join-Path $TempApktoolDir "res")) {
    Move-Item -Path (Join-Path $TempApktoolDir "res") -Destination $ResDir -Force
}
if (Test-Path (Join-Path $TempApktoolDir "assets")) {
    Move-Item -Path (Join-Path $TempApktoolDir "assets") -Destination $AssetsDir -Force
}
if (Test-Path (Join-Path $TempApktoolDir "lib")) {
    Move-Item -Path (Join-Path $TempApktoolDir "lib") -Destination $LibDir -Force
}
if (Test-Path (Join-Path $TempApktoolDir "AndroidManifest.xml")) {
    Move-Item -Path (Join-Path $TempApktoolDir "AndroidManifest.xml") -Destination $ManifestFile -Force
}

# 8. 清理中间过程文件
Write-Host "`n>>> 正在清理中间过程文件..." -ForegroundColor Yellow

# 删除 Apktool 临时目录
if (Test-Path $TempApktoolDir) { Remove-Item -Path $TempApktoolDir -Recurse -Force }

# 删除根目录下可能存在的 sources/resources 副本 (JADX 有时会生成在根目录)
$GenericSources = Join-Path $ProjectDir "sources"
$GenericResources = Join-Path $ProjectDir "resources"
if (Test-Path $GenericSources) { Remove-Item -Path $GenericSources -Recurse -Force }
if (Test-Path $GenericResources) { Remove-Item -Path $GenericResources -Recurse -Force }

Write-Host "`n==========================================" -ForegroundColor Green
Write-Host "反编译完成！项目已转换为标准 Android Studio 结构。" -ForegroundColor Green
Write-Host "项目根目录: $ProjectDir" -ForegroundColor White
Write-Host "源码路径: $JavaDir" -ForegroundColor Gray
Write-Host "资源路径: $ResDir" -ForegroundColor Gray
Write-Host "==========================================" -ForegroundColor Green
