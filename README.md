# ApkTool-PowerShell

这是一个用于自动化 Android APK 和 Java JAR 反编译的 PowerShell 脚本套件。它能够将二进制文件还原为可直接在现代 IDE（Android Studio 或 IntelliJ IDEA）中打开的项目结构。

## 工具组成

本仓库目前包含两个核心脚本：

1.  **`myapktool.ps1`**: 将 APK 文件反编译并整理成标准的 **Android Studio (Gradle)** 项目结构。
2.  **`jartool.ps1`**: 将 JAR 文件（包括 Spring Boot Fat JAR）反编译并重组为标准的 **Maven** 项目结构。

---

## 1. myapktool.ps1 (APK 反编译)

### 功能特性
- **自动化流程**：一键完成从 APK 到 Android Studio 可开发项目的转换。
- **源码还原**：结合 `jadx` 的源码还原能力，自动生成 Gradle 配置文件。
- **资源优化**：利用 `apktool` 提取更精确的资源（`res`）、资产（`assets`）和清单文件。
- **符合规范**：自动将文件迁移到 `app/src/main/` 路径下，保持项目整洁。

### 使用方法
```powershell
.\myapktool.ps1 -ApkFile "your_app.apk"
```

---

## 2. jartool.ps1 (JAR 反编译)

### 功能特性
- **Maven 化重构**：将反编译出的源码和资源重组为标准的 Maven 结构 (`src/main/java`, `src/main/resources`)。
- **智能元数据提取**：
    - 优先从 JAR 内部提取原始的 `pom.xml`。
    - 若无 `pom.xml`，则自动解析 `pom.properties` 或 `MANIFEST.MF` 以恢复项目的 `groupId`、`artifactId`、`version` 及 **JDK 版本**。
- **Spring Boot 支持**：自动识别 Spring Boot 结构，将 `BOOT-INF/classes` 下的资源移动到正确位置，并过滤掉无用的 Loader 源码。
- **自动清理**：自动删除反编译过程中的所有临时文件和 `.class` 残留。

### 使用方法
```powershell
.\jartool.ps1 -JarFile "your_library.jar"
```

---

## 前置要求

在运行脚本之前，请确保你的系统中已安装以下工具，并已将其路径添加至系统环境变量 `PATH` 中：

1.  **[jadx](https://github.com/skylot/jadx)**: 核心反编译引擎（所有工具必需）。
2.  **[apktool](https://ibotpeaches.github.io/Apktool/)**: 用于高保真还原 Android 资源（`myapktool.ps1` 必需）。
3.  **JDK (Java Development Kit)**: 需要其中的 `jar` 命令来提取元数据（`jartool.ps1` 必需）。
4.  **PowerShell**: 推荐使用 PowerShell 5.1 或 7+。

## 注意事项

-   **执行策略**：如果 PowerShell 提示禁止运行脚本，请管理员权限运行：
    ```powershell
    Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
    ```
-   **反编译效果**：对于深度混淆或加固的文件，反编译结果可能不完整或存在语法错误，仅供学习和分析参考。

## 开源协议

本项目采用 MIT 协议。
