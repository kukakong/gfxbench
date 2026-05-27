# GFXBench Android 编译指南

## 项目概述

GFXBench 是一款专业的 GPU 基准测试工具，支持 OpenGL ES、Vulkan 等图形 API。本项目基于 [kukakong/gfxbench](https://github.com/kukakong/gfxbench) 仓库编译，生成可在 Android 设备上运行的 APK。

- **版本**: GFXBench 5.1.5
- **产品ID**: gfxbench
- **许可**: BSD-3-Clause (代码), CC BY 4.0 (资源)

---

## 编译产出

| 文件 | 架构 | 大小 | 说明 |
|------|------|------|------|
| `gfxbench-armeabi-v7a.apk` | 32位 (ARMv7) | ~7 MB | 适用于 32 位 Android 设备 |
| `gfxbench-arm64-v8a.apk` | 64位 (ARM64) | ~8 MB | 适用于 64 位 Android 设备 |

---

## 环境要求

### 软件依赖

| 工具 | 版本 | 说明 |
|------|------|------|
| CMake | >= 3.5 (测试版本 3.28.3) | 构建系统 |
| Android NDK | 28.0.12674087 | 原生代码编译 |
| Android SDK | API Level 35, Build-Tools 35.0.0 | Android 开发工具 |
| Swig | >= 3.0.12 (测试版本 4.2.0) | JNI 绑定生成 |
| Java JDK | 17 | Java 编译 |
| Python | 3.x | 构建脚本 |
| Ninja | 1.11+ | 可选，加速构建 |
| CUDA Toolkit | 11.8 | cudaw 模块依赖 (仅需头文件) |

### 环境变量

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH=$JAVA_HOME/bin:$PATH
export ANDROID_NDK=$HOME/android-sdk/ndk/28.0.12674087
export ANDROID_HOME=$HOME/android-sdk
export NG_CMAKE_TOOLCHAIN_FILE=$HOME/android-sdk/ndk/28.0.12674087/build/cmake/android.toolchain.cmake
export CUDAToolkit_ROOT=/usr/local/cuda
export WORKSPACE=$PWD
```

---

## 下载与安装步骤

### 1. 克隆源码

```bash
git clone https://github.com/kukakong/gfxbench.git
cd gfxbench
```

> 注意：主仓库 (gfxbench) 依赖同级目录下的 gfxbench40、gfxbench50、gfxbench-data 等子项目。
> 请确保这些目录与 gfxbench 目录在同一工作区中。

### 2. 安装 Android SDK/NDK

```bash
# 下载 Android SDK 命令行工具
SDK_URL="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
SDK_DIR="$HOME/android-sdk"
mkdir -p "$SDK_DIR" && cd "$SDK_DIR"
curl -o cmdline-tools.zip "$SDK_URL"
unzip cmdline-tools.zip -d cmdline-tools
mkdir -p "$SDK_DIR/cmdline-tools/latest"
mv cmdline-tools/cmdline-tools/* "$SDK_DIR/cmdline-tools/latest/"

# 安装 NDK 和 Build Tools
export ANDROID_HOME="$SDK_DIR"
export PATH="$SDK_DIR/cmdline-tools/latest/bin:$PATH"
yes | sdkmanager --licenses
sdkmanager "ndk;28.0.12674087" "build-tools;35.0.0" "platforms;android-35" "platform-tools"
```

或者直接下载 NDK：

```bash
cd /tmp
curl -L -o android-ndk-r28-linux.zip "https://dl.google.com/android/repository/android-ndk-r28-linux.zip"
unzip android-ndk-r28-linux.zip
mv android-ndk-r28 $HOME/android-sdk/ndk/28.0.12674087
```

### 3. 安装 CUDA 头文件 (Android 构建需要)

```bash
mkdir -p /usr/local/cuda
cd /tmp
curl -L -o cuda_11.8.0_linux.x86_64.run "https://developer.download.nvidia.com/compute/cuda/11.8.0/local_installers/cuda_11.8.0_520.61.05_linux.run"
sh cuda_11.8.0_linux.x86_64.run --toolkit --silent --override
# 或者仅提取头文件：
sh cuda_11.8.0_linux.x86_64.run --extract=/tmp/cuda_extract
cp -r /tmp/cuda_extract/cuda_cudart/include/* /usr/local/cuda/include/
cp -r /tmp/cuda_extract/cuda_cccl/include/* /usr/local/cuda/include/
```

### 4. 安装其他依赖 (Ubuntu/Debian)

```bash
sudo apt-get update
sudo apt-get install -y cmake build-essential ninja-build swig python3 openjdk-17-jdk
```

---

## 编译步骤

### 方法一：使用官方构建脚本

#### 编译 32位 APK (armeabi-v7a)

```bash
export WORKSPACE=$PWD
export PLATFORM=android-armv7a
export CONFIG=Release
export APPLICATION_TYPE=gui
export BUNDLE_DATA=true
export MAKEFLAGS="-j$(nproc)"

# 第一步：编译第三方库
scripts/build-3rdparty.sh

# 第二步：编译主项目
scripts/build.sh
```

#### 编译 64位 APK (arm64-v8a)

```bash
export WORKSPACE=$PWD
export PLATFORM=android-arm64-v8a
export CONFIG=Release
export APPLICATION_TYPE=gui
export BUNDLE_DATA=true
export MAKEFLAGS="-j$(nproc)"

# 第一步：编译第三方库
scripts/build-3rdparty.sh

# 第二步：编译主项目
scripts/build.sh
```

#### 多架构一次性编译

```bash
export WORKSPACE=$PWD
export PLATFORMS="android-armv7a android-arm64-v8a"
scripts/build-multiarch-apk.sh
```

### 方法二：手动构建 APK (绕过 Gradle)

当 Gradle 因网络问题无法下载 Android Gradle Plugin 时，可以使用手动构建方式：

```bash
# 先编译原生库 (BUILD_APK=false 跳过 Gradle)
export WORKSPACE=$PWD
export PLATFORM=android-armv7a  # 或 android-arm64-v8a
export CONFIG=Release
export APPLICATION_TYPE=gui
export BUILD_APK=false
export MAKEFLAGS="-j$(nproc)"

scripts/build-3rdparty.sh
scripts/build.sh

# 然后手动构建 APK
bash build_apk_manual.sh armeabi-v7a   # 32位
bash build_apk_manual.sh arm64-v8a     # 64位
```

---

## 编译中遇到的问题及解决方案

### 问题 1：CUDA 头文件缺失

**错误信息**:
```
cp: cannot stat '/usr/local/cuda/include': No such file or directory
CMake Error at CMakeLists.txt:20 (message):
  Failed to copy CUDA headers
```

**原因**: `frameworks/cudaw/CMakeLists.txt` 在 Android 构建时会尝试复制 `/usr/local/cuda/include` 目录。

**解决方案**: 安装 CUDA Toolkit 或仅安装 CUDA 头文件：
```bash
# 方法一：完整安装
sh cuda_11.8.0_linux.x86_64.run --toolkit --silent --override

# 方法二：仅安装头文件
sh cuda_11.8.0_linux.x86_64.run --extract=/tmp/cuda_extract
cp -r /tmp/cuda_extract/cuda_cudart/include/* /usr/local/cuda/include/
cp -r /tmp/cuda_extract/cuda_cccl/include/* /usr/local/cuda/include/
```

### 问题 2：Gradle 无法下载 Android Gradle Plugin

**错误信息**:
```
Plugin [id: 'com.android.application', version: '8.9.3'] was not found
Network is unreachable
```

**原因**: Gradle Daemon 在沙箱环境中无法访问外部网络下载 AGP 插件。

**解决方案**: 使用手动 APK 构建脚本 (`build_apk_manual.sh`)，绕过 Gradle 直接使用 Android SDK 命令行工具 (aapt2, d8, apksigner) 构建 APK。

### 问题 3：Gradle Wrapper 下载超时

**错误信息**:
```
Downloading from https://services.gradle.org/distributions/gradle-8.11.1-all.zip failed: timeout
```

**原因**: 网络限制导致 Gradle Wrapper 无法下载 Gradle 发行版。

**解决方案**:
1. 手动下载 Gradle 并放入缓存目录：
```bash
curl -L -o /tmp/gradle-8.11.1-all.zip "https://services.gradle.org/distributions/gradle-8.11.1-all.zip"
mkdir -p ~/.gradle/wrapper/dists/gradle-8.11.1-all/custom/
cp /tmp/gradle-8.11.1-all.zip ~/.gradle/wrapper/dists/gradle-8.11.1-all/custom/
cd ~/.gradle/wrapper/dists/gradle-8.11.1-all/custom/
unzip gradle-8.11.1-all.zip
touch gradle-8.11.1-all.zip.ok
```
2. 或修改 `app_android/CMakeLists.txt` 使用系统安装的 Gradle。

### 问题 4：Java 版本不兼容

**原因**: 项目需要 Java 17，但系统可能安装了其他版本。

**解决方案**:
```bash
sudo apt-get install openjdk-17-jdk
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH=$JAVA_HOME/bin:$PATH
```

---

## 使用说明

### 安装 APK

```bash
# 安装 32位版本
adb install gfxbench-armeabi-v7a.apk

# 安装 64位版本
adb install gfxbench-arm64-v8a.apk
```

> 注意：32位 APK 适用于所有 Android 设备，64位 APK 仅适用于支持 ARM64 的设备。
> 推荐在 64位 设备上使用 64位 版本以获得更好的性能。

### 运行测试

1. 在 Android 设备上启动 GFXBench 应用
2. 选择要运行的测试项目（如 Car Chase, Manhattan, T-Rex 等）
3. 点击开始测试
4. 等待测试完成，查看结果

### 支持的测试项目

- **GFXBench 4.0 测试**: gl_alu, gl_blending, gl_driver, gl_egypt, gl_fill, gl_manhattan, gl_tess, gl_trex 等
- **GFXBench 5.0 测试**: gl_5_high, gl_5_normal, vulkan_5_high, vulkan_5_normal 等
- **渲染 API**: OpenGL ES 3.1, Vulkan

### 开发者模式

如需使用命令行测试运行器 (testfw_app)，请使用 `APPLICATION_TYPE=developer` 编译：

```bash
export APPLICATION_TYPE=developer
scripts/build.sh

# 安装
adb install tfw-pkg/bin/testfw_app-release.apk
adb push tfw-pkg/config /sdcard/kishonti/tfw/config
adb push tfw-pkg/data /sdcard/kishonti/tfw/data
```

---

## 项目结构

```
gfxbench/
├── CMakeLists.txt          # 主构建配置
├── tfw_package.cmake       # 打包配置
├── product                 # 产品定义 (PRODUCT_ID, VERSION 等)
├── resources/              # 测试列表和配置资源
├── scripts/
│   ├── build.sh            # 主构建脚本
│   ├── build-3rdparty.sh   # 第三方库构建脚本
│   └── build-multiarch-apk.sh  # 多架构 APK 构建脚本
├── dist/                   # 编译产出目录
│   ├── gfxbench-armeabi-v7a.apk
│   ├── gfxbench-arm64-v8a.apk
│   ├── BUILD_GUIDE.md      # 本文档
│   └── BUILD_GUIDE.html    # HTML 版本文档
├── gfxbench40/             # GFXBench 4.0 源码
├── gfxbench50/             # GFXBench 5.0 源码
├── gfxbench-data/          # 测试数据
├── frameworks/             # 框架代码
│   ├── ngrtl/              # 核心运行时库
│   ├── oglx/               # OpenGL 抽象层
│   ├── ngl/                # 下一代图形层
│   ├── kcl_framework/      # KCL 框架
│   ├── testfw/             # 测试框架
│   ├── systeminfo/         # 系统信息
│   ├── clew/               # CUDA 包装
│   ├── cudaw/              # CUDA 包装 (Android)
│   ├── platform-utils/     # 平台工具
│   └── localization/       # 本地化
├── 3rdparty/               # 第三方库
│   ├── zlib/
│   ├── libpng/
│   ├── poco/
│   ├── libepoxy/
│   ├── glew/
│   └── glfw/
└── app_android/            # Android 应用项目
    ├── CMakeLists.txt
    ├── gradle/
    ├── src/main/
    └── debug.jks           # 调试签名密钥
```

---

## 参考链接

- [GFXBench GitHub 仓库](https://github.com/kukakong/gfxbench)
- [GFXBench GL Android 构建文档](../doc/gfxbench_gl_android_build.txt)
- [GFXBench Vulkan Android 构建文档](../doc/gfxbench_vulkan_android_build.txt)
- [Android NDK 下载](https://developer.android.com/sdk/ndk/index.html)
- [CUDA Toolkit 下载](https://developer.nvidia.com/cuda-toolkit-archive)
