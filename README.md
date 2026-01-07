# ApkTool-PowerShell

这是一个用于自动化 APK 反编译的 PowerShell 脚本。它结合了 `jadx` 和 `apktool` 的优点，能够将 APK 文件反编译并整理成标准的 Android Studio 项目结构。

## 功能特性

- **自动化流程**：一键完成从 APK 到 Android Studio 可开发项目的转换。
- **源码还原**：利用 `jadx` 强大的 Java 还原能力，并导出 Gradle 项目结构。
- **资源提取**：利用 `apktool` 获取更准确的资源文件（`res`）、资源索引（`resources.arsc`）和清单文件（`AndroidManifest.xml`）。
- **结构优化**：自动将反编译结果迁移到 `app/src/main/` 的标准路径下（包括 `java`, `res`, `assets`, `jniLibs`, `AndroidManifest.xml`）。
- **自动清理**：自动删除反编译过程中的临时文件和冗余目录，保持工作区干净。

## 前置要求

在运行脚本之前，请确保你的系统中已安装以下工具，并已将其路径添加至系统环境变量 `PATH` 中：

1.  **[jadx](https://github.com/skylot/jadx)**: 用于反编译 Java 源码并生成 Gradle 项目结构。
2.  **[apktool](https://ibotpeaches.github.io/Apktool/)**: 用于准确提取和解码 Android 资源。
3.  **PowerShell**: 本脚本在 PowerShell 环境下运行。

## 安装与使用

### 1. 下载脚本
获取 `myapktool.ps1` 文件并保存到你的本地目录。

### 2. 运行脚本
打开 PowerShell，导航到脚本所在目录，执行以下命令（将 `your_app.apk` 替换为你的文件名）：

```powershell
.\myapktool.ps1 -ApkFile "your_app.apk"
```

### 3. 查看结果
脚本运行完成后，会在当前目录下生成一个与 APK 同名的文件夹。该文件夹是一个标准的 Android Studio 项目结构：

```text
your_app/
├── app/
│   └── src/
│       └── main/
│           ├── java/              # 还原后的 Java 源码
│           ├── res/               # 准确还原的资源文件
│           ├── assets/            # 资产文件
│           ├── jniLibs/           # 本地库文件 (.so)
│           └── AndroidManifest.xml  # Android 项目清单
├── build.gradle                   # JADX 导出的 Gradle 配置文件
└── ...
```

## 注意事项

- **执行策略**：如果 PowerShell 提示禁止运行脚本，请运行 `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser` 来放行。
- **反编译效果**：对于深度混淆或加固的 APK，反编译出的源码可能不够完整，仅供学习和分析参考。

## 开源协议

本项目采用 MIT 协议。
