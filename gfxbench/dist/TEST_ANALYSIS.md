# GFXBench 测试项深度分析报告

> **版本**: GFXBench 5.1.5  
> **产品ID**: gfxbench  
> **许可**: BSD-3-Clause (代码), CC BY 4.0 (资源)  
> **源码仓库**: [kukakong/gfxbench](https://github.com/kukakong/gfxbench)  
> **报告日期**: 2026-05-28

---

## 目录

1. [评分计算机制](#1-评分计算机制)
2. [各测试项详细分析](#2-各测试项详细分析)
3. [测试流程](#3-测试流程)
4. [资源需求和最低平台要求](#4-资源需求和最低平台要求)
5. [测试点与瓶颈分析总结](#5-测试点与瓶颈分析总结)

---

## 1. 评分计算机制

### 1.1 核心评分公式

GFXBench 的评分体系随版本演进不断优化，以下分别阐述各版本的核心计算逻辑。

#### GFXBench 4.0 评分公式（源码: `test_base.cpp`）

GFXBench 4.0 采用基于帧率和归一化帧数的双指标评分体系：

```
FPS (帧率) = frames / elapsed_time × 1000
```

其中：
- `frames`：测试期间渲染的总帧数
- `elapsed_time`：实际经过的时间（毫秒）
- 乘以 1000 将毫秒转换为秒

```
Normalized Score (归一化得分) = score × test_length / elapsed_time
```

其中：
- `test_length = play_time - start_animation_time`，即有效测试时长
- `play_time`：测试播放总时长
- `start_animation_time`：动画开始时间（排除初始化阶段）

**结果单位**：
- 基于帧数的测试：`"frames"`（帧数）
- 基于帧率的测试：`"fps"`（帧/秒）

#### GFXBench 5.0 评分公式（源码: `test_base_gfx.cpp`）

GFXBench 5.0 在 4.0 基础上扩展了结果指标集：

```
FPS = frames / elapsed_time × 1000.0
Normalized Score = frames × test_length / elapsed_time
```

其中 `test_length = play_time - start_animation_time`，含义与 4.0 版本一致。

**5.0 版本扩展的结果指标**：

| 指标 | 说明 | 单位 |
|------|------|------|
| score | 归一化帧数得分 | Frames |
| fps | 平均帧率 | fps |
| frame_count | 总帧数 | 帧 |
| load_time | 加载时间 | ms |
| elapsed_time | 实际耗时 | ms |

#### RenderTest 评分公式（源码: `rendertest.cpp`）

RenderTest 采用略有不同的计算方式：

```
score = duration / dt × frames
fps = score / duration
measured_time = duration × 1000
elapsed_time = dt × 1000
```

其中：
- `duration`：设定测试时长
- `dt`：实际经过时间
- `frames`：渲染帧数

### 1.2 测试模式

GFXBench 提供三种核心测试模式，每种模式针对不同的评测维度：

#### 离屏模式（Offscreen）

- **渲染目标**：FBO（Frame Buffer Object），固定分辨率（通常为 1920×1080）
- **核心特点**：消除 VSync（垂直同步）和显示器分辨率的干扰
- **设计目的**：实现跨设备公平对比，排除屏幕分辨率差异对结果的影响
- **变体标识**：测试名后缀 `_off`（如 `gl_trex_off`）
- **特殊变体**：`_4k_off` 表示 4K 分辨率离屏渲染（如 `gl_5_high_4k_off`）
- **WQHD 变体**：`_wqhd_off` 表示 2560×1440 分辨率离屏渲染

#### 在屏模式（Onscreen）

- **渲染目标**：屏幕默认帧缓冲
- **核心特点**：受 VSync 和显示器原生分辨率影响
- **设计目的**：反映设备实际游戏体验
- **变体标识**：无后缀（如 `gl_trex`）
- **限制**：帧率上限受显示器刷新率约束（通常 60Hz/120Hz）

#### 电池测试模式（Battery）

- **渲染目标**：与在屏模式相同
- **核心特点**：长时间运行，测量帧数和电池续航
- **设计目的**：评估 GPU 功耗效率
- **结果指标**：
  - `_performance`：帧数（Frame），反映性能表现
  - `_lifetime`：续航时间（min），反映功耗效率
- **特殊要求**：需要 `battery` 和 `runalone` 条件（必须独立运行，避免其他测试干扰电量测量）

### 1.3 结果指标详解

| 指标 | 英文名 | 说明 | 典型单位 |
|------|--------|------|----------|
| 归一化得分 | Score (Normalized) | 按有效测试时长归一化的帧数得分，消除加载时间影响 | Frames |
| 平均帧率 | FPS | 测试期间的平均每秒渲染帧数 | fps |
| 总帧数 | Frame Count | 测试期间累计渲染的帧总数 | 帧 |
| 加载时间 | Load Time | 资源加载和初始化耗时 | ms |
| 实际耗时 | Elapsed Time | 从测试开始到结束的实际经过时间 | ms |
| 设定测试时长 | Measured Time | 预设的测试运行时长 | ms |
| 纹理填充率 | Fill Rate | 每秒填充的纹理像素数 | MTexel/s |
| 图像质量 | Quality Match | 渲染精度与参考图像的 PSNR 对比 | mB PSNR |

### 1.4 测试分组体系

根据 `testlist_corporate.json` 配置，GFXBench 将测试分为以下组别：

| 组名 | 英文 | run_order | 说明 |
|------|------|-----------|------|
| 高级场景测试 | group_high_level | 1 | 综合场景渲染性能测试 |
| 底层微测试 | group_low_level | 0 | 针对特定 GPU 子系统的微基准测试 |
| 专项测试 | group_special | 2 | 图像质量验证等特殊测试 |
| 电池测试 | group_battery | 3 | 功耗效率测试 |
| 固定帧率测试 | group_fixed | 1 | 固定时间步长模式测试 |

---

## 2. 各测试项详细分析

### 2.1 gl_alu / gl_alu2（ALU 算术逻辑单元测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `alu_test` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+（gl_alu）；OpenGL ES 3.0+ / GL 3.0+（gl_alu2） |
| 测试时长 | 30000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 50 MB |
| 结果单位 | Frames |
| 测试分组 | group_low_level |

**渲染方式**：
- 单个全屏 Billboard（2 个三角形，1 次 Draw Call）
- 几何体极其简单，几乎不产生顶点处理负担

**着色器特征**：
- 片段着色器包含复杂的动态光照计算
- 使用 ray-marching 风格的数学运算
- 包含大量 `sin`、`cos`、`pow` 等超越函数
- 时间参数驱动的动态光照变化

**压力点**：
- GPU ALU（算术逻辑单元）运算吞吐量
- 片段着色器计算密集度

**瓶颈分析**：
- **主要瓶颈**：Shader ALU 吞吐量——片段着色器中的大量数学运算
- **非瓶颈**：内存带宽（几何体和纹理访问极少）
- **诊断意义**：该测试几乎纯粹衡量 GPU 的着色器计算能力，排除了带宽和填充率的干扰。如果此测试得分低而填充率测试得分正常，说明 GPU 的 ALU 性能是短板。

**gl_alu 与 gl_alu2 的区别**：
- `gl_alu`：基于 OpenGL ES 2.0，使用较简单的着色器
- `gl_alu2`：基于 OpenGL ES 3.0，使用更复杂的着色器，可能包含多个渲染目标或计算着色器

---

### 2.2 gl_blending（混合测试 / UI 渲染测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `ui_test` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+ |
| 测试时长 | 30000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 100 MB |
| 结果单位 | Frames |
| 测试分组 | group_low_level |

**渲染方式**：
- 多个带纹理的 UI 元素，每个元素使用 Alpha 混合
- 每帧执行 `m_displayedElementCount` 次 Draw Call
- 每次 Draw Call 渲染 2 个三角形（一个四边形）

**混合模式**：
- 使用 `SRC_ALPHA / ONE_MINUS_SRC_ALPHA` 标准透明混合模式
- 大量重叠的半透明元素产生深度混合压力

**压力点**：
- Alpha 混合操作
- 纹理采样带宽
- 渲染状态切换

**瓶颈分析**：
- **主要瓶颈**：ROP（Render Output Unit）混合吞吐量——大量重叠半透明元素需要逐像素混合
- **次要瓶颈**：纹理带宽——频繁的纹理采样操作
- **诊断意义**：模拟典型 UI 渲染场景（如浏览器、应用界面），衡量 GPU 处理大量半透明图层叠加的能力。现代移动设备 UI 渲染通常涉及多层合成，此测试直接反映 GPU 的 UI 渲染性能。

---

### 2.3 gl_driver / gl_driver2（驱动开销测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `cpu_overhead_test` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+（gl_driver）；OpenGL ES 3.0+ / GL 3.0+（gl_driver2） |
| 测试时长 | 30000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 50 MB |
| 结果单位 | Frames |
| 测试分组 | group_low_level |

**渲染方式**：
- 每帧执行 50×50 = **2500 次 Draw Call**
- 每次 Draw Call 伴随大量状态变更：
  - Uniform 变量更新
  - 混合模式切换
  - 深度测试状态切换
  - VBO（Vertex Buffer Object）绑定切换

**压力点**：
- CPU 端驱动开销
- 驱动状态验证和编译
- Draw Call 提交开销

**瓶颈分析**：
- **主要瓶颈**：CPU 端驱动开销——每次状态变更都需要驱动验证和内部状态更新
- **非瓶颈**：GPU 计算性能（每次 Draw Call 的实际渲染量极小）
- **诊断意义**：此测试衡量的是 CPU-GPU 驱动层的效率，而非 GPU 本身的渲染能力。得分低意味着驱动在处理频繁状态切换时效率低下，这在实际游戏中表现为 CPU 瓶颈导致的帧率下降。Vulkan 和 DirectX 12 等现代 API 通过减少驱动验证开销来改善此问题。

**gl_driver 与 gl_driver2 的区别**：
- `gl_driver`：基于 OpenGL ES 2.0
- `gl_driver2`：基于 OpenGL ES 3.0，可能使用更现代的状态切换模式

---

### 2.4 gl_fill / gl_fill2（填充率测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `compressed_fill_test` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+（gl_fill）；OpenGL ES 3.0+ / GL 3.0+（gl_fill2） |
| 测试时长 | 30000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 50 MB |
| 深度缓冲 | 无（depth_bpp = -1） |
| 结果单位 | MTexel/s（百万纹理像素/秒） |
| 测试分组 | group_low_level |

**渲染方式**：
- 多个重叠的全屏四边形
- 使用压缩纹理（ETC/EAC 格式）
- 每帧执行 `m_displayedElementCount` 次 Draw Call，每次 2 个三角形

**混合模式**：
- 使用 `CONSTANT_ALPHA` 混合模式

**压力点**：
- 填充率（Fill Rate）
- 纹理带宽
- 混合吞吐量

**瓶颈分析**：
- **主要瓶颈**：内存带宽——大量全屏纹理采样和混合操作
- **次要瓶颈**：ROP 填充率——每帧多次覆盖整个屏幕
- **诊断意义**：此测试衡量 GPU 的最大像素填充能力和内存带宽。结果以 MTexel/s（百万纹理像素/秒）为单位，直接反映 GPU 每秒能处理多少纹理像素。对于高分辨率游戏，填充率是关键性能指标。

**gl_fill 与 gl_fill2 的区别**：
- `gl_fill`：基于 OpenGL ES 2.0
- `gl_fill2`：基于 OpenGL ES 3.0，使用更现代的纹理格式和采样方式

---

### 2.5 gl_egypt（埃及场景）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `Engine2` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+ |
| 测试时长 | 113000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 160 MB |
| 结果单位 | Frames |
| 测试分组 | group_high_level |

**场景描述**：
- 古埃及神庙场景，包含火炬、雾效和阴影
- 中等复杂度的游戏级场景

**渲染技术**：

| 技术特性 | 详情 |
|----------|------|
| 渲染路径 | 前向渲染（Forward Rendering） |
| 光照模型 | 逐像素光照（Per-pixel Lighting） |
| 阴影 | 简单投射阴影，512×512 阴影贴图 |
| 雾效 | 距离雾 |
| 火炬光源 | 多个动态点光源 |
| 软阴影 | 基于阴影贴图的软阴影 |
| Z-Prepass | 深度预通道优化 |

**压力点**：
- 通用 GPU 渲染性能
- 中等复杂度场景的整体渲染管线

**瓶颈分析**：
- **主要瓶颈**：整体渲染管线（顶点 + 片段 + 纹理）
- **次要瓶颈**：阴影贴图渲染（512×512 分辨率相对较小，开销有限）
- **诊断意义**：作为 OpenGL ES 2.0 时代的代表性游戏场景，衡量 GPU 处理中等复杂度前向渲染的能力。113 秒的较长测试时长确保了结果的稳定性。

---

### 2.6 gl_trex（霸王龙场景）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `Engine2` |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+ |
| 测试时长 | 56000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 160 MB |
| 结果单位 | Frames |
| 测试分组 | group_high_level |
| 变体 | gl_trex_wqhd（WQHD 离屏） |

**场景描述**：
- 丛林环境中的霸王龙场景
- 比 Egypt 场景更复杂的阴影系统

**渲染技术**：

| 技术特性 | 详情 |
|----------|------|
| 渲染路径 | 前向渲染（Forward Rendering） |
| 光照模型 | 逐像素光照（Per-pixel Lighting） |
| 阴影贴图 | 深度图（Color 格式），1024×1024 |
| 阴影投射器 | 2 个 |
| 雾效 | 距离雾 |
| 软阴影 | 基于深度图的软阴影 |
| Z-Prepass | 深度预通道优化 |
| 动画倍率 | 1.25×（加速动画播放） |

**压力点**：
- 通用 GPU 渲染性能
- 比 Egypt 更复杂的阴影系统

**瓶颈分析**：
- **主要瓶颈**：整体渲染管线
- **次要瓶颈**：阴影贴图渲染（1024×1024 分辨率，2 个投射器）
- **诊断意义**：GFXBench 最经典的测试场景之一，广泛用于移动 GPU 性能对比。与 Egypt 相比，T-Rex 的阴影系统更复杂（更高分辨率阴影贴图 + 多投射器），对 GPU 的阴影渲染能力提出更高要求。

---

### 2.7 gl_manhattan（曼哈顿场景）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `Engine3` |
| 最低 API | OpenGL ES 3.0+ / GL 4.1+ |
| 测试时长 | 62000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 315 MB |
| 深度缓冲 | 24 位 |
| 结果单位 | Frames |
| 测试分组 | group_high_level |
| 变体 | gl_manhattan_wqhd（WQHD 离屏） |

**场景描述**：
- 夜间曼哈顿城市景观
- 首次引入延迟渲染管线

**渲染技术**：

| 技术特性 | 详情 |
|----------|------|
| 渲染路径 | **延迟渲染（Deferred Rendering）** |
| G-Buffer | 多渲染目标（MRT） |
| 阴影贴图 | 深度图（Depth 格式），1024×1024 |
| 光照类型 | 多种光源（方向光、点光源、聚光灯） |
| SSAO | 屏幕空间环境光遮蔽 |
| Bloom | 泛光效果 |
| 运动模糊 | 基于速度缓冲的运动模糊 |
| 实例化 | 几何体实例化渲染 |

**压力点**：
- 高级渲染技术
- 高场景复杂度

**瓶颈分析**：
- **主要瓶颈**：G-Buffer 带宽——延迟渲染需要多次读写多个渲染目标
- **次要瓶颈**：光照 Pass 带宽——多光源的逐像素光照计算
- **第三瓶颈**：内存带宽——大量中间缓冲区的读写
- **诊断意义**：从 OpenGL ES 3.0 开始，GPU 需要支持多渲染目标（MRT）才能运行此测试。延迟渲染是现代游戏引擎的主流选择，此测试直接衡量 GPU 处理复杂延迟渲染管线的能力。315 MB 的最低内存要求反映了 G-Buffer 和中间缓冲区的大量内存需求。

---

### 2.8 gl_manhattan31（曼哈顿 3.1 场景）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `Engine31` |
| 最低 API | OpenGL ES 3.1+ / GL 4.3+ |
| 测试时长 | 62000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 315 MB |
| 深度缓冲 | 24 位 |
| 结果单位 | Frames |
| 测试分组 | group_high_level |
| 变体 | gl_manhattan311_wqhd（WQHD 离屏） |

**场景描述**：
- 增强版曼哈顿场景，引入更多高级渲染效果
- 首次使用计算着色器

**渲染技术**：

| 技术特性 | 详情 |
|----------|------|
| 渲染路径 | 延迟渲染 + 计算着色器 |
| 计算着色器 | 用于高级后处理效果 |
| SSAO | 增强版屏幕空间环境光遮蔽 |
| Bloom | 增强版泛光 |
| HDR | 高动态范围渲染 |
| 运动模糊 | 增强版运动模糊 |

**压力点**：
- 计算着色器性能
- 高级渲染管线

**瓶颈分析**：
- **主要瓶颈**：计算着色器吞吐量——后处理效果大量使用 Compute Shader
- **次要瓶颈**：G-Buffer 带宽
- **第三瓶颈**：内存带宽
- **诊断意义**：OpenGL ES 3.1 引入了计算着色器支持，此测试是首个大量使用 Compute Shader 的 GFXBench 测试。计算着色器的性能对于现代游戏引擎的后处理管线至关重要。与 Manhattan 相比，3.1 版本在后处理阶段使用计算着色器替代了传统的片段着色器实现，通常能获得更好的性能。

---

### 2.9 gl_tess（曲面细分测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | `tess_test` |
| 最低 API | OpenGL ES 3.1+ / GL 4.0+（需要曲面细分着色器支持） |
| 测试时长 | 30000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 160 MB |
| 结果单位 | Frames |
| 测试分组 | group_low_level |
| 额外要求 | AEP（Android Extension Pack） |

**渲染方式**：
- Bezier 面片曲面细分，每个面片 16 个控制点
- 视口细分策略：
  - 4×4 视口用于近距离网格（高细分级别）
  - 全视口用于前景对象
- 两种着色器变体：带/不带几何着色器

**着色器阶段**：

| 阶段 | 说明 |
|------|------|
| 顶点着色器 | 处理控制点变换 |
| 曲面细分控制着色器（TCS） | 设置细分级别 |
| 曲面细分评估着色器（TES） | 计算 Bezier 插值 |
| 几何着色器（可选） | 进一步处理细分后的图元 |
| 片段着色器 | 最终着色 |

**压力点**：
- 曲面细分着色器性能
- 几何着色器吞吐量

**瓶颈分析**：
- **主要瓶颈**：曲面细分单元（TE）——高细分级别产生大量图元
- **次要瓶颈**：几何着色器单元——可选的几何着色器增加图元处理负担
- **诊断意义**：曲面细分是 OpenGL 4.0 / ES 3.1+AEP 引入的重要特性，允许在 GPU 端动态生成几何体。此测试衡量 GPU 曲面细分管线的效率，对于使用 LOD（Level of Detail）和动态地形细分的游戏具有重要意义。

---

### 2.10 gl_5_high / gl_5_normal（GFXBench 5.0 高质量/普通质量）

| 属性 | gl_5_high | gl_5_normal |
|------|-----------|-------------|
| 测试引擎 | Engine4 | Engine4 |
| 最低 API | OpenGL ES 3.1+ / GL 4.3+ | OpenGL ES 3.1+ / GL 4.3+ |
| 测试时长 | 64300 ms | 64300 ms |
| 离屏分辨率 | 1920×1080 | 1920×1080 |
| 最低内存 | 160 MB | 160 MB |
| 结果单位 | Frames | Frames |
| 测试分组 | group_high_level | group_high_level |
| 额外要求 | float_extension | float_extension |
| 变体 | `_4k_off`、`_off` | `_off` |

**场景描述**：
- 复杂室内场景，包含 PBR 材质和多个房间
- 代表现代游戏引擎的完整渲染管线

**渲染管线**：

```
┌─────────────┐    ┌─────────────┐    ┌──────────────┐    ┌──────────────┐
│  G-Buffer   │───▶│  Deferred   │───▶│   SSAO +     │───▶│  HDR +       │
│  Pass       │    │  Lighting   │    │   Blur       │    │  Exposure    │
└─────────────┘    └─────────────┘    └──────────────┘    └──────────────┘
                                                                │
┌─────────────┐    ┌─────────────┐    ┌──────────────┐         ▼
│  Final      │◀───│  DOF +      │◀───│  Bloom +     │◀───  ┌──────────────┐
│  Composite  │    │  Sharpen    │    │  Lightshafts │      │  Motion Blur │
└─────────────┘    └─────────────┘    └──────────────┘      │  (Compute)   │
      │                                                        └──────────────┘
      ▼
┌─────────────┐
│  Gamma      │
│  Correction │
└─────────────┘
```

**G-Buffer 结构**：

| 通道 | 内容 | 格式 |
|------|------|------|
| Color | 基础色（Albedo） | RGBA8 |
| Normal | 世界空间法线 | RGBA16F |
| Specular | 高光参数（粗糙度、金属度） | RGBA8 |
| Emissive | 自发光颜色 | RGBA16F |
| Velocity | 运动向量 | RG16F |
| Depth | 深度值 | Depth24 |

**完整渲染特性列表**：

| 特性 | 说明 |
|------|------|
| PBR 材质 | 基于物理的渲染材质系统 |
| 延迟光照 | 方向光、点光源、聚光灯、自发光 |
| 级联阴影贴图 | 多级联阴影贴图（Cascaded Shadow Maps） |
| SSAO | 屏幕空间环境光遮蔽 + 模糊 |
| IBL | 基于图像的光照，预过滤立方体贴图 |
| GI 探针 | 全局光照探针 |
| HDR | 高动态范围渲染，自动/手动曝光 |
| Bloom | 泛光效果 |
| 运动模糊 | 基于计算着色器的运动模糊 |
| 景深（DOF） | 模拟相机景深效果 |
| 光束（Lightshafts） | 体积光效果 |
| 粒子系统 | GPU 驱动的粒子效果 |
| 半分辨率透明 | 透明物体在半分辨率下渲染后合成 |
| 锐化滤镜 | 最终图像锐化 |
| 伽马校正 | 线性空间到 sRGB 转换 |

**High 与 Normal 质量差异**：

| 参数 | High | Normal |
|------|------|--------|
| SSAO 模糊次数 | 18 | 9 |
| 环境探针数量 | 64 | 32 |
| 景深强度 | 更强 | 较弱 |
| 其他效果 | 更多/更高质量 | 精简 |

**压力点**：
- 完整的现代游戏级渲染管线
- 大量后处理效果

**瓶颈分析**：
- **主要瓶颈**：G-Buffer 带宽——6 个渲染目标的读写
- **次要瓶颈**：光照 Pass——多光源延迟光照计算
- **第三瓶颈**：内存带宽——大量中间缓冲区
- **第四瓶颈**：计算着色器——运动模糊等后处理
- **诊断意义**：GFXBench 5.0 是目前最接近现代 3A 游戏渲染管线的基准测试。它涵盖了从 PBR 材质到 HDR 后处理的完整渲染流程，综合衡量 GPU 的整体渲染能力。High 和 Normal 两个质量级别允许在不同性能档位的设备上获得有意义的结果。

---

### 2.11 vulkan_5_high / vulkan_5_normal（Vulkan 5.0 高质量/普通质量）

| 属性 | 值 |
|------|-----|
| 测试引擎 | Engine4（Vulkan 后端） |
| 最低 API | Vulkan 1.0+ |
| 测试时长 | 64300 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 160 MB |
| 结果单位 | Frames |
| 测试分组 | group_high_level |
| 变体 | `_4k_off`、`_off`（high）；`_off`（normal） |

**与 OpenGL ES 版本的关系**：
- 场景内容和渲染管线与 `gl_5_high`/`gl_5_normal` 完全相同
- 唯一区别在于使用 Vulkan API 替代 OpenGL ES

**Vulkan 特有优化**：
- 显式多线程命令缓冲区提交
- 减少驱动验证开销（与 gl_driver 测试形成对比）
- 更高效的内存管理
- Render Pass 显式定义

**压力点与瓶颈**：
- 与 OpenGL ES 版本相同的渲染瓶颈
- 额外衡量 Vulkan 驱动层的效率

**诊断意义**：
- 通过与 `gl_5_high`/`gl_5_normal` 的对比，可以评估 Vulkan 相对 OpenGL ES 的性能优势
- Vulkan 的低开销特性在 CPU 受限场景下优势更明显
- 在 GPU 受限场景下，两种 API 的性能差异通常较小

---

### 2.12 gl_4（GFXBench 4.0 综合测试）

| 属性 | 值 |
|------|-----|
| 测试引擎 | Engine31（增强版） |
| 最低 API | OpenGL ES 3.1+ / GL 4.3+ |
| 测试时长 | 62000 ms |
| 离屏分辨率 | 1920×1080 |
| 最低内存 | 315 MB |
| 结果单位 | Frames |
| 测试分组 | group_high_level |
| 额外要求 | AEP（Android Extension Pack） |

**说明**：
- `gl_4` 是 GFXBench 4.0 时代的综合场景测试
- 基于 Engine31（与 Manhattan 3.1 相同的引擎）
- 使用计算着色器和延迟渲染
- 需要 AEP 支持，要求高于 Manhattan 3.1

---

### 2.13 电池测试项

#### gl_manhattan31_battery

| 属性 | 值 |
|------|-----|
| 基础测试 | gl_manhattan31 |
| 最低 API | OpenGL ES 3.1+ / GL 4.3+ |
| 结果指标 | `_performance`（Frame）、`_lifetime`（min） |
| 特殊要求 | battery、runalone |

#### gl_trex_battery

| 属性 | 值 |
|------|-----|
| 基础测试 | gl_trex |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+ |
| 结果指标 | `_performance`（Frame）、`_lifetime`（min） |
| 特殊要求 | battery、runalone |

**电池测试设计**：
- 持续运行场景直到电池耗尽或达到预设时间
- 同时记录性能（帧数）和续航（分钟）
- 必须独立运行（`runalone`），避免其他测试干扰电量测量
- 结果反映 GPU 在持续负载下的功耗效率

---

### 2.14 图像质量测试（Quality Match）

#### gl_trex_qmatch / gl_trex_qmatch_highp

| 属性 | 值 |
|------|-----|
| 基础测试 | gl_trex |
| 最低 API | OpenGL ES 2.0+ / GL 3.0+ |
| 结果单位 | mB PSNR |
| 测试分组 | group_special |

**说明**：
- 不测量性能，而是测量渲染精度
- 将设备渲染结果与参考图像进行 PSNR（峰值信噪比）对比
- `qmatch`：标准精度
- `qmatch_highp`：高精度（highp 限定符）
- 用于验证 GPU 着色器计算精度是否符合规范

---

### 2.15 固定帧率测试（Fixed FPS Tests）

| 测试名 | 基础测试 | 结果指标 |
|--------|----------|----------|
| gl_4_fixed | gl_4 | `_fps`（Fps）、`_time`（msec） |
| gl_manhattan31_fixed | gl_manhattan31 | `_fps`（Fps）、`_time`（msec） |
| gl_manhattan311_fixed | gl_manhattan311 | `_fps`（Fps）、`_time`（msec） |
| gl_manhattan_fixed | gl_manhattan | `_fps`（Fps）、`_time`（msec） |
| gl_trex_fixed | gl_trex | `_fps`（Fps）、`_time`（msec） |

**说明**：
- 使用固定时间步长（Fixed Timestep）模式运行
- 结果包含 FPS 和每帧时间（msec）
- 用于评估在固定帧率目标下的帧时间稳定性
- 仅在离屏模式下运行（`_off` / `_wqhd_off`）

---

## 3. 测试流程

GFXBench 的每个测试都遵循严格的五阶段执行流程，确保结果的可重复性和公平性：

### 3.1 阶段一：初始化（Init Phase）

```
┌─────────────────────────────────────────────────────────────┐
│  加载着色器  →  加载纹理  →  加载网格  →  创建渲染目标     │
└─────────────────────────────────────────────────────────────┘
```

- 编译和链接所有着色器程序
- 加载纹理资源并上传至 GPU
- 加载网格数据并创建 VBO/IBO
- 创建 FBO（离屏模式）或使用默认帧缓冲（在屏模式）
- 初始化渲染状态和 Uniform 变量
- **此阶段耗时计入 `load_time` 指标**

### 3.2 阶段二：预热（Warmup Phase）

```
┌─────────────────────────────────────────────────────────────┐
│  运行若干帧  →  预热 GPU 缓存  →  稳定驱动状态            │
└─────────────────────────────────────────────────────────────┘
```

- 运行少量帧以预热 GPU 缓存和着色器缓存
- 让 GPU 驱动完成运行时优化（如着色器编译、状态缓存）
- 确保测量阶段开始时 GPU 已处于稳定工作状态
- **此阶段不计入最终评分**

### 3.3 阶段三：测量（Measurement Phase）

```
┌─────────────────────────────────────────────────────────────┐
│  运行 play_time 时长  →  逐帧计数  →  记录时间戳          │
└─────────────────────────────────────────────────────────────┘
```

- 在 `play_time` 指定的时长内持续渲染
- 逐帧累计渲染帧数
- 记录 `start_animation_time` 和结束时间
- 有效测试时长 `test_length = play_time - start_animation_time`
- **此阶段是评分的核心数据来源**

### 3.4 阶段四：完成（Finish Phase）

```
┌─────────────────────────────────────────────────────────────┐
│  glFinish() / 读取像素  →  确保 GPU 管线完全刷新          │
└─────────────────────────────────────────────────────────────┘
```

- 调用 `glFinish()` 或执行像素回读操作
- 确保 GPU 渲染管线中的所有工作完全完成
- 防止异步渲染导致的时间测量偏差
- **此步骤确保测量的 `elapsed_time` 准确反映实际渲染时间**

### 3.5 阶段五：结果计算（Result Phase）

```
┌─────────────────────────────────────────────────────────────┐
│  计算 FPS  →  计算归一化得分  →  生成结果报告             │
└─────────────────────────────────────────────────────────────┘
```

- 根据核心评分公式计算 FPS 和归一化得分
- 生成包含所有指标的结果报告
- 结果上传至 GFXBench 服务器进行对比（如启用）

### 3.6 测试流程时序图

```
时间 ──────────────────────────────────────────────────────────▶

│◄── Init ──►│◄── Warmup ──►│◄──── Measurement ────►│Finish│Result│
│             │              │                        │      │      │
│  加载资源    │  预热帧      │  play_time 时长渲染    │glFin │计算  │
│  编译着色器  │  稳定状态    │  逐帧计数             │ish() │评分  │
│             │              │                        │      │      │
│  load_time  │   不计入     │  test_length           │      │      │
│             │   评分       │  (有效测试时长)         │      │      │
```

---

## 4. 资源需求和最低平台要求

### 4.1 OpenGL ES 测试项资源需求汇总

| 测试 ID | 最低 GL/GLES 版本 | 最低内存 (MB) | 深度缓冲 | 离屏分辨率 | 时长 (ms) | 额外要求 |
|---------|-------------------|---------------|----------|------------|-----------|----------|
| gl_alu | GLES 2.0 / GL 3.0 | 50 | 默认 | 1920×1080 | 30000 | — |
| gl_alu2 | GLES 3.0 / GL 3.0 | 50 | 默认 | 1920×1080 | 30000 | — |
| gl_blending | GLES 2.0 / GL 3.0 | 100 | 默认 | 1920×1080 | 30000 | — |
| gl_driver | GLES 2.0 / GL 3.0 | 50 | 默认 | 1920×1080 | 30000 | — |
| gl_driver2 | GLES 3.0 / GL 3.0 | 50 | 默认 | 1920×1080 | 30000 | — |
| gl_fill | GLES 2.0 / GL 3.0 | 50 | 无 | 1920×1080 | 30000 | — |
| gl_fill2 | GLES 3.0 / GL 3.0 | 50 | 无 | 1920×1080 | 30000 | — |
| gl_egypt | GLES 2.0 / GL 3.0 | 160 | 默认 | 1920×1080 | 113000 | — |
| gl_trex | GLES 2.0 / GL 3.0 | 160 | 默认 | 1920×1080 | 56000 | — |
| gl_manhattan | GLES 3.0 / GL 4.1 | 315 | 24-bit | 1920×1080 | 62000 | — |
| gl_manhattan31 | GLES 3.1 / GL 4.3 | 315 | 24-bit | 1920×1080 | 62000 | — |
| gl_tess | GLES 3.1 / GL 4.0 | 160 | 默认 | 1920×1080 | 30000 | AEP |
| gl_4 | GLES 3.1 / GL 4.3 | 315 | 24-bit | 1920×1080 | 62000 | AEP |
| gl_5_high | GLES 3.1 / GL 4.3 | 160 | 默认 | 1920×1080 | 64300 | float_extension |
| gl_5_normal | GLES 3.1 / GL 4.3 | 160 | 默认 | 1920×1080 | 64300 | float_extension |

### 4.2 Vulkan 测试项资源需求汇总

| 测试 ID | 最低 Vulkan 版本 | 最低内存 (MB) | 离屏分辨率 | 时长 (ms) | 额外要求 |
|---------|------------------|---------------|------------|-----------|----------|
| vulkan_5_high | Vulkan 1.0 | 160 | 1920×1080 | 64300 | — |
| vulkan_5_normal | Vulkan 1.0 | 160 | 1920×1080 | 64300 | — |

### 4.3 电池测试项资源需求汇总

| 测试 ID | 最低 API | 结果指标 | 额外要求 |
|---------|----------|----------|----------|
| gl_manhattan31_battery | GLES 3.1 / GL 4.3 | Frame + min | battery, runalone |
| gl_trex_battery | GLES 2.0 / GL 3.0 | Frame + min | battery, runalone |

### 4.4 API 版本演进与测试对应关系

```
OpenGL ES 2.0 ──── gl_alu, gl_blending, gl_driver, gl_fill, gl_egypt, gl_trex
     │
     ▼
OpenGL ES 3.0 ──── gl_alu2, gl_driver2, gl_fill2, gl_manhattan
     │               (新增: MRT, 实例化, 更多样本格式)
     ▼
OpenGL ES 3.1 ──── gl_manhattan31, gl_tess, gl_4, gl_5_high, gl_5_normal
     │               (新增: 计算着色器, AEP)
     ▼
Vulkan 1.0   ──── vulkan_5_high, vulkan_5_normal
                     (显式 API, 低开销)
```

### 4.5 内存需求分析

| 内存级别 | 测试项 | 原因 |
|----------|--------|------|
| 50 MB | gl_alu, gl_alu2, gl_driver, gl_driver2, gl_fill, gl_fill2 | 简单几何体，少量纹理 |
| 100 MB | gl_blending | 多个 UI 纹理资源 |
| 160 MB | gl_egypt, gl_trex, gl_tess, gl_5_high, gl_5_normal | 场景资源 + 阴影贴图 + G-Buffer |
| 315 MB | gl_manhattan, gl_manhattan31, gl_4 | 延迟渲染 G-Buffer + 多个中间缓冲区 |

---

## 5. 测试点与瓶颈分析总结

### 5.1 瓶颈分类总表

| 测试 ID | 测试类型 | 主要瓶颈 | 次要瓶颈 | 非瓶颈项 | 诊断重点 |
|---------|----------|----------|----------|----------|----------|
| gl_alu / gl_alu2 | 微测试 | **ALU 吞吐量** | — | 内存带宽、填充率 | GPU 着色器计算能力 |
| gl_blending | 微测试 | **ROP 混合吞吐量** | 纹理带宽 | ALU、顶点处理 | 半透明图层合成能力 |
| gl_driver / gl_driver2 | 微测试 | **CPU 驱动开销** | — | GPU 性能 | 驱动层效率 |
| gl_fill / gl_fill2 | 微测试 | **内存带宽** | ROP 填充率 | ALU、顶点处理 | 像素填充能力 |
| gl_egypt | 场景测试 | **整体渲染管线** | 阴影贴图 | — | 中等复杂度前向渲染 |
| gl_trex | 场景测试 | **整体渲染管线** | 阴影贴图渲染 | — | 中高复杂度前向渲染 |
| gl_manhattan | 场景测试 | **G-Buffer 带宽** | 光照 Pass 带宽 | — | 延迟渲染管线效率 |
| gl_manhattan31 | 场景测试 | **计算着色器吞吐量** | G-Buffer 带宽 | — | Compute Shader + 延迟渲染 |
| gl_tess | 微测试 | **曲面细分单元** | 几何着色器 | 片段处理 | 曲面细分管线效率 |
| gl_5_high / gl_5_normal | 场景测试 | **G-Buffer 带宽** | 光照 Pass | 计算着色器 | 现代游戏完整渲染管线 |
| vulkan_5_high / vulkan_5_normal | 场景测试 | **G-Buffer 带宽** | 光照 Pass | 驱动开销 | Vulkan vs GL ES 效率对比 |

### 5.2 GPU 子系统与测试项映射

| GPU 子系统 | 对应测试项 | 说明 |
|------------|------------|------|
| ALU（算术逻辑单元） | gl_alu, gl_alu2 | 纯着色器计算能力 |
| ROP（渲染输出单元） | gl_blending | 混合操作吞吐量 |
| 内存带宽 | gl_fill, gl_fill2 | 纹理采样和像素填充 |
| CPU 驱动层 | gl_driver, gl_driver2 | Draw Call 和状态切换效率 |
| 曲面细分单元 | gl_tess | TE/TCS/TES 着色器效率 |
| 整体管线（前向渲染） | gl_egypt, gl_trex | 传统游戏渲染性能 |
| 整体管线（延迟渲染） | gl_manhattan, gl_manhattan31 | 现代游戏渲染性能 |
| 计算着色器 | gl_manhattan31, gl_5_high/normal | GPU 通用计算能力 |
| 完整现代管线 | gl_5_high/normal, vulkan_5_high/normal | 综合 GPU 性能评估 |

### 5.3 性能诊断决策树

```
GFXBench 性能诊断
│
├── gl_driver 得分低？
│   └── CPU 驱动瓶颈 → 考虑使用 Vulkan/DX12 减少驱动开销
│
├── gl_alu 得分低？
│   └── GPU ALU 瓶颈 → 着色器计算能力不足
│
├── gl_fill 得分低？
│   └── 内存带宽瓶颈 → 填充率不足，高分辨率下更明显
│
├── gl_blending 得分低？
│   └── ROP 混合瓶颈 → 半透明渲染能力不足
│
├── gl_trex 得分低但 gl_alu 正常？
│   └── 综合管线瓶颈 → 可能是顶点处理或纹理带宽问题
│
├── gl_manhattan 得分低但 gl_trex 正常？
│   └── 延迟渲染瓶颈 → G-Buffer 带宽或 MRT 写入效率问题
│
├── gl_manhattan31 得分低但 gl_manhattan 正常？
│   └── 计算着色器瓶颈 → Compute Shader 吞吐量不足
│
├── gl_5_high 得分低但 gl_5_normal 正常？
│   └── 高质量效果瓶颈 → SSAO/DOF/IBL 等高级效果开销大
│
└── vulkan_5 得分明显高于 gl_5？
    └── OpenGL ES 驱动开销大 → Vulkan 低开销优势明显
```

### 5.4 测试结果解读指南

#### 如何判断 GPU 类型

| gl_alu | gl_fill | gl_blending | 典型 GPU 类型 |
|--------|---------|-------------|---------------|
| 高 | 高 | 高 | 高端 GPU（如 Adreno 7xx, Apple A16+） |
| 高 | 中 | 中 | ALU 偏重型 GPU |
| 中 | 高 | 高 | 带宽偏重型 GPU |
| 低 | 低 | 低 | 入门级 GPU |
| 高 | 低 | 低 | ALU 强但带宽受限（常见于低端 GPU） |

#### 如何评估 API 效率

| gl_driver | vulkan_5 vs gl_5 | 诊断结论 |
|-----------|-------------------|----------|
| 低 | Vulkan 显著优于 GL ES | OpenGL ES 驱动开销大，建议使用 Vulkan |
| 高 | Vulkan 略优于 GL ES | 驱动效率良好，Vulkan 优势有限 |
| 低 | 两者相近 | GPU 端受限，非驱动瓶颈 |

#### 如何评估功耗效率

| battery_performance | battery_lifetime | 诊断结论 |
|---------------------|------------------|----------|
| 高 | 高 | 高性能低功耗，优秀 |
| 高 | 低 | 高性能高功耗，性能优先 |
| 低 | 高 | 低性能低功耗，能效优先 |
| 低 | 低 | 低性能高功耗，需优化 |

---

## 附录 A：测试变体说明

| 后缀 | 含义 | 说明 |
|------|------|------|
| （无后缀） | 在屏模式 | 渲染到屏幕，受 VSync 约束 |
| `_off` | 离屏模式 | 渲染到 FBO，固定 1920×1080 |
| `_4k_off` | 4K 离屏模式 | 渲染到 FBO，3840×2160 |
| `_wqhd_off` | WQHD 离屏模式 | 渲染到 FBO，2560×1440 |

## 附录 B：源码文件参考

| 源码文件 | 功能说明 |
|----------|----------|
| `test_base.cpp` | GFXBench 4.0 测试基类，评分公式实现 |
| `test_base_gfx.cpp` | GFXBench 5.0 测试基类，扩展评分指标 |
| `rendertest.cpp` | RenderTest 评分实现 |
| `alu_test` | ALU 微测试引擎 |
| `ui_test` | 混合/UI 微测试引擎 |
| `cpu_overhead_test` | 驱动开销微测试引擎 |
| `compressed_fill_test` | 填充率微测试引擎 |
| `tess_test` | 曲面细分微测试引擎 |
| `Engine2` | Egypt/T-Rex 场景引擎（前向渲染） |
| `Engine3` | Manhattan 场景引擎（延迟渲染） |
| `Engine31` | Manhattan 3.1 场景引擎（延迟渲染 + Compute Shader） |
| `Engine4` | GFXBench 5.0 场景引擎（PBR + 完整现代管线） |
| `testlist_corporate.json` | 测试列表和 API 要求配置 |
| `testlist_5.0.json` / `testlist_5.1.json` | 版本特定测试列表 |

## 附录 C：DirectX 测试项对照

GFXBench 同时提供 DirectX 版本的测试，与 OpenGL 版本对应关系如下：

| OpenGL 测试 | DirectX 测试 | 最低 DX 版本 |
|-------------|-------------|-------------|
| gl_alu | dx_alu | DX 9.1 |
| gl_blending | dx_blending | DX 9.1 |
| gl_driver | dx_driver | DX 9.1 |
| gl_fill | dx_fill | DX 9.1 |
| gl_trex | dx_trex | DX 9.1 |
| gl_manhattan | dx_manhattan | DX 10.0 |
| gl_5_high/normal | dx_5_high/normal | DX 11.0 |
| gl_5_high/normal | dx12_5_high/normal | DX12 11.0 |

---

> **免责声明**：本报告基于 GFXBench 开源代码分析编写，部分技术细节来源于源码推断。实际渲染行为可能因 GPU 驱动版本和平台差异而有所不同。测试配置数据来源于 `testlist_corporate.json` 和 `testlist_5.0.json` 等配置文件。
