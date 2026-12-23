<p align="center">
  <img src="Sources/MetalDuck/Assets/GlassMark.png" width="96" height="96" alt="MetalDuck">
</p>

<h1 align="center">MetalDuck</h1>

<p align="center">
  为 macOS 上的任意窗口或显示器提供超分缩放与帧生成。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.3.3-orange" alt="Version 1.3.3">
  <img src="https://img.shields.io/badge/platform-macOS%2015%2B-blue" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license">
</p>

<p align="center">
  <a href="https://metalduck-production.up.railway.app">官网</a> ·
  <a href="https://github.com/Nycolazs/MetalDuck/releases/latest">下载</a> ·
  <a href="README.md">English</a>
</p>

MetalDuck 会捕获一个窗口或整个显示器，在相邻真实帧之间生成中间帧，并可在显示到独立悬浮层之前使用 MetalFX 对画面进行超分缩放。它主要面向在 Apple silicon Mac 上游玩的游戏、视频和动漫。

悬浮层会跟随源窗口并忽略鼠标点击，因此你仍然可以在原窗口中正常操作或观看。帧生成需要先拿到下一帧真实画面才能绘制中间帧，因此画面会比源内容滞后大约 1 个捕获帧。

<p align="center">
  <img src="docs/images/control-panel.png" width="780" alt="MetalDuck 主窗口，动漫预设开启 4× 帧生成">
</p>

## 可配置项

- **捕获**：支持捕获整个显示器或单个窗口，可选是否包含光标。捕获帧率是 MetalDuck 每秒保留的最大帧数；队列深度是系统在使用前可缓冲的帧数。
- **帧生成**：关闭、2×、3× 或 4×。输出帧率等于“捕获帧率 × 倍率”，例如 30 fps 开 4× 即 120 fps，本身没有独立的帧率上限。
- **缩放**：支持 MetalFX Spatial 或原生线性重采样；可调整缩放比例、匹配输出窗口、采样方式和锐化。
- **动态分辨率**：当单帧渲染超时时自动降低渲染比例，有余量时再逐步回升。
- **配置**：内置“游戏”“动漫”“视频”三组预设，点击 `+` 可将当前设置保存为自定义配置。
- **指南**：侧边栏的书本图标用于说明各项控制的作用，并可快速打开 GitHub 仓库。
- **监控**：主窗口内的实时监控页，展示捕获、输出与生成帧率、图表、负载以及事件日志。点击侧边栏“监控”进入，再次点击或按 `Esc` 返回。

## Lossless Scaling（可选）

