# Y9000P 2022 · OpenCore EFI (RTX 3060)

联想拯救者 Y9000P 2022 的个人 OpenCore EFI 备份：**i7-12700H + RTX 3060 Laptop**。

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
| OpenCore | `DBG-109-2026-10-21`（调试构建） |
| SMBIOS | `MacBookPro16,2` |
| ACPI | 9 张 SSDT（EC / USBX / SBUS / MCHC / PLUG-ALT / RTCAWAC / GPI0 / USB-Reset / XOSI） |
| 驱动 | `HfsPlus.efi`、`OpenRuntime.efi`、`OpenCanopy.efi`、`ResetNvramEntry.efi` |
| 启用 kext | 31 个 |
| 图形策略 | `ResizeAppleGpuBars=0`、`ResizeGpuBars=-1`（与 ReBAR 关闭一致） |

## 无线方案（这套 EFI 的重点）

Intel AX211 在 macOS 下没有原生支持，这里用的是三层组合：

| 组件 | 版本 | 作用 |
|---|---|---|
| `ForbiddenItlwm.kext` | 0.7.0 | Intel Wi-Fi 驱动，**面向 AWDL / AirDrop** |
| `BTLEAdvFixup.kext` | 0.9.9 | BLE 广播修复 |
| `IntelBluetoothFirmware.kext` | 2.5.0 | 上传 Intel 蓝牙固件 |
| `IntelBTPatcher.kext` | 2.5.0 | 修补 `bluetoothd` 的 LE 扫描问题 |
| `BlueToolFixup.kext` | 2.7.3 | Monterey+ 的蓝牙开关修复 |

`itlwm.kext` 与 `AirportItlwm.kext` 已从本仓库移除或停用——上游明确要求 **`itlwm` 与 `AirportItlwm` 不可同时启用**。

## 已知未完成项

这份 EFI 能引导进系统，但**不是全功能状态**。以下按当前配置如实列出：

- **USB 端口映射是空模板。** `UTBDefault.kext` 里没有任何端口定义（只有一条 `IOPCIClassMatch`）。蓝牙在 macOS 下是 USB 设备，端口映射缺失会影响蓝牙枚举与睡眠唤醒。需要用 [USBToolBox](https://github.com/USBToolBox/tool) 按本机实际端口生成 `UTBMap.kext`。
- **笔记本电源类 ACPI 未纳入。** 缺 `SSDT-GPRW`、`SSDT-BAT`、`SSDT-LID`、`SSDT-SLPB`、`SSDT-SleepHook`、`SSDT-WakeScreen`、`SSDT-FixShutdown`、`SSDT-ALS0`、`SSDT-NBCI`。影响电池读数、合盖行为、睡眠唤醒、关机与自动亮度。
- **未包含 `VoodooPS2Controller`。** 若内置键盘在本机上不可用，需要补这个 kext。
- **睡眠 / 唤醒、AirDrop、接力未逐项验证。**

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
```

## 第三方组件

本仓库打包了社区的第三方 kext 与 OpenCore 组件，它们**各自遵循原有许可**，本仓库不对其重新授权：

- OpenCore / OpenCanopy / OpenRuntime / HfsPlus：Acidanthera（BSD-3-Clause）
- Lilu / VirtualSMC / AppleALC / WhateverGreen / RestrictEvents / DebugEnhancer：Acidanthera（BSD-3-Clause）
- IntelBluetoothFirmware / IntelBTPatcher：OpenIntelWireless（GPL-2.0）
- BlueToolFixup：Acidanthera/BrcmPatchRAM（BSD-3-Clause）
- VoodooI2C / VoodooI2CHID：VoodooI2C 项目（GPL-2.0）
- YogaSMC：zhen-zen（GPL-2.0）
- USBToolBox / UTBDefault：USBToolBox（GPL-3.0）
- CpuTscSync / CpuTopologyRebuild / NVMeFix / BrightnessKeys / AppleALC 等：原作者
- `ForbiddenItlwm.kext`、`BTLEAdvFixup.kext`、`NMHDA.kext`、`NMKbdBacklight.kext`、`PC711Probe.kext`：本机自用构建，来源见提交历史

使用前请自行确认各组件许可是否满足你的分发场景。

## 免责

这是**个人机器的工作备份**，不是通用模板。照搬导致的数据丢失、系统损坏或硬件风险由使用者自负。macOS 的最终用户许可协议请自行阅读并遵守。
