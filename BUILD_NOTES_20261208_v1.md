# Compositor Intel 移植构建说明 · 差异卡

**版本**：v1
**时间**：2026-12-08 21:30 (GMT+8)
**产物**：`out/Compositor.app`（x86_64，30 MB，ad-hoc 签名）
**上游**：robbietilton/Compositor 1.9.2 (build 88)，MIT
**状态**：✅ 已在 Intel Mac / macOS 15.7.6 上构建并运行，界面完整

---

## 一、结论

上游声明仅支持 Apple Silicon + macOS 26。本机构建证明：**代码层面可移植性良好，但需 6 类修复**。全部 194 个 Swift 文件、71 个 C 文件在 `x86_64-apple-macos15.6` 目标下编译通过并链接成功。

---

## 二、环境

| 项 | 值 |
|---|---|
| 机型 | iMac Pro (iMacPro1,1)，Intel Xeon W-2150B |
| 系统 | macOS 15.7.6 (24G707) |
| 工具链 | Command Line Tools（**未装完整 Xcode**） |
| Swift | 6.2.3 |
| SDK | `/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk` |
| clang | 17.0.0 |

**关键发现**：Xcode 26 要求 macOS 15.6+，本机达标；但 CLT 已自带 macOS 26 SDK，因此**无需安装 Xcode** 即可完成本次构建。

---

## 三、改动清单（14 项，全部在 `src/` 副本内，上游原文件未动）

| # | 文件 | 位置 | 改前 | 改后 | 理由 |
|---|---|---|---|---|---|
| 1 | `CompatibilityShims.swift` | 新增 | — | 4 个 `#available` 包装 | 收敛 26 专属 API 到一处 |
| 2 | `ContentView.swift` | 222/232/257 | `.sharedBackgroundVisibility(.hidden)` | `.compatHiddenSharedBackground()` | 26 专属，15 无此概念 |
| 3 | `ContentView.swift` | 223/236 | `ToolbarSpacer(...)` | 包 `if #available(macOS 26.0, *)` | 26 专属 |
| 4 | `UI/AppSlider.swift` | 106 | `.glassEffect(.clear, in:)` | `#available` + 半透明填充降级 | Liquid Glass 为 26 专属 |
| 5 | `IO/RawImporter.swift` | 109/117/145 | `isHighlightRecovery*` | `compatHighlightRecovery*` | 26 专属，15 报告为不支持 |
| 6 | `UI/BlendModePicker.swift` | 20 | `button.borderShape = .capsule` | 包 `if #available` | NSPopUpButton 26 新属性 |
| 7 | `UI/TypeControls.swift` | 166 | `button.borderShape = .capsule` | 包 `if #available` | 同上 |
| 8 | `UI/LayerSearchControls.swift` | 154/169 | `.labelReservedIconWidth(16)` | `.compatReservedIconWidth(16)` | Label 布局 26 新 API |
| 9 | `Document/Filters.swift` | 325 | `sides: Int 表达式` | `sides: UInt32(...)` | 编译器类型推断差异 |
| 10 | `Document/CameraRawShadows.swift` | 58 | 单行 `map` 闭包 | 拆为显式类型两步 | 推断超时（编译器差异） |
| 11 | `IO/ImageImporter.swift` | 125 | `scale` 推断为 `Double?` | 显式 `CGFloat` | 类型推断差异 |
| 12 | `CompositorApp.swift` | 24 | `WindowPlacement(size: visibleRect.size)` | 加有效性判断，无效回退 1180×780 | 窗口塌缩 |
| 13 | `CompositorApp.swift` | 16 | 无尺寸约束 | `.frame(minWidth: 920, minHeight: 620)` | 窗口塌缩 |
| 14 | `UI/ProjectWindowBridge.swift` | 36 | 无 | `window.contentMinSize = 920×620` | **最终生效的修复** |

第 9–11 项不是 API 可用性问题，是本机 Swift 6.2.3 与上游 Xcode 编译器在类型推断上的差异，语义完全等价。

---

## 四、与上游的行为差异（降级项，均为预期）

| 功能 | 上游（macOS 26） | 本构建（15.7.6） | 影响 |
|---|---|---|---|
| 滑块 Liquid Glass 效果 | 拖动时玻璃质感 | 半透明填充 + 投影 | 视觉差异，交互一致 |
| 工具栏共享背景 | 可关闭胶囊底 | 15 无此概念，保持原样 | 视觉差异 |
| 开关图标对齐 | 固定 16pt 宽 | 不生效，图标宽度不齐 | 轻微视觉差异 |
| RAW 高光恢复 | 可用 | 面板隐藏该开关 | RAW 用户少一项能力 |
| 弹出菜单胶囊边框 | 26 新外观 | 系统默认外观 | 视觉差异 |
| **自动更新（Sparkle）** | 可用 | **打桩，完全不可用** | 需手动更新 |
| webp 编解码 SIMD | NEON（ARM） | 纯标量（仓库存的是 NEON 实现，无 SSE） | webp 稍慢，功能一致 |
| 应用图标 / Assets.car | 有 | **缺失**（需 actool，须完整 Xcode） | Dock/Finder 显示默认图标 |

**注**：Sparkle 以独立桩模块（`stub/SparkleStub.swift`）替换，接口签名按 `UpdateDriver.swift` 实际实现反推，源码一行未改。Info.plist 中已移除 `SUFeedURL` / `SUPublicEDKey` / `SUEnableAutomaticChecks`，避免联网检查。

---

## 五、构建方法

```bash
cd compositor-build
./build.sh                 # 默认 Swift -Onone / C -O2
SWIFT_OPT=-O ./build.sh    # 需要性能时改用优化版（编译更慢）
```

脚本流程：编译 C（71 个）→ 编译并链接 Swift（194 个）→ 生成 Info.plist → 拷贝资源 → 经 `/tmp` 中转 ad-hoc 签名再回填。

**签名必须经 `/tmp` 中转**：项目目录位于 iCloud 同步区，`com.apple.fileprovider` / `com.apple.FinderInfo` 无法剥离，直接签名报 `resource fork ... not allowed`。

---

## 六、回滚

| 目标 | 操作 |
|---|---|
| 撤销全部改动 | 删除 `compositor-build/` 目录即可，未触碰任何系统文件或上游仓库 |
| 撤销应用偏好 | `defaults delete com.wonderassembly.compositor.intel` |
| 卸载应用 | 删除 `out/Compositor.app` |

构建产物使用独立 bundle id `com.wonderassembly.compositor.intel`，与官方版（`com.wonderassembly.compositor`）**不冲突**，可并存。

---

## 七、验证记录

| 检查 | 结果 |
|---|---|
| 全量类型检查（194 文件，15.6 目标） | 0 error |
| 链接 | 成功，可执行文件 30 MB |
| ad-hoc 签名校验 | `valid on disk` / `satisfies its Designated Requirement` |
| 进程存活 | ✅ 无崩溃报告 |
| 主窗口 | ✅ 2560×1373，UI 完整（工具栏/工具列/画布/图层面板/标签页/缩放控件/状态栏全部渲染） |
| Metal 渲染 | ✅ 画布透明格子与图层缩略图正常绘制 |

---

## 八、已知未验证项

- 实际绘图/滤镜操作的正确性（未做逐功能回归）
- PSD 导入导出
- MCP / 自动化接口
- 长时间运行稳定性
