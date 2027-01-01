# Y9000P 2022 · OpenCore EFI — 混合模式双卡共存分支（`dual-gpu`）

联想拯救者 Y9000P 2022 的 **BIOS 混合模式双卡共存稳态分支**：**i7-12700H + Intel Iris Xe（96EU / `8086:46A6`，主显内屏）+ NVIDIA GeForce RTX 3060 Laptop（`10DE:2560`，无头模式按需提供 Metal 3 算力与 NVENC0 硬编）+ macOS Sequoia 15.8.3**。

> **分支分工**
> - `main`：**RTX 3060 独显直连稳态基线**（NullMoth 3.4.1 / Metal 3，含完整 S3 睡眠与四码硬解）。
> - `igpu-xe`：**BIOS 混合模式 Intel Iris Xe 纯核显独立引导分支**（`-nvoff`，已验证真 ACPI S3 睡眠与唤醒门禁加固）。
> - `dual-gpu`（本分支）：**BIOS 混合模式双卡共存稳态版**（核显驱动内屏主显 + 独显无头模式按需调用 Metal 3 算力与 NVENC0 H.264/HEVC 硬编）。
>
> **克隆提示**
> - 仅需 EFI 引导：`git clone -b dual-gpu https://github.com/hysonli1/Y9000P-2022-OpenCore-3060.git`
> - 同时拉取 `WhateverXe` 源码子模块：`git clone -b dual-gpu --recurse-submodules https://github.com/hysonli1/Y9000P-2022-OpenCore-3060.git`
>
> ⚠️ **机器标识已清空**（`SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM`），必须用 [GenSMBIOS](https://github.com/corpnet/GenSMBIOS) 自行生成后填入 `EFI/OC/config.plist → PlatformInfo → Generic`，否则 iCloud / iMessage / App Store 相关功能不可用。
>
> ⚠️ **本分支不含用户态驱动安装包。** 双卡共存需要**同时**在 macOS 系统侧安装 `WhateverXe-Graphics 0.4.6`（Iris Xe）与 `NullMoth 3.4.1`（RTX 3060），以及 `extras/` 中的 `0x0A2F` Display Override 与双模式白名单文件。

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

1. `9cb5fe2` `vbt: select LFP1 (0x0008) when multiple internal eDP child devices exist`
2. `491d014` `display13: honor logical backing surface for non-DSI HiDPI framebuffer association`
3. `571955c` `display13: support 2-PPC high pixel clock watermarks and 2008-block single-pipe DBUF`
4. `1603921` `display13: route non-DSI scaled modes to GPU scaling in wrapDSIScalerSupport`
5. `37719be` `panel(y9000p): inject 384B 60/90/120/165Hz SDR EDID with 0x0A2F isolation for BOE0A1F`
6. `190961a` `Fix Display13 sleep/wake workLoop gate contention and lock ordering`
7. `681bb40` `Add opt-in -wex-noccs to disable Compute Command Streamer`

### 同步官方上游更新（速查）

```bash
cd WhateverXe
git fetch upstream
git rebase upstream/main          # 若上游已合入某层修复，直接 drop 对应 commit
python3 tools/build.py --release --sdk <MacKernelSDK> --lilu <Lilu.kext>
# 部署并实机验收后，回到仓库根目录同步更新 EFI/OC/Kexts/WhateverXe.kext 与子模块指针
```

---

## 相比 `igpu-xe`（纯核显）的增量

- **新增 `EFI/OC/ACPI/SSDT-PEG1-WAKE.aml`（v2）**
  - OEM Header：`Y9KP` / `PEG1WAKE` / `0x00002000`（1468 bytes）
  - SHA-256：`54a16091cd48a71bb8f01194e969d0fce8ca8509205fb13c34b8fd949fab7946`
  - 源码：`extras/acpi/SSDT-PEG1-WAKE.dsl`
  - 作用：修复 Y9000P 2022 在 BIOS 混合模式冷启动时导致 macOS 枚举不到 RTX 3060 的两项固件/ACPICA 问题——
    1. macOS ACPICA（`20160930`）会跳过联想 `SSDT-11.aml`（偏移 `0x1972..0x19A8`）中的模块级 `StoreOp (0x70)` 语句，导致 `\_SB.PC00.PEG1.{RSTG,PWRG,WAKG}` 全零；
    2. 混合模式 `SSDT-12` 已定义 `\_SB.PC00.PEG1.PEGP._INI`，因此改为在仅限 Darwin 的 `\_SB.PGWK._INI` 中补齐上述变量，并在 `IOPCIFamily` 枚举 PCI 前经 `PXP._ON` / `PON` / `L23D` 唤醒并训练 `PEG1` 链路（`LASX==1`）；在 BIOS 独显直连模式（`PSTA()==1 && LASX==1`）或非 Darwin 系统下保持硬件寄存器零改动。
- **`EFI/OC/config.plist` 差异**
  - 启用 `SSDT-PEG1-WAKE.aml`（共 9 张启用 SSDT）
  - 从 `boot-args` 中移除 `-nvoff` 与 `-v` 啰嗦滚屏（`4b67cc8`，避免 `20–35ms/行` 非缓存 UEFI 帧缓冲同步滚屏在双卡并发加载时拖超时 Wi-Fi 初始化），保留 NullMoth 驱动参数（`nvfb=1 nvaccel=1 nvrmtgp=1 nvrmgps=1 nvrmnvpcf=1 nmxvt=1 nvrmaspm=1`）与核显参数（`-allow3d -disablegfxfirmware -igfxdvmt -wex-noccs`，禁用 CCS0 计算环，避免息屏空闲 `mediaanalysisd` 挂死）；为确保稳态，**未**启用 `nvrtd3`
- **更新 `EFI/OC/Kexts/ForbiddenItlwm.kext`（`0.8.0-alpha.2` 自建版，SHA-256 `0095a0be...`）**
  - 保留 `-itlawdliranyband` 跨频段 AWDL 补丁，并新增 `iwx_init()` `300ms` 重试退避与 `InitRecovery` 有界延迟恢复（`{3,5,8,12}s` 最多 4 次，暴露 `ItlwmInitRecovery` IORegistry 遥测）
- **新增 `extras/nvmtl-allow-dualmode.txt`**
  - 双模式 Metal 白名单模板（`!WindowServer` + `!*`），可在混合双卡与独显直连之间切换无需反复修改该文件

---

## 系统侧配套与安装

1. **BIOS 设置**：将显示模式设为 **Hybrid / 混合模式**（`Discrete` 独显直连模式请使用 `main` 分支）。
2. **安装双卡用户态组件**：同时安装 `WhateverXe-Graphics 0.4.6`（`AMFIAnchor` 与 `AMFIAnchorInjector` 已随本分支 EFI 提供）与 `NullMoth 3.4.1`（RTX 3060 驱动与 Metal/NVENC 组件）。
3. **安装核显专属 Display Override（与独显 `DisplayProductID-a1f` 完全隔离）**：
   ```bash
   sudo mkdir -p /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5
   sudo cp extras/display-override/DisplayVendorID-9e5/DisplayProductID-a2f \
     /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5/DisplayProductID-a2f
   ```
4. **安装双模式白名单**：
   ```bash
   sudo cp extras/nvmtl-allow-dualmode.txt /Library/GPUBundles/nvmtl-allow.txt
   ```
   - 在混合双卡模式（`debug.nvaccelfb=0`）下，未列入白名单的进程默认仅枚举 Iris Xe，避免后台进程误唤醒或常驻占用 RTX 3060。
   - 需要长期走 RTX 3060 Metal 3 的进程，可将精确进程名加在 `!WindowServer` **上方**；仅需临时调用时使用下面的 `nvrun`。
   - 在独显直连模式（`debug.nvaccelfb=1`）下，`!WindowServer` + `!*` 会自动放行全部应用。
5. **（可选）在 `~/.zshrc` 中添加 `nvrun` 与 `nvenc` 快捷函数**：
   ```zsh
   # NullMoth RTX 3060 on-demand helpers (Y9000P 2022 Hybrid dual-GPU)
   # nvrun <cmd...>: bypass nvmtl-allow.txt to expose RTX 3060 Metal 3
   nvrun() {
     if [ $# -eq 0 ]; then
       echo "usage: nvrun <command> [args...]" >&2
       return 2
     fi
     NVMTL_PROCESS_ENV=1 NVMTL_ENABLE=1 "$@"
   }

   # nvenc <cmd...>: inject libnvencvt.dylib for RTX 3060 NVENC0 (H.264/HEVC VideoToolbox)
   nvenc() {
     if [ $# -eq 0 ]; then
       echo "usage: nvenc <command> [args...]" >&2
       return 2
     fi
     DYLD_INSERT_LIBRARIES="/Library/GPUBundles/NVMTLDriver.bundle/Contents/MacOS/libnvencvt.dylib" \
     NVENCVT_AMPERE_ENC=1 \
     "$@"
   }
   ```
   - **`nvrun <命令> [参数...]`**：通过 `NVMTL_PROCESS_ENV=1 NVMTL_ENABLE=1` 临时跳过 `nvmtl-allow.txt` 暴露 RTX 3060 Metal 3（例如 `nvrun python3 train.py`、`nvrun open -a Blender`）。
   - **`nvenc <命令> [参数...]`**：注入 `libnvencvt.dylib` 与 `NVENCVT_AMPERE_ENC=1` 调用 RTX 3060 NVENC0 进行 H.264/HEVC VideoToolbox 硬编（适用于 Homebrew `ffmpeg` 等非 SIP 受保护二进制；macOS 会对 `/usr/bin/*` 等 SIP 受保护程序剥离 `DYLD_INSERT_LIBRARIES`）。
   - **Sunshine 串流说明**：若 Sunshine 已通过 LaunchAgent 注入 `libnvencvt.dylib` + `NVENCVT_AMPERE_ENC=1`，它会直接对接 `NVRM` 调用 RTX 3060 NVENC0，**无需** `nvrun` 也**不受** `nvmtl-allow.txt` 限制，可自动实现「核显负责桌面合成与抓屏 + RTX 3060 NVENC0 负责 HEVC/H.264 硬编」。

---

## 实测验收状态（纯冷启动）

- **启动与稳定性 — 全绿**：
  - 纯冷启动（`kern.sleeptime=0`），`bootguard` 通过；
  - `/Library/Logs/DiagnosticReports` 与 `~/Library/Logs/DiagnosticReports` 自开机起 **`0`** 条崩溃/Panic/看门狗记录；
  - `WhateverXe Fault/Fail = []`，`0` Display Pipe Underrun，`NVRM` / `NVAccel` 零错误零警告。
- **双卡加载与 Metal 算力 — 全绿**：
  - **Intel Iris Xe**（`8086:46A6`，`1536 MB`，Metal 2）：驱动内置 BOE `09E5:0A2F`（`2048×1280 2x HiDPI @ 165Hz`，经典 5 档分辨率 × `60 / 90 / 120 / 165Hz`，`GPU_scaled`，DBUF 2008 块）。
  - **RTX 3060 Laptop**（`10DE:2560`，6 GB，8192 MB ReBAR，`NVRM 3.4.1`，ASPM L1）：PCIe 链路达 **`Gen4×8`**（`LinkStatus=0xf084 DLLLA=1`），`NVAccelHeadless=True`，`debug.nvaccelfb=0`，待机常驻 `NVAccel` 客户端 **`0`**（GPU 利用率全项 `0%`，待机约 `55°C`）。
  - **白名单与算力实测**：默认 Metal 仅枚举 Iris Xe；经 `nvrun` 后可同时枚举双卡，**Iris Xe（Metal 2）与 RTX 3060（Metal 3）Compute 着色器实测均 `PASS`**。
- **硬件编解码与 Sunshine — 6/6 PASS**：
  - 普通 `h264_videotoolbox`（Intel TGLVA 1080p60）：**`PASS`**（`0` 解码报错）
  - `nvenc` `h264_videotoolbox`（RTX 3060 NVENC0 1080p60）：**`PASS`**（`0` 解码报错）
  - `nvenc` `hevc_videotoolbox`（RTX 3060 NVENC0 1080p60）：**`PASS`**（`0` 解码报错）
  - VideoToolbox H.264 / HEVC 1080p60 硬件解码：**`PASS`**
  - Sunshine（`libnvencvt.dylib`）：`h264_vt` 与 `hevc_vt` 均探测就绪（**`PASS`**）
- **Wi-Fi 与 AWDL 冷启动 — 全绿**：
  - 移除 `-v` 并换装新版 `ForbiddenItlwm.kext` 后，冷启动 `0.233s` 一次就绪 `driver available`、约 `22s` 自动入网，`ItlwmChannelsInfoLast` 习得 `CN` `6/36/44/149` 信道，`ITLAWDLCoexOwnWidth=80`、`ItlwmRxErrors` 全零。
- **CCS0 禁用与过夜待机 / 连续 Idle Sleep 实测通过**：
  - 启用 `-wex-noccs` 后 `TGLNoCCSReady=Yes`、CCS0 `consumed=0`；连续运行 `10h19m` 期间经历 3 次完整 `Idle Sleep`（`6329s` / `1473s` / `3199s`）均正常唤醒，`WEXDisplay13WakeGate`（`wakeCalls=6`）全零重试/超时/失败，`IntelAccelerator recoveryCount=0`，零崩溃/零 `.gpuRestart`。

已知说明与限制：

- **无头待机功耗策略**：为确保稳定性，本分支未启用 `nvrtd3`，RTX 3060 保持在无头 D0 + ASPM L1（待机约 `55°C`）而非 RTD3 D3cold。
- **「系统信息」Metal 版本显示**：由于 `system_profiler` 默认不在 `nvmtl-allow.txt` 白名单内，「系统信息」里 RTX 3060 会显示为 `Metal 2`；白名单内或通过 `nvrun` 启动的进程会获得完整 `Metal 3`。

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
│   │   ├── ACPI/              # 9 张启用 SSDT（新增 SSDT-PEG1-WAKE.aml）
│   │   ├── Drivers/  Kexts/   # 含 AMFIAnchor / AMFIAnchorInjector / WhateverXe
│   │   └── Resources/  Tools/
│   └── no-use/                # 未启用或已精简的归档文件
└── extras/
    ├── acpi/
    │   ├── SSDT-PEG1-WAKE.dsl # 混合模式冷启动唤醒 PEG1 源码（v2）
    │   └── SSDT-PNLF.dsl
    ├── display-override/DisplayVendorID-9e5/DisplayProductID-a2f
    └── nvmtl-allow-dualmode.txt
```

## 第三方组件与免责

本分支包含的所有社区第三方组件（OpenCore、Lilu、VirtualSMC、WhateverXe、AMFIAnchor、AppleALC、OpenIntelWireless、VoodooI2C、YogaSMC、USBToolBox 等）**各自遵循原有许可**，本仓库不对其重新授权。

这是**个人机器的工作备份**，不是通用模板。请先备份自己的 EFI 并使用独立 U 盘测试，风险自负。
