# Y9000P 2022 · OpenCore EFI (RTX 3060)

联想拯救者 Y9000P 2022 的个人 OpenCore EFI 备份：**i7-12700H + RTX 3060 Laptop**。

> **分支分工**
> - `main`（本分支）：**RTX 3060 独显直连稳态基线**（NullMoth 3.4.1 / Metal 3，含完整 S3 睡眠与四码硬解）。
> - [`igpu-xe`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/igpu-xe)：**BIOS 混合模式 Intel Iris Xe 核显独立引导分支**（根目录挂载 [`WhateverXe`](https://github.com/hysonli1/WhateverXe/tree/y9000p-2022) 子模块，与本分支共享精简后的经典 5 档分辨率 × 四档刷新率）。
> - [`dual-gpu`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/dual-gpu)：**BIOS 混合模式双卡共存分支**（Intel Iris Xe 驱动内屏主显 + RTX 3060 无头模式按需提供 Metal 3 算力与 NVENC0 硬编，含 `SSDT-PEG1-WAKE` v2 与双模式白名单）。

> ⚠️ **这份 EFI 不含显卡驱动。** 本机内屏接在 NVIDIA 独显上，macOS 下需要单独安装系统级的 NullMoth/1401 NVIDIA 驱动（含固件与 Metal 组件），EFI 本身只负责引导与配置。没有装驱动的机器，这份 EFI 起不到图形加速。
>
> ⚠️ **机器标识已清空**（`SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM`），必须用 [GenSMBIOS](https://github.com/corpnet/GenSMBIOS) 自行生成后填入 `EFI/OC/config.plist → PlatformInfo → Generic`，否则 iCloud / iMessage / App Store 相关功能不可用。

---

## 机器配置

| 项目 | 值 |
|---|---|
| 机型 | Lenovo Legion Y9000P 2022（`LENOVO LNVNB161216`） |
| BIOS | `J2CN40WW` |
| CPU | Intel Core i7-12700H，Alder Lake-H，14C/20T |
| 独显 | NVIDIA GeForce RTX 3060 Laptop（`10DE-2560`），`\_SB.PC00.PEG1.PEGP` |
| 内屏 | BOE `BOE0A1F`，2560×1600，eDP，**直连独显** |
| 无线 | Intel Wi-Fi 6E AX211（`8086-51F0`，CNVi，`\_SB.PC00.CNVW`） |
| 蓝牙 | 同 AX211，USB 总线，`8087-0033` |
| 有线 | Realtek RTL8168（`10EC-8168`） |
| 音频 | Realtek via Intel HDA（`8086-51C8` / `10EC-0257`） |
| 存储 | SK hynix PC711（`1C5C-174A`）+ WD SN770（`15B7-5017`） |
| 触摸板 | I2C HID `MSFT0001` |
| USB 控制器 | XHCI `8086-51ED`、TXHC `8086-461E`、USB4 `8086-463E` |

## 引导配置

| 项目 | 值 |
|---|---|
| OpenCore | `REL-108-2026-09-27`（官方 `1.0.8-RELEASE` 正式构建，`ocvalidate` 零报错） |
| SMBIOS | `MacBookPro16,2` |
| ACPI | 7 张启用 SSDT（EC / USBX / SBUS / MCHC / PLUG-ALT / RTCAWAC / XOSI；未启用的 GPI0 / USB-Reset / GPRW 已移至 `EFI/no-use/ACPI/`） |
| 驱动 | `HfsPlus.efi`、`OpenRuntime.efi`、`OpenCanopy.efi`、`ResetNvramEntry.efi` |
| 启用 kext | 25 个 kext 包 / 28 条 `Kernel/Add` 启用项（新增 `UTBMap.kext`、`MouseNoWake.kext`；仅保留 `DebugEnhancer.kext` 停用备查；已移出 `SMCSuperIO`、`NMKbdBacklight`、`WhateverGreen`、`SMCLightSensor`、`UTBDefault`、`IntelBTPatcher`、`AirportItlwm_NativeSequoia` 至 `EFI/no-use/Kexts/`） |
| 图形策略 | `ResizeAppleGpuBars=0`、`ResizeGpuBars=-1`（与 ReBAR 关闭一致） |

## 无线方案（这套 EFI 的重点）

Intel AX211 在 macOS 下没有原生支持，这里用的是三层组合：

| 组件 | 版本 | 作用 |
|---|---|---|
| `ForbiddenItlwm.kext` | 0.8.0-alpha.2 | Intel Wi-Fi 驱动，**面向 AWDL / AirDrop**（自建版 `0095a0be...`：含 `-itlawdliranyband` 跨频段补丁、`iwx_init` `300ms` 重试退避与 `InitRecovery` 有界延迟恢复，并启用 `-itlwmnowpa3`） |
| `BTLEAdvFixup.kext` | 0.9.15 | BLE 广播修复（配合 `-btleadv`） |
| `IntelBluetoothFirmware.kext` | 2.3.0 | 上传 Intel 蓝牙固件 |
| `BlueToolFixup.kext` | 2.7.3 | Monterey+ 的蓝牙开关修复 |

`IntelBTPatcher.kext`、`AirportItlwm_NativeSequoia.kext` 已移至 `EFI/no-use/Kexts/`，`itlwm.kext` 已从本仓库移除——上游明确要求 **`itlwm` 与 `AirportItlwm` 不可同时启用**。

## 实测状态与未完成项

已验证通过项：

- **USB 端口映射已完成**：启用 `UTBMap.kext`（`8086-51ED` 12 口 + `8086-461E` 2 口共 14 口，蓝牙 `HS10` 标记为 `Built-In=Yes`）。
- **S3 睡眠与键鼠唤醒已实测通过**：关闭 `PowerTimeoutKernelPanic`、为 `XHCI` 注入 `acpi-wake-type=<01>`，并新增无二进制 `MouseNoWake.kext` 屏蔽 2.4G 鼠标接收器唤醒（仅保留键盘 1.6s 秒醒；如需彻底屏蔽所有 USB 唤醒可启用附带的 `SSDT-GPRW.aml` + `GPRW→XPRW` 补丁）；醒后 Wi-Fi / 蓝牙 / 内屏正常。
- **AirDrop 已打通**：`ForbiddenItlwm 0.8.0` 启用 `-itlawdliranyband` 与 `-itlwmnowpa3` 后可在路由器自动 36/160MHz 下解锁 149/80MHz AWDL 并传通文件；配合千兆有线 `en1` 首选服务（Multipath QUIC），Mac→iPhone 实测 `19~32 MB/s`，iPhone→Mac `7.7~13.4 MB/s`。
- **独显加速、内屏高刷 HiDPI 与 12 位调光**：配合 NullMoth 3.4.1（Metal 3 + VideoToolbox H.264/HEVC/VP9/AV1 四大编码硬解全通）、`nvfbhidpi=1` 与系统侧 EDID/Display Override 可原生启用经典 5 档分辨率（`2560×1600` / `2048×1280` / `1680×1050` / `1440×900` / `1280×800`，与 `igpu-xe` 核显完全对齐，主力 `2048×1280 2x HiDPI`）× `60 / 90 / 120 / 165Hz` 四档刷新率；对应文件已归档至 `extras/display-override/DisplayVendorID-9e5/DisplayProductID-a1f` 与 `extras/edid-override/09E5-0A1F.bin`。BOE0A1F 面板 eDP 调光需配合系统侧 12 位 DPCD 补丁消除 16 次回绕锯齿。
- **独显直连深度精简与系统信息补全**：已验证移出 `WhateverGreen.kext`（配删 `gfxrst=4`）、`SMCSuperIO.kext`、`NMKbdBacklight.kext` 及混合模式 `boot-args`（`nvfbigpu/nmhybrid20/nvrtd3`）；已为 12 个核心 PCIe 硬件补齐 `DeviceProperties` 展示元数据（「系统信息 → PCI」完整显示）；内置 `OC-EFI` 直启稳定。
- **苹果生态实测通过**：iCloud 同步、AirDrop 双向传输、通用剪贴板、接力（Handoff）、隔空播放到 Mac（AirPlay Receiver）、定位服务均已实测可用。

仍未完成项：

- **部分笔记本电源类 ACPI 未纳入**：未含 `SSDT-BAT`、`SSDT-LID`、`SSDT-SLPB`、`SSDT-SleepHook`、`SSDT-WakeScreen`、`SSDT-FixShutdown`、`SSDT-ALS0`、`SSDT-NBCI`。
- **未包含 `VoodooPS2Controller`**：本机内置键盘为 USB 接口（`ITE 8910`），其它机型如为 PS/2 键盘需自行补充。
- **AirDrop 跨频共存速率优化**尚未定案（BIOS 混合模式纯核显与双卡共存已分别移至 [`igpu-xe`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/igpu-xe) 与 [`dual-gpu`](https://github.com/hysonli1/Y9000P-2022-OpenCore-3060/tree/dual-gpu) 分支独立维护）。

## 使用前必读

1. **先备份你自己的可启动 EFI**，并且**用独立 U 盘测试**，不要直接写内置盘。
2. 用 GenSMBIOS 生成自己的三码填入 `PlatformInfo → Generic`。
3. 按 NullMoth 官方流程安装对应版本的 NVIDIA 驱动；EFI 不能替代这些组件。
4. 若你的机器与本机配置不同（尤其显卡型号、无线网卡、内屏连线方式），**不要直接套用**——ACPI 热补丁与背光表都和本机固件强相关。

## 目录结构

```text
EFI/
  BOOT/BOOTx64.efi
  OC/
    config.plist    已清空机器标识，需自行填写
    OpenCore.efi
    ACPI/  Drivers/  Kexts/  Resources/  Tools/
  no-use/
    ACPI/  Kexts/   未启用或已精简的归档文件（OpenCore 不加载）
extras/
  display-override/DisplayVendorID-9e5/DisplayProductID-a1f   # 精简经典 5 档 HiDPI 表（与 igpu-xe 对齐）
  edid-override/09E5-0A1F.bin                                 # 60/90/120/165Hz 四档 EDID（保留原 HDR 块）
```

安装配套的显示覆盖文件：

```bash
sudo install -d -m 755 -o root -g wheel /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5 /Library/NullMoth/edid-override
sudo install -m 644 -o root -g wheel extras/display-override/DisplayVendorID-9e5/DisplayProductID-a1f /Library/Displays/Contents/Resources/Overrides/DisplayVendorID-9e5/DisplayProductID-a1f
sudo install -m 644 -o root -g wheel extras/edid-override/09E5-0A1F.bin /Library/NullMoth/edid-override/09E5-0A1F.bin
```

## 第三方组件

本仓库打包了社区的第三方 kext 与 OpenCore 组件，它们**各自遵循原有许可**，本仓库不对其重新授权：

- OpenCore / OpenCanopy / OpenRuntime / HfsPlus：Acidanthera（BSD-3-Clause）
- Lilu / VirtualSMC / AppleALC / WhateverGreen / RestrictEvents / DebugEnhancer：Acidanthera（BSD-3-Clause）
- IntelBluetoothFirmware / IntelBTPatcher：OpenIntelWireless（GPL-2.0）
- BlueToolFixup：Acidanthera/BrcmPatchRAM（BSD-3-Clause）
- VoodooI2C / VoodooI2CHID：VoodooI2C 项目（GPL-2.0）
- YogaSMC：zhen-zen（GPL-2.0）
- USBToolBox / UTBDefault / UTBMap.kext：USBToolBox（GPL-3.0）
- `MouseNoWake.kext`：纯 plist 无二进制，调用系统 `AppleUSBHostMergeProperties`
- CpuTscSync / CpuTopologyRebuild / NVMeFix / BrightnessKeys / AppleALC 等：原作者
- `ForbiddenItlwm.kext`、`BTLEAdvFixup.kext`、`NMHDA.kext`、`NMKbdBacklight.kext`、`PC711Probe.kext`：本机自用构建，来源见提交历史

使用前请自行确认各组件许可是否满足你的分发场景。

## 免责

这是**个人机器的工作备份**，不是通用模板。照搬导致的数据丢失、系统损坏或硬件风险由使用者自负。macOS 的最终用户许可协议请自行阅读并遵守。
