param (
    [Parameter(Mandatory=$true)]
    [string]$JarFile
)

# 1. 检查文件是否存在
if (-not (Test-Path $JarFile)) {
    Write-Host "错误: 找不到文件 $JarFile" -ForegroundColor Red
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
Check-Command "jar"

# 3. 获取路径信息
# ... (保持之前的路径逻辑)
$JarFullPath = (Resolve-Path $JarFile).Path
$BaseName = [System.IO.Path]::GetFileNameWithoutExtension($JarFullPath)
$ProjectDir = Join-Path $PSScriptRoot $BaseName
$TempDir = Join-Path $PSScriptRoot "temp_jadx_out"

Write-Host ">>> 开始反编译 JAR: $JarFullPath" -ForegroundColor Cyan
Write-Host ">>> 目标 Maven 项目目录: $ProjectDir" -ForegroundColor Cyan

# ... (清理逻辑)
if (Test-Path $ProjectDir) { 
    Write-Host "警告: 目标目录 $ProjectDir 已存在，正在删除..." -ForegroundColor Yellow
    Remove-Item -Path $ProjectDir -Recurse -Force 
}
if (Test-Path $TempDir) { Remove-Item -Path $TempDir -Recurse -Force }

# 5. 执行 JADX 反编译
Write-Host "`n[1/3] 正在反编译源码..." -ForegroundColor Yellow
jadx -d "$TempDir" "$JarFullPath"
Start-Sleep -Seconds 2

# 6. 提取元数据
Write-Host "`n>>> 正在提取 JAR 元数据..." -ForegroundColor Gray
$MetaTemp = Join-Path $PSScriptRoot "temp_meta_extract"
if (Test-Path $MetaTemp) { Remove-Item -Path $MetaTemp -Recurse -Force }
New-Item -ItemType Directory -Path $MetaTemp -Force | Out-Null
Push-Location $MetaTemp
& jar xf "$JarFullPath" META-INF
Pop-Location

# 8. 移动源码与资源
Write-Host "`n[2/3] 正在构建 Maven 目录结构..." -ForegroundColor Yellow

$SrcMainJava = Join-Path $ProjectDir "src\main\java"
$SrcMainRes = Join-Path $ProjectDir "src\main\resources"

New-Item -ItemType Directory -Path $SrcMainJava -Force | Out-Null
New-Item -ItemType Directory -Path $SrcMainRes -Force | Out-Null

$JadxSources = Join-Path $TempDir "sources"
$JadxResources = Join-Path $TempDir "resources"

# --- Spring Boot 特殊处理 ---
$BootInfClasses = Join-Path $JadxResources "BOOT-INF\classes"
if (Test-Path $BootInfClasses) {
    Write-Host ">>> 检测到 Spring Boot 结构，正在重修路径..." -ForegroundColor Cyan
    
    # 1. 尝试从 BOOT-INF/classes 移动资源 (排除 .class)
    Get-ChildItem -Path $BootInfClasses -Recurse | Where-Object { -not $_.PSIsContainer -and $_.Name -notlike "*.class" } | ForEach-Object {
        $RelativePath = $_.FullName.Substring($BootInfClasses.Length + 1)
        $DestFile = Join-Path $SrcMainRes $RelativePath
        $DestDir = [System.IO.Path]::GetDirectoryName($DestFile)
        if (-not (Test-Path $DestDir)) { New-Item -ItemType Directory -Path $DestDir -Force | Out-Null }
        Copy-Item -Path $_.FullName -Destination $DestFile -Force
    }
}

# 9. 移动通用源码
if (Test-Path $JadxSources) {
    Write-Host ">>> 移动源码到 src/main/java..." -ForegroundColor Gray
    # 排除常见的 Spring Boot Loader 源码 (通常不需要)
    Get-ChildItem -Path $JadxSources | Where-Object { $_.Name -ne "org" } | ForEach-Object {
        Move-Item -Path $_.FullName -Destination $SrcMainJava -Force
    }
    # 如果 org 下面不是 springframework/boot/loader，可能还是需要的，这里简单处理
    $OrgDir = Join-Path $JadxSources "org"
    if (Test-Path $OrgDir) {
        Get-ChildItem -Path $OrgDir | Where-Object { $_.Name -ne "springframework" } | ForEach-Object {
            $dest = Join-Path $SrcMainJava "org"
            if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            Move-Item -Path $_.FullName -Destination $dest -Force
        }
    }
}

# 10. 移动通用资源 (排除 .class 和特定目录)
if (Test-Path $JadxResources) {
    Write-Host ">>> 移动资源到 src/main/resources..." -ForegroundColor Gray
    # 排除不需要的目录和文件
    $Excludes = @("BOOT-INF", "lib", "META-INF", "org")
    Get-ChildItem -Path $JadxResources -Exclude "*.java", "*.class" | Where-Object { $_.Name -notin $Excludes } | ForEach-Object {
        $dest = Join-Path $SrcMainRes $_.Name
        if ($_.PSIsContainer -and (Test-Path $dest)) {
            Copy-Item -Path $_.FullName -Destination $SrcMainRes -Recurse -Force
            Remove-Item -Path $_.FullName -Recurse -Force
        } else {
            if (-not (Test-Path $dest)) {
                Move-Item -Path $_.FullName -Destination $SrcMainRes -Force
            }
        }
    }
}

# 11. 兜底：删除资源目录中任何残留的 .class 文件
Get-ChildItem -Path $SrcMainRes -Filter "*.class" -Recurse | Remove-Item -Force

# 10. 生成/提取 pom.xml
Write-Host "`n[3/3] 正在生成/提取 pom.xml..." -ForegroundColor Yellow

$FinalGroupId = "com.decompile"
$FinalArtifactId = $BaseName
$FinalVersion = "1.0-SNAPSHOT"
$FinalJdkVersion = "8"
$ImplTitle = $null

# 1. 优先解析 MANIFEST.MF 获取主项目标识
$ManifestFiles = Get-ChildItem -Path $MetaTemp -Filter "MANIFEST.MF" -Recurse -ErrorAction SilentlyContinue
if ($ManifestFiles.Count -gt 0) {
    $ManifestContent = Get-Content $ManifestFiles[0].FullName -Raw
    if ($ManifestContent -match "(?m)^Implementation-Title:\s*(.*)\r?$") {
        $ImplTitle = $Matches[1].Trim()
        $FinalArtifactId = $ImplTitle -replace "\s+", "-"
    }
    if ($ManifestContent -match "(?m)^Implementation-Version:\s*(.*)\r?$") { $FinalVersion = $Matches[1].Trim() }
    if ($ManifestContent -match "(?m)^Build-Jdk-Spec:\s*(\d+)") { $FinalJdkVersion = $Matches[1].Trim() }
    elseif ($ManifestContent -match "(?m)^Created-By:.*?\s+(\d+)") { $FinalJdkVersion = $Matches[1].Trim() }
}

# 2. 解析 pom.properties 获取精确坐标
$PropsFiles = Get-ChildItem -Path $MetaTemp -Filter "pom.properties" -Recurse -ErrorAction SilentlyContinue
if ($PropsFiles.Count -gt 0) {
    $TargetProps = $null
    if ($null -ne $ImplTitle) {
        $TargetProps = $PropsFiles | Where-Object { $_.FullName -match [regex]::Escape($ImplTitle) } | Select-Object -First 1
    }
    if ($null -eq $TargetProps) { $TargetProps = $PropsFiles[0] }

    $PropsContent = Get-Content $TargetProps.FullName -Raw
    if ($PropsContent -match "(?m)^groupId=(.*)\r?$") { $FinalGroupId = $Matches[1].Trim() }
    if ($PropsContent -match "(?m)^artifactId=(.*)\r?$") { $FinalArtifactId = $Matches[1].Trim() }
    if ($PropsContent -match "(?m)^version=(.*)\r?$") { $FinalVersion = $Matches[1].Trim() }
}

# 3. 确定使用哪个 pom.xml
$OldPoms = Get-ChildItem -Path $MetaTemp -Filter "pom.xml" -Recurse -ErrorAction SilentlyContinue
$TargetPom = $null
if ($OldPoms.Count -gt 0) {
    if ($null -ne $ImplTitle) {
        $TargetPom = $OldPoms | Where-Object { $_.FullName -match [regex]::Escape($ImplTitle) } | Select-Object -First 1
    }
    if ($null -eq $TargetPom) { $TargetPom = $OldPoms[0] }
    
    Write-Host ">>> 发现并使用原始 pom.xml: $($TargetPom.FullName)" -ForegroundColor Green
    Copy-Item -Path $TargetPom.FullName -Destination (Join-Path $ProjectDir "pom.xml") -Force
} else {
    Write-Host ">>> 未发现原始 pom.xml，正在生成..." -ForegroundColor Gray
    $PomContent = @"
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>$FinalGroupId</groupId>
    <artifactId>$FinalArtifactId</artifactId>
    <version>$FinalVersion</version>
    <properties>
        <maven.compiler.source>$FinalJdkVersion</maven.compiler.source>
        <maven.compiler.target>$FinalJdkVersion</maven.compiler.target>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
    </properties>
</project>
"@
    $PomContent | Out-File -FilePath (Join-Path $ProjectDir "pom.xml") -Encoding utf8
}

# 11. 清理
if (Test-Path $TempDir) { Remove-Item -Path $TempDir -Recurse -Force }
if (Test-Path $MetaTemp) { Remove-Item -Path $MetaTemp -Recurse -Force }

Write-Host "`n==========================================" -ForegroundColor Green
Write-Host "反编译完成！项目已转换为标准 Maven 结构。" -ForegroundColor Green
Write-Host "项目目录: $ProjectDir" -ForegroundColor White
Write-Host "坐标: $FinalGroupId : $FinalArtifactId : $FinalVersion (JDK $FinalJdkVersion)" -ForegroundColor Gray
Write-Host "==========================================" -ForegroundColor Green
