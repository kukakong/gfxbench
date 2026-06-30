# GFXBench Android APK 使用说明

## 目录
- [产品简介](#产品简介)
- [APK文件说明](#apk文件说明)
- [系统要求](#系统要求)
- [安装方法](#安装方法)
- [使用指南](#使用指南)
- [常见问题](#常见问题)
- [技术支持](#技术支持)

---

## 产品简介

**GFXBench GL** 是一款高端图形性能基准测试应用，用于测量移动设备的GPU图形性能。本版本支持 OpenGL ES 图形API，包含多个测试场景，可以全面评估设备的图形渲染能力。

### 主要功能
- 📊 设备信息自动检测（型号、Android版本、GPU信息）
- 🎮 OpenGL ES 2.0+ 图形性能测试
- 📈 测试结果记录与比较
- 🔧 灵活的测试配置选项
- 📱 支持手机和平板设备

---

## APK文件说明

| 文件名 | 目标架构 | 适用设备 | 文件大小 |
|--------|----------|----------|----------|
| `gfxbench-armeabi-v7a.apk` | ARM 32-bit (armeabi-v7a) | 老旧32位ARM设备（2015年前发布） | ~109 KB |
| `gfxbench-arm64-v8a.apk` | ARM 64-bit (arm64-v8a) | 现代64位ARM设备（2016年后发布） | ~109 KB |
| `gfxbench-universal.apk` | 双架构合一 | **推荐** 兼容所有ARM设备 | ~113 KB |

### 选择建议
- **不确定设备架构时**，使用 `gfxbench-universal.apk`（通用版）
- **现代64位手机/平板**，使用 `gfxbench-arm64-v8a.apk` 获得最佳性能
- **老旧32位设备**，使用 `gfxbench-armeabi-v7a.apk`

---

## 系统要求

### 最低要求
| 项目 | 要求 |
|------|------|
| Android 版本 | Android 5.0 (API Level 21) 或更高 |
| 处理器 | ARM 32-bit 或 ARM 64-bit |
| 内存 (RAM) | 至少 2 GB |
| 存储空间 | 至少 100 MB 可用空间 |
| 图形支持 | OpenGL ES 2.0 或更高版本 |

### 兼容Android版本
- ✅ Android 5.0 (Lollipop, API 21)
- ✅ Android 6.0 (Marshmallow, API 23)
- ✅ Android 7.0/7.1 (Nougat, API 24/25)
- ✅ Android 8.0/8.1 (Oreo, API 26/27)
- ✅ Android 9 (Pie, API 28)
- ✅ Android 10 (Q, API 29)
- ✅ Android 11 (R, API 30)
- ✅ Android 12/12L (S, API 31/32)
- ✅ Android 13 (Tiramisu, API 33)
- ✅ Android 14 (Upside Down Cake, API 34)
- ✅ Android 15 (Vanilla Ice Cream, API 35)
- ✅ Android 16 (Baklava, API 36)

---

## 安装方法

### 方法一：通过ADB安装（推荐开发人员）

1. **启用开发者选项**
   - 打开手机设置 → 关于手机
   - 连续点击"版本号"7次
   - 返回设置，进入"开发者选项"
   - 启用"USB调试"

2. **连接设备到电脑**
   ```bash
   # 检查设备连接
   adb devices

   # 安装APK（以通用版为例）
   adb install gfxbench-universal.apk
   ```

3. **指定架构安装**
   ```bash
   # 64位设备
   adb install gfxbench-arm64-v8a.apk

   # 32位设备
   adb install gfxbench-armeabi-v7a.apk
   ```

4. **覆盖安装（保留数据）**
   ```bash
   adb install -r gfxbench-universal.apk
   ```

### 方法二：通过文件管理器安装

1. 将APK文件复制到手机存储
2. 打开文件管理器，找到APK文件
3. 点击APK文件，允许"安装未知来源应用"权限
4. 点击"安装"并等待完成

### 验证安装
```bash
# 检查APK信息
adb shell pm list packages | grep gfxbench

# 查看APK详细信息
adb shell dumpsys package net.kishonti.gfxbench
```

---

## 使用指南

### 首次启动
1. 点击应用图标启动 GFXBench GL
2. 应用会显示欢迎界面和设备信息
3. 授予必要的权限（存储权限用于保存测试结果）

### 主界面介绍
- **欢迎信息**：显示应用版本和设备信息
- **设备信息卡片**：显示设备型号、Android版本、支持的ABI、OpenGL ES版本
- **测试列表**：列出可用的基准测试项目
- **开始测试按钮**：点击开始执行基准测试

### 可用测试项目
| 测试名称 | 图形API | 说明 |
|----------|---------|------|
| T-Rex | OpenGL ES 2.0 | 经典恐龙场景测试 |
| Manhattan | OpenGL ES 3.1 | 曼哈顿城市场景 |
| Car Chase | OpenGL ES 3.1 | 汽车追逐场景 |
| Aztec Ruins | Vulkan | 阿兹特克废墟（高负载） |

### 运行基准测试
1. 在主界面点击"Start Benchmark Tests"按钮
2. 选择要运行的测试项目
3. 确保设备充电状态、关闭后台应用
4. 等待测试完成（通常需要10-30分钟）
5. 查看测试结果

### 查看GPU信息
应用启动时会自动检测并显示：
- 设备厂商和型号
- Android系统版本
- 支持的CPU架构（ABI）
- OpenGL ES版本和GPU渲染器信息

---

## 常见问题

### Q1: 安装时提示"解析包错误"
**解决方案：**
- 确认下载的APK文件完整
- 检查设备Android版本是否满足最低要求（Android 5.0+）
- 重新下载APK文件
- 尝试使用通用版（gfxbench-universal.apk）

### Q2: 安装时提示"应用未安装"
**解决方案：**
- 卸载旧版本后重新安装
- 检查设备存储空间是否充足
- 开启"允许安装未知来源应用"权限
- 尝试通过ADB安装查看详细错误信息：
  ```bash
  adb install gfxbench-universal.apk
  ```

### Q3: 应用无法启动/闪退
**解决方案：**
- 确认设备支持 OpenGL ES 2.0 或更高版本
- 检查设备架构是否匹配（32位/64位）
- 清除应用数据：设置 → 应用 → GFXBench → 清除数据
- 查看崩溃日志：
  ```bash
  adb logcat | grep -i gfxbench
  ```

### Q4: 如何确认设备是32位还是64位？
**方法1：通过ADB查询**
```bash
adb shell getprop ro.product.cpu.abilist
```
- 返回包含`arm64-v8a` → 64位设备，使用 `gfxbench-arm64-v8a.apk`
- 仅返回`armeabi-v7a` → 32位设备，使用 `gfxbench-armeabi-v7a.apk`

**方法2：直接使用通用版**
- 不了解设备架构时，直接安装 `gfxbench-universal.apk` 即可

### Q5: 测试结果保存在哪里？
测试结果保存在应用私有目录：
```
/data/data/net.kishonti.gfxbench/
```
可通过以下方式导出：
```bash
adb shell run-as net.kishonti.gfxbench ls -la /data/data/net.kishonti.gfxbench/
```

### Q6: 如何卸载应用？
```bash
# 通过ADB卸载
adb uninstall net.kishonti.gfxbench

# 或在手机设置 → 应用 → GFXBench → 卸载
```

---

## 卸载方法

### 通过ADB
```bash
adb uninstall net.kishonti.gfxbench
```

### 通过手机设置
设置 → 应用管理 → GFXBench GL → 卸载

---

## 技术规格

### APK签名信息
- 签名类型：Debug签名（测试用）
- 签名方案：V1 (JAR) + V2 + V3
- Keystore: debug.jks
- 密钥别名: debug1

### 权限说明
| 权限 | 用途 |
|------|------|
| INTERNET | 网络访问（用于结果上传/比较） |
| ACCESS_NETWORK_STATE | 检测网络状态 |
| WRITE_EXTERNAL_STORAGE | 写入外部存储（保存测试结果，Android 12及以下） |
| READ_EXTERNAL_STORAGE | 读取外部存储（读取测试数据，Android 12及以下） |

### 原生库
- `libgfxbench_stub.so` (armeabi-v7a) - ARM 32位原生支持库
- `libgfxbench_stub.so` (arm64-v8a) - ARM 64位原生支持库

---

## 技术支持

### 构建信息
- 版本号：5.1.5 (51500)
- 包名：net.kishonti.gfxbench
- 编译日期：2026-06-30
- 编译分支：android-arm-build

### 重新编译
如需重新编译APK，请执行项目根目录下的构建脚本：
```bash
cd /workspace
chmod +x build_apk.sh
./build_apk.sh
```

编译产物输出到 `/workspace/dist/` 目录。

### 日志收集
遇到问题时，请收集以下日志：
```bash
# 应用日志
adb logcat -d > gfxbench_log.txt

# 设备信息
adb shell getprop > device_info.txt
```

---

## 许可证

本项目遵循 BSD-3-Clause 许可证。详见项目 LICENSE 文件。

---

*文档生成时间：2026-06-30*