MetalDuck 可以使用你自己从 Steam 版 [Lossless Scaling](https://store.steampowered.com/app/993090/) 获取的 `Lossless.dll`。本软件不会内置该文件，需要你的 Steam 库中拥有该应用。

1. 在 **帧生成** 卡片的 *Lossless.dll* 一行点击 **Steam 控制台**。这会打开 Steam 客户端中的 `steam://open/console`，并自动复制以下命令：

   ```
   download_depot 993090 993091
   ```

2. 将命令粘贴到控制台中并运行。
3. 下载完成后，MetalDuck 会在启动或切回前台时自动从以下路径导入：
   `~/Library/Application Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/steamapps/content/app_993090/depot_993091/`
   导入后的副本保存在 `~/Library/Application Support/MetalDuck/Lossless.dll`，当 Steam 下载更新版本时会自动重新导入。也可以点击同一行的 **导入…** 手动选择其他位置的文件。
4. 将 **引擎** 切换为 **Lossless FG**。MetalDuck 会从你的 `Lossless.dll` 读取 LSFG 3.1 着色器，在应用内通过 [SPIRV-Cross](https://github.com/KhronosGroup/SPIRV-Cross) 转译为 Metal，并通过基于 MIT 协议的 [lsfg-metal](https://github.com/MaximKotliar/lsfg-metal)（[Lightscale](https://github.com/MaximKotliar/lightscale) 同款引擎）在 GPU 上运行。每次会话首次启动需要 1–2 秒；如果失败，MetalDuck 会提示原因并回退至自有引擎。**倍率** 决定在两帧捕获之间生成的帧数。

引擎下方提供两项与 lsfg-vk 对应的调节选项：

- **LSFG 模式**：*画质*，或 *性能*（仅使用一半特征通道：速度更快，画面略柔和）。
- **光流比例**：运动搜索的分辨率，范围为捕获分辨率的 25%–100%，越低越快。

在 M 系列 Mac 上（1080p、2×），LSFG 在 100% 画质模式下每真实帧约耗时 2.1 ms GPU 时间，在 50% 性能模式下约 0.8 ms。

所有着色器始终仅保存在你的 Mac 本地，MetalDuck 既不分发也不会上传它们。

## 使用方法

1. 打开 MetalDuck，并在 macOS 弹窗中允许 **屏幕录制** 权限，否则无法捕获到画面。
2. 选择一个预设，或手动调整参数。在 120 Hz 屏幕上观看 24 fps 视频时，建议从 **动漫** 预设起步（捕获上限 30、帧生成 4×）。
3. 选择要捕获的窗口或显示器。
4. 点击 **开始**，或通过菜单栏图标启动。首次启动时会要求你设置停止缩放的快捷键；无论何时，`⌃⌥⌘⎋`（Control-Option-Command-Escape）都可以强制停止缩放。
5. 悬浮层会覆盖在源窗口上方。可通过主按钮、菜单栏图标或快捷键 **停止**。

状态栏会实时显示捕获帧率、输出帧率、生成帧率以及当前渲染分辨率。

## 帧生成工作原理

MetalDuck 无法从被捕获的应用中获取运动矢量，而是通过分析相邻两帧真实画面估算运动，并合成其间的中间帧。

```mermaid
flowchart LR
  capture["ScreenCaptureKit<br/>带时间戳的捕获帧"] --> ring["5 帧环形缓冲"]
  ring --> flow["Vision 双向光流"]
  ring --> clock["显示时钟<br/>滞后 1 帧"]
  flow --> warp["按目标时刻变形双帧"]
  clock --> warp
  warp --> scale["MetalFX 超分缩放"]
  scale --> screen["悬浮层显示"]
```

1. **捕获**：ScreenCaptureKit 会在窗口重绘时输出帧并保留重绘时间戳。浏览器重绘频率通常高于视频本身（Firefox 播放 24 fps 预告片时每秒会发出超过 60 帧），因此与上一帧内容完全相同的重复帧会被跳过，否则会导致运动卡顿一步再突然跳变。配置中的捕获帧率上限仅对去重后的帧生效，因此 30 fps 上限会完整保留 24 fps 视频的每一帧；若直接在 ScreenCaptureKit 中限制为 30 fps，反而会把 24 fps 帧挤到 33 ms 网格上。

   浏览器展示视频帧的时间也有轻微抖动（测试中 Firefox 的 24 fps 视频帧间隔在 27–69 ms 之间）。由于每帧运动实际上仍按固定周期推进，当时间戳符合稳定节拍时，MetalDuck 会将帧对齐到该节拍上；而对于帧率不稳定的内容（如多数游戏），则保留原始时间戳。

2. **光流**：每个保留的帧会复制到 5 帧环形缓冲中，并在 GPU 上按长边 800 像素下采样。随后使用 Apple 的 Vision 框架（`VNGenerateOpticalFlowRequest` revision 1）双向估算像素级运动，两方向并行在 M1 Pro 上约耗时 20 ms，最多同时进行 2 组计算，结果严格绑定到对应的两帧。

   这里特意选用 revision 1。新版本在某些快速物体上略好，但耗时约 150 ms 且输出的是亚像素运动，实时画面无法承受这么高的延迟。

   Vision 对镜头整体运动追踪很好，但几乎无法捕捉静止背景上独立移动的物体（测试中 120 px 的位移仅返回 4 px）。因此 GPU 会同时执行块搜索：先在 1/8 分辨率下搜索至约 320 px，再在 1/4 分辨率下亚像素精化，并剔除往返校验失败或与邻块不一致的匹配（例如重复文字误匹配）。在块运动与 Vision 光流明显不同的区域，会按像素选择对齐更准的运动矢量，并只采用能够看到该像素的帧；其余区域继续使用 Vision 光流。整个块搜索每对帧仅需约 4 ms GPU 时间。

   块搜索同时用于检测切镜/闪白/大跳跃：如果超过 35% 的高细节区域找不到可靠匹配，该帧对会被判定为切镜（测试中普通运动包括快速物体最多 25% 未匹配，切镜在 40%–100%）。此时不会强行插帧，而是保持上一帧直到新帧到达。对于超出搜索范围的局部高速物体，则回退到 Vision 变形。

   某些帧对虽然可匹配但难以平滑插值（高速动作、大幅跳帧的动漫、旋转或形变物体），插帧容易出现撕裂和半透明重影。因此 GPU 会在中点时刻评估各运动候选并统计无法拟合的区域占比。测试中真实实拍影片 ≤ 0.07%，平移镜头中的高速物体为 0.2%–2.2%，高速赛璐璐动漫为 1%–2.9%。**伪影抑制** 设置即基于该指标工作：**均衡**（默认）在 0.3% 开始向更近的真实帧过渡，1.5% 起仅显示真实帧；**强** 的阈值为 0.1% 与 0.6%；**关闭** 则不干预。平滑因子会部分延续到下一帧，避免临界场景频繁切换。

3. **显示时刻**：渲染运行在独立线程上，由 `CAMetalDisplayLink` 驱动节拍。悬浮层运行在最新捕获帧之后约“一个捕获间隔 + 光流耗时”的时刻，此时前后两帧均已到达且光流通常已就绪。延迟只会平滑漂移而不会跳变，避免产生播放变速感。

4. **中间帧合成**：首先为两帧每个像素分配运动矢量（Vision 光流，或在独立运动区域采用对齐更好的邻近块矢量），再将两帧像素分别前向/后向 **溅射（splatting）** 到目标时刻。两帧同时命中的区域取双方可见信息；仅单帧命中的区域（如人物刚露出的背景或即将被遮挡的背景）只采用可见帧；两层重叠处则按匹配可靠度决定权重，使前景移动物体压过背景。如果精确帧对的光流尚未就绪，最多允许借用相邻 2 帧的结果，且仅在两帧变形后的颜色仍一致时使用。

   在引入 splatting 之前，运动矢量是从旧帧同一位置读取的，导致移动人物背后刚露出的背景被拖拽，边缘出现光晕与半透明残影。在带运动模糊的大型行走人物测试中，splatting 将人物区域 PSNR 从 32.2–33.4 dB 提升至 34.9–35.6 dB，实拍素材平均也从 46.9 dB 提升至 47.1 dB。

5. **缩放**：MetalFX 在插帧完成后执行，因此超分算法看到的是你最终实际观看的画面。

完整说明与测试数据请参阅 [docs/FRAME_GENERATION.md](docs/FRAME_GENERATION.md)。

### 局限性

桌面捕获没有深度信息，也没有游戏提供的逐像素运动矢量，所有运动均仅凭画面估算。两帧之间位移超过约 320 像素的物体可能会丢失匹配；高速物体露出背景的细窄边缘处仍可能存在轻微撕裂。

整体画面会滞后大约 1 个捕获帧 + 光流耗时（约 30–40 ms）+ macOS 显示合成耗时（约 41 ms）。对于 24 fps 视频，画面大约比声音滞后 115–130 ms。等待下一帧到达正是能够生成中间帧的前提，Windows 上的 Lossless Scaling 也是基于相同的原理。

## 实测表现

在 M1 Pro 上测试 1.3 版本，24 fps 视频源，动漫预设，4× 帧生成：

| | 之前 | 1.3 |
|---|---|---|
| 捕获帧间隔 | 33、33、33、67 ms | 41–42 ms |
| 实际显示帧率 | 112–116 fps | 118–120 fps |
| 单步运动平均误差 | 2–3 ms | 0.4–1.2 ms |

同一段 24 fps 视频在 Safari 悬浮层下可稳定维持 24 fps 捕获和约 118 fps 显示。视频播放不会受悬浮层影响，但部分网页动画可能会因系统检测到窗口被遮挡而暂停。

在离线对比真实中点帧时，40 px 位移测试中当前管线达到 33.3 dB，旧版为 29.4 dB，普通线性淡入淡出为 25.9 dB（越高越接近真实帧）。

## 环境要求

- Apple silicon Mac（M1 或更新芯片）
- macOS 15 或更高版本
- 屏幕录制权限

## 本地化（简体中文）

此分支已同步至上游 **v1.3.3**（SwiftUI + Liquid Glass 全新界面，Apple 神经引擎插帧引导），并新增完整的中英文双语本地化支持（`en.lproj` / `zh-Hans.lproj`），默认跟随 macOS 系统语言切换，无需额外配置。

## 构建与运行

```bash
swift build
.build/debug/MetalDuck
```

如果本地未安装 Xcode 的可选组件 `Metal Toolchain`，可以改用 native 构建引擎（`Present.metal` 本身在运行时从源码编译）：

```bash
swift build --build-system native
.build/debug/MetalDuck
```

打包带版本号的 Release DMG：

```bash
bash scripts/create_release.sh
```

完成后会在 `dist/MetalDuck-1.3.3.dmg` 生成安装包。打开后将 MetalDuck 拖入“应用程序”即可使用。

上游正式发布版本见 [GitHub Releases](https://github.com/Nycolazs/MetalDuck/releases)。

## 官网

落地页 [metalduck-production.up.railway.app](https://metalduck-production.up.railway.app) 的源码位于 [`site/`](site/)，其中包含运行与部署说明。

## 开源协议

MIT，详见 [LICENSE](LICENSE)。
