# Y9000P 2022 · OpenCore EFI — Intel Iris Xe 核显独立引导分支（`igpu-xe`）

联想拯救者 Y9000P 2022 的 **Intel Iris Xe（96EU / `8086:46A6`）核显独立引导分支**：**i7-12700H + BIOS 混合模式（屏蔽 RTX 3060）+ macOS Sequoia 15.8.3**。

> **分支分工**
> - [`main`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/main)：**RTX 3060 独显直连稳态基线**（NullMoth 3.4.1 / Metal 3，含完整 S3 睡眠与四码硬解）。
> - `igpu-xe`（本分支）：**Iris Xe 纯核显独立引导稳态版**（`-nvoff` + WhateverXe 0.9.0 定制分支 + `GPU_scaled` 零花屏 + `0x0A2F` 独显隔离 + 真 ACPI S3 睡眠与唤醒门禁加固）。
> - [`dual-gpu`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/dual-gpu)：**BIOS 混合模式双卡共存稳态版**（基于本分支新增 `SSDT-PEG1-WAKE` v2 与双模式白名单，核显主显内屏 + RTX 3060 无头模式按需提供 Metal 3 算力与 NVENC0 硬编）。
>
> **克隆提示**
> - 仅需 EFI 引导：`git clone -b igpu-xe https://github.com/hysonli1/Y9000P-2022-OpenCore-3060.git`
> - 同时拉取 `WhateverXe` 源码子模块：`git clone -b igpu-xe --recurse-submodules https://github.com/hysonli1/Y9000P-2022-OpenCore-3060.git`
>
> ⚠️ **机器标识已清空**（`SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM`），必须用 [GenSMBIOS](https://github.com/corpnet/GenSMBIOS) 自行生成后填入 `EFI/OC/config.plist → PlatformInfo → Generic`，否则 iCloud / iMessage / App Store 相关功能不可用。
>
> ⚠️ **本分支不含用户态驱动安装包。** 核显图形加速需要另行安装系统级 `WhateverXe-Graphics 0.4.6`（`AMFIAnchor` 已内置于 EFI），以及 `extras/` 中的 `0x0A2F` Display Override 文件。

---

## `WhateverXe` 源码子模块（与 `EFI/` 同级）

根目录的 `WhateverXe/` 是指向 Fork 仓 [hysonli1/WhateverXe](https://github.com/hysonli1/WhateverXe) 的 Git 子模块：

| 项目 | 值 |
|---|---|
| 上游基线 | [b00t0x/WhateverXe](https://github.com/b00t0x/WhateverXe) `0.9.0`（`6a92835`） |
| 定制分支 / Tag | `y9000p-2022` / [`v0.9.0-y9000p.3`](https://github.com/hysonli1/WhateverXe/tree/v0.9.0-y9000p.3) |
| 精确 Commit | `681bb401d06a6dc6effd220f6f504a35388bd76c` |
| `WhateverXe.kext` SHA-256 | `0989fd579b0f1a9379a2985a62feb691c8c1e6d056014015e62e8e8e09e00927` |

`6a92835..v0.9.0-y9000p.3` 共拆分为 7 层正交原子 commit（便于后续 `rebase` 上游修复时逐条 drop）：

1. `9cb5fe2` `vbt: select LFP1 (0x0008) when multiple internal eDP child devices exist` — 修复多内部 eDP 描述符下 VBT 误拒面板关联。
2. `491d014` `display13: honor logical backing surface for non-DSI HiDPI framebuffer association` — 放行非 DSI 缩放逻辑表面关联，根治 HiDPI 冷启动黑屏。
3. `571955c` `display13: support 2-PPC high pixel clock watermarks and 2008-block single-pipe DBUF` — 对齐 Display 13 2px/clk 高刷水印与单 Pipe 满额 2008 块（S0+S1）DBUF，同步对齐 `tests/display13_wm.cpp` 契约单测。
4. `1603921` `display13: route non-DSI scaled modes to GPU scaling in wrapDSIScalerSupport` — 规避 TGL donor 缺失 ADL-P `PIPE_MISC2`/`PIPE_CHICKEN` 缩小勘误，将所有缩放模式统一交给原生 `GPU_scaled`（`0x00500003`），保留 `1:1`（含 `sourceW/sourceH == 0`）直通。
5. `37719be` `panel(y9000p): inject 384B 60/90/120/165Hz SDR EDID with 0x0A2F isolation for BOE0A1F` — 为 BOE `NE160QDM-NY1` 注入 384B 四档无 HDR EDID（隐藏 TGLFB 灰白 HDR 开关），抬高 `fb+0x4368` 至 1080 MHz，并将核显 ProductID 隔离为 `0x0A2F`，不干扰独显 `0x0A1F`。
6. `190961a` `Fix Display13 sleep/wake workLoop gate contention and lock ordering` — 移植并加固 [b00t0x/WhateverXe#252](https://github.com/b00t0x/WhateverXe/issues/252)（[Mou7s/WhateverXe@7b9692c](https://github.com/Mou7s/WhateverXe/commit/7b9692c136cd79300901da01f78f21c980348e4d) / Inward-dev `c539a08`）：统一 `workLoop -> c.lock` 锁序、为 `IOWorkLoop::tryCloseGate()` 与 BAR0 就绪增加有界重试，并暴露 `WEXDisplay13WakeGate` 遥测。
7. `681bb40` `Add opt-in -wex-noccs to disable Compute Command Streamer` — 移植 opt-in `-wex-noccs` 补丁（参考 [Mou7s/WhateverXe@a838d444](https://github.com/Mou7s/WhateverXe/commit/a838d444) / `tsuchinaka/XePlus`），在 `start()` / `initModeRegisters()` 路径将 `EnableMultiContext`（bit 33）置 0 禁用存在 Gen12 LP 挂死勘误的 CCS0 独立计算流并将 Compute 回退至 RCS0，消除息屏空闲时 `mediaanalysisd` 引发的 CCS0 挂死与睡眠/看门狗死机，暴露 `TGLNoCCSReady` 遥测。

### 同步官方上游更新（速查）

```bash
cd WhateverXe
git fetch upstream
git rebase upstream/main          # 若上游已合入某层修复，直接 drop 对应 commit
python3 tools/build.py --release --sdk <MacKernelSDK> --lilu <Lilu.kext>
# 部署并实机验收后，回到仓库根目录同步更新 EFI/OC/Kexts/WhateverXe.kext 与子模块指针
```

---

## 相比 `main`（独显直连）的增量

- **新增 EFI 文件**：
  - `EFI/OC/ACPI/SSDT-PNLF.aml`（源码见 `extras/acpi/SSDT-PNLF.dsl`，`UID = 19` 匹配 `XeBacklightProfile` `F19Txxxx`）
  - `EFI/OC/Kexts/AMFIAnchor.kext`（`0.1.2`）
  - `EFI/OC/Kexts/AMFIAnchorInjector.kext`
  - `EFI/OC/Kexts/WhateverXe.kext`（`0.9.0`，定制构建 `0989fd57...`）
- **`EFI/OC/config.plist` 差异**：
  - 启用 `SSDT-PNLF.aml`、`AMFIAnchor.kext`、`AMFIAnchorInjector.kext`、`WhateverXe.kext`
  - 新增 `DeviceProperties` → `PciRoot(0x0)/Pci(0x2,0x0)`（`framebuffer-patch-enable`、`framebuffer-stolenmem`）
  - 关闭独显专用 `NMHDA.kext` 与 `IONDRVSupport` 屏蔽补丁
  - `boot-args` 增加 `-allow3d -disablegfxfirmware -nvoff -igfxdvmt -wex-noccs`（并去掉 `nmhdavol=1`）
- **新增仓库配套（`extras/`）**：
  - `extras/acpi/SSDT-PNLF.dsl`：核显内屏背光 SSDT 源码
  - `extras/display-override/DisplayVendorID-9e5/DisplayProductID-a2f`：核显专属 HiDPI Override 模板

---

## 系统侧配套与安装

1. **BIOS 设置**：将显示模式切为 **Hybrid / 混合模式**（`Discrete` 独显直连模式请使用 `main` 分支）。
2. **安装用户态组件**：按 [WhateverXe](https://github.com/b00t0x/WhateverXe) 官方流程安装 `WhateverXe-Graphics 0.4.6`（`AMFIAnchor` 与 `AMFIAnchorInjector` 已随本分支 EFI 提供）。
3. **安装核显专属 Display Override（与独显 `DisplayProductID-a1f` 完全隔离）**：
   ```bash
   sudo mkdir -p /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5
   sudo cp extras/display-override/DisplayVendorID-9e5/DisplayProductID-a2f \
     /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5/DisplayProductID-a2f
   ```
   重启后系统将把核显内屏识别为 `09E5:0A2F`（匹配 `F19T0a2f` 原生调光），而独显仍使用原来的 `DisplayProductID-a1f`。

---

## 实测验收状态

已验证通过：

- **核显图形加速与背光**：Intel Iris Xe（96EU / `1536 MB`）Metal 2 正常点亮；原生 `AppleBacklightDisplay`（`F19T0a2f`，`0~1024`）调光正常。
- **全分辨率 × 全刷新率零花屏零欠载**：经典 5 档（`2560×1600`、`2048×1280`、`1680×1050`、`1440×900`、`1280×800`）× `60 / 90 / 120 / 165Hz` 全列表实测零花屏、零摆动；48 组 `IOFBModes` 为 **4 组 `1:1` + 44 组 `GPU_scaled` (`0x00500003`) + 0 组硬件 `PipeScaler`**；`N97FB*Fault*` / `Fail*` 为 0、`Display Pipe Underrun` 为 0、DBUF 满额 **2008 块**（`0x7ff0028`）。
- **HDR 灰白开关已隐藏**：核显专属 384B EDID 已移除 CTA `0x06` HDR 块。
- **VideoToolbox 媒体引擎**：H.264 硬解与硬编（含 4K60）、HEVC 硬解实测通过。
- **其余外设与生态**：OpenCore `1.0.8-RELEASE`、AppleALC、AX211 无线/蓝牙（`ForbiddenItlwm 0.8.0-alpha.2` 自建版，含 `-itlawdliranyband` 跨频段补丁及 `iwx_init` 退避/`InitRecovery` 延迟自愈，`0095a0be...` + `BTLEAdvFixup`）、I2C 触控板、YogaSMC 风扇与温度、UTBMap 14 口 USB 映射与 `main` 分支保持一致。
- **真 ACPI S3 睡眠与唤醒**：连续 3 次真 S3 睡眠（57s / 154s / 89s）均在 **0.73–0.76s** 内正常唤醒；`WEXDisplay13WakeGate`（`wakeCalls=6`、`gateRetriesTotal=0`、`gateTimeouts=0`、`barTimeouts=0`、`pg0Timeouts=0`、`restoreFailures=0`）与 `Fault/Fail` 全零，醒后全分辨率/全刷新率切换及 VideoToolbox H.264 硬编硬解正常。
- **`-wex-noccs` 禁用 CCS0 与过夜待机验证**：启用 `-wex-noccs` 后日志输出 `[IGPU] Multi-Context (Compute Command Streamer) Disabled!`，`TGLNoCCSReady=Yes`、CCS0 `consumed=0`；已通过过夜待机 3 次完整 `Idle Sleep` 唤醒且 `recoveryCount=0`（消除息屏空闲 `mediaanalysisd` 触发的 CCS0 挂死）。

已知限制：

- **HEVC 硬编（`-12908`）与 VP9 / AV1 硬解**：受 macOS Intel TGL 驱动原生限制，属正常现象。
- **USB-C 物理 DP 视频输出**：暂无 DP-In 外接显示器实测。

---

## 目录结构

```text
.
├── .gitmodules                # 声明根目录 WhateverXe 子模块
├── WhateverXe/                # 子模块：hysonli1/WhateverXe (y9000p-2022 @ 681bb40)
├── EFI/
│   ├── BOOT/BOOTx64.efi
│   ├── OC/
│   │   ├── config.plist       # 已清空机器标识，需自行填写
│   │   ├── OpenCore.efi
│   │   ├── ACPI/              # 8 张启用 SSDT（新增 SSDT-PNLF.aml）
│   │   ├── Drivers/  Kexts/   # 新增 AMFIAnchor / AMFIAnchorInjector / WhateverXe
│   │   └── Resources/  Tools/
│   └── no-use/                # 未启用或已精简的归档文件
└── extras/
    ├── acpi/SSDT-PNLF.dsl
    └── display-override/DisplayVendorID-9e5/DisplayProductID-a2f
```

## 第三方组件与免责

本分支包含的所有社区第三方组件（OpenCore、Lilu、VirtualSMC、WhateverXe、AMFIAnchor、AppleALC、OpenIntelWireless、VoodooI2C、YogaSMC、USBToolBox 等）**各自遵循原有许可**，本仓库不对其重新授权。

这是**个人机器的工作备份**，不是通用模板。请先备份自己的 EFI 并使用独立 U 盘测试，风险自负。
