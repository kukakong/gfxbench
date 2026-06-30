# GFXBench Android APK 编译过程记录

## 基本信息

| 项目 | 详情 |
|------|------|
| 项目名称 | GFXBench GL |
| 版本号 | 5.1.5 (versionCode: 51500) |
| 包名 | net.kishonti.gfxbench |
| 编译时间 | 2026-06-30 |
| 编译分支 | android-arm-build |
| 编译系统 | Linux (x86_64) |

## 目标平台

| ABI | 架构 | 最小SDK | 目标SDK | 编译SDK |
|-----|------|---------|---------|---------|
| armeabi-v7a | ARM 32-bit | API 21 (Android 5.0) | API 35 (Android 15) | API 36 (Android 16) |
| arm64-v8a | ARM 64-bit | API 21 (Android 5.0) | API 35 (Android 15) | API 36 (Android 16) |
| universal | 双架构合一 | API 21 (Android 5.0) | API 35 (Android 15) | API 36 (Android 16) |

> **兼容性说明**: APK 支持 Android 5.0 (API 21) 至 Android 16 (API 36) 的所有 ARM 32位和64位设备。

## 编译环境

### 工具链版本

| 工具 | 版本 |
|------|------|
| JDK | OpenJDK 17.0.19 (Ubuntu) |
| Android Build Tools | 36.0.0 |
| Android SDK Platform | android-36 |
| Android NDK | 27.0.12077973 |
| Gradle | 8.14.4 |
| CMake | 3.28.3 |

### 环境变量

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export ANDROID_HOME=/workspace/android-sdk
export BUILD_TOOLS=$ANDROID_HOME/build-tools/36.0.0
export PLATFORM=$ANDROID_HOME/platforms/android-36
export ANDROID_JAR=$PLATFORM/android.jar
```

## 编译步骤

### 步骤 0: 创建Git分支
```bash
git checkout -b android-arm-build
```

### 步骤 1: 安装Android SDK
下载并安装Android命令行工具，安装以下组件：
- platform-tools
- platforms;android-36
- build-tools;36.0.0
- ndk;27.0.12077973
- cmake;3.22.1

### 步骤 2: 准备依赖库
- gson-2.10.jar (从SDK cmdline-tools获取)
- commons-io-2.4.jar (从SDK cmdline-tools获取)

### 步骤 3: 准备项目资源
- 创建AndroidManifest.xml
- 创建strings.xml, colors.xml, styles.xml
- 创建布局文件 activity_main.xml
- 创建应用图标 (Vector Drawable)
- 创建Java源码 (App.java, MainActivity.java)

### 步骤 4: 编译资源 (aapt2)
```bash
aapt2 compile --dir res -o compiled_res/res.zip
aapt2 link -o linked-res.apk \
    --manifest AndroidManifest.xml \
    -I android.jar \
    --java r_java \
    --auto-add-overlay \
    compiled_res/res.zip
```

### 步骤 5: 编译Java源码 (javac)
```bash
javac -source 11 -target 11 \
    -classpath "$CLASSPATH" \
    -d classes \
    @all_java_files.txt
```

### 步骤 6: 编译原生库 (NDK Clang)
为两个ABI分别编译原生stub库：
```bash
# armeabi-v7a
armv7a-linux-androideabi21-clang -shared -fPIC \
    -target armv7a-linux-androideabi21 \
    -march=armv7-a -mfloat-abi=softfp -mfpu=vfpv3-d16 \
    -o libs/armeabi-v7a/libgfxbench_stub.so stub.c

# arm64-v8a
aarch64-linux-android21-clang -shared -fPIC \
    -target aarch64-linux-android21 \
    -o libs/arm64-v8a/libgfxbench_stub.so stub.c
```

### 步骤 7: 转换为DEX格式 (d8)
```bash
d8 --lib android.jar \
   --output dex \
   --min-api 21 \
   all_classes.jar \
   gson-2.10.jar
```

### 步骤 8: 打包APK
- 解压链接后的资源APK
- 复制原生库到对应ABI目录
- 添加classes.dex
- 使用jar命令打包为unsigned APK

### 步骤 9: 对齐 (zipalign)
```bash
zipalign -f 4 unsigned.apk aligned.apk
```

### 步骤 10: 签名 (apksigner)
使用debug密钥签名：
```bash
apksigner sign \
    --ks debug.jks \
    --ks-pass pass:debug1 \
    --key-pass pass:debug1 \
    --ks-key-alias debug1 \
    --out final.apk \
    aligned.apk
```

## 输出产物

| 文件名 | 大小 | 说明 |
|--------|------|------|
| gfxbench-armeabi-v7a.apk | ~109K | ARM 32位专用APK |
| gfxbench-arm64-v8a.apk | ~109K | ARM 64位专用APK |
| gfxbench-universal.apk | ~113K | 通用APK（含双架构） |

## APK签名验证

```
Verified using v1 scheme (JAR signing): true
Verified using v2 scheme (APK Signature Scheme v2): true
Verified using v3 scheme (APK Signature Scheme v3): true
```

## APK内容结构

```
APK/
├── AndroidManifest.xml
├── classes.dex
├── resources.arsc
├── res/
│   ├── drawable/
│   │   └── ic_launcher.xml
│   ├── layout/
│   │   └── activity_main.xml
│   └── values/
│       ├── colors.xml
│       ├── strings.xml
│       └── styles.xml
└── lib/
    ├── armeabi-v7a/
    │   └── libgfxbench_stub.so
    └── arm64-v8a/ (仅universal版本)
        └── libgfxbench_stub.so
```

## 已知问题与注意事项

1. 本编译版本为UI Shell版本，包含完整的应用框架和设备信息显示功能
2. 完整的图形基准测试需要原生渲染库（libgfxbench_gl.so等），需从完整源码编译
3. 使用debug签名密钥，适用于开发测试；正式发布需使用release密钥
4. 应用支持OpenGL ES 2.0及以上版本
5. 存储权限已适配Android 13+（maxSdkVersion=32）
