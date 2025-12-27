# Dell Vostro 5490 黑苹果完整配置教程

> 从零开始配置，包含所有底层设置和十六进制值

---

## 第一部分：准备工作

### 1.1 下载必备工具
- [OpenCorePkg](https://github.com/acidanthera/OpenCorePkg/releases) - 引导程序
- [ProperTree](https://github.com/corpnewt/ProperTree) - plist 编辑器
- [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) - 生成序列号
- [SSDTTime](https://github.com/corpnewt/SSDTTime) - 生成 SSDT
- [Hackintool](https://github.com/benbaker76/Hackintool) - USB 映射

### 1.2 下载 Kexts
从 GitHub 下载最新版本：

| Kext | 来源 |
|------|------|
| Lilu | acidanthera/Lilu |
| VirtualSMC | acidanthera/VirtualSMC |
| WhateverGreen | acidanthera/WhateverGreen |
| AppleALC | acidanthera/AppleALC |
| VoodooPS2Controller | acidanthera/VoodooPS2 |
| VoodooI2C + VoodooI2CHID | VoodooI2C/VoodooI2C |
| itlwm / AirportItlwm | OpenIntelWireless/itlwm |
| IntelBluetoothFirmware | OpenIntelWireless/IntelBluetoothFirmware |
| BlueToolFixup | acidanthera/BrcmPatchRAM |
| RealtekRTL8111 | Mieze/RTL8111_driver_for_OS_X |
| NVMeFix | acidanthera/NVMeFix |
| ECEnabler | 1Revenger1/ECEnabler |
| CPUFriend | acidanthera/CPUFriend |

---

## 第二部分：ACPI 配置

### 2.1 使用 SSDTTime 生成
运行 SSDTTime，选择以下选项：
1. PluginType (生成 SSDT-PLUG)
2. FakeEC (生成 SSDT-EC)
3. AWAC (生成 SSDT-AWAC)
4. HPET (生成 SSDT-HPET)

### 2.2 手动创建 SSDT

#### SSDT-PNLF.aml (背光)
使用预编译版本：https://github.com/acidanthera/WhateverGreen/blob/master/Manual/SSDT-PNLF.dsl

#### SSDT-GPRW.aml (睡眠修复)
```asl
DefinitionBlock ("", "SSDT", 2, "DRTNIA", "GPRW", 0)
{
    External (XPRW, MethodObj)
    Method (GPRW, 2)
    {
        If (_OSI ("Darwin"))
        {
            If ((0x6D == Arg0)) { Return (Package () { 0x6D, 0x00 }) }
            If ((0x0D == Arg0)) { Return (Package () { 0x0D, 0x00 }) }
        }
        Return (XPRW (Arg0, Arg1))
    }
}
```

#### SSDT-XOSI.aml
```asl
DefinitionBlock ("", "SSDT", 2, "DRTNIA", "XOSI", 0)
{
    Method (XOSI, 1)
    {
        If (_OSI ("Darwin"))
        {
            If (Arg0 == "Windows 2015") { Return (0xFFFFFFFF) }
            If (Arg0 == "Windows 2018") { Return (0xFFFFFFFF) }
        }
        Return (0)
    }
}
```

### 2.3 ACPI Patches (config.plist)
```
GPRW to XPRW:
  Find: 47505257 02
  Replace: 58505257 02
  
_OSI to XOSI:
  Find: 5F4F5349
  Replace: 584F5349

PNLF to XNLF:
  Find: 504E4C46
  Replace: 584E4C46
```

### 2.4 ACPI 深度解析 📖

#### 什么是 ACPI？

ACPI（Advanced Configuration and Power Interface）是操作系统与硬件之间的关键接口层。macOS 通过 ACPI 表获取硬件信息并进行电源管理。由于黑苹果使用非苹果硬件，需要通过 **SSDT 补丁** 和 **热补丁** 来让硬件被正确识别。

#### SSDT 文件功能详解

| SSDT 文件 | 来源 | 功能 | 重要性 |
|-----------|------|------|--------|
| SSDT-PLUG | SSDTTime | 启用 CPU XCPM 原生电源管理 | ⭐⭐⭐ |
| SSDT-EC | SSDTTime | 创建假 EC 设备 (macOS Catalina+ 必需) | ⭐⭐⭐ |
| SSDT-AWAC | SSDTTime | 禁用 AWAC 时钟，启用传统 RTC | ⭐⭐ |
| SSDT-HPET | SSDTTime | 修复 IRQ 冲突 | ⭐⭐ |
| SSDT-PNLF | 手动 | 笔记本屏幕亮度调节 | ⭐⭐⭐ |
| SSDT-GPRW | 手动 | 修复"即开即醒"睡眠问题 | ⭐⭐⭐ |
| SSDT-XOSI | 手动 | OS 模拟，激活 Windows 专属功能 | ⭐⭐ |

#### SSDT-GPRW 工作原理

```
GPRW 方法拦截以下唤醒事件：
├── 0x6D → USB 设备唤醒 → 阻止
├── 0x0D → 电源键唤醒 → 阻止  
└── 其他 → 正常返回给 XPRW
```

> **作用**：防止 USB 设备或电源事件导致睡眠后立即被唤醒

#### SSDT-XOSI 工作原理

```
当 BIOS 询问操作系统版本时：
├── 如果是 macOS (_OSI("Darwin"))
│   └── 返回 "Windows 2015/2018" → 激活 Windows 专属功能
└── 其他系统 → 正常返回
```

> **作用**：让 BIOS 认为运行的是 Windows，从而启用触控板 I2C 模式等功能

#### 热补丁机制（ACPI Rename）

热补丁在内存中动态修改 DSDT/SSDT，无需提取和修改原始表：

| 原方法 | ASCII | Hex | 替换为 | Hex | 说明 |
|--------|-------|-----|--------|-----|------|
| GPRW | GPRW | `47 50 52 57` | XPRW | `58 50 52 57` | G→X |
| _OSI | _OSI | `5F 4F 53 49` | XOSI | `58 4F 53 49` | _→X |
| PNLF | PNLF | `50 4E 4C 46` | XNLF | `58 4E 4C 46` | P→X |

> 💡 **原理**：将方法名首字母改为 `X`（ASCII 0x58），原方法被"禁用"，然后由 SSDT 中的同名新方法接管

#### RTC Wake Scheduling 内核补丁 ⚠️

这是 **解决睡眠掉电** 的关键补丁！

```
问题: macOS 会设置 RTC 唤醒计划
      │
      ├── 导致 DarkWake (后台唤醒)
      ├── 导致意外唤醒
      └── 导致待机电量消耗
      
解决: 禁用 AppleRTC 的 setupDateTimeAlarm 方法
```

位置：`Kernel → Patch`
```
Base: __ZN8AppleRTC18setupDateTimeAlarmEPK11RTCDateTime
Identifier: com.apple.driver.AppleRTC
```

#### ACPI 文件总览

```
EFI/OC/ACPI/
├── SSDT-PLUG.aml   ← CPU 电源管理 (XCPM)
├── SSDT-EC.aml     ← 假 EC 设备
├── SSDT-AWAC.aml   ← RTC 时钟修复
├── SSDT-HPET.aml   ← IRQ 修复
├── SSDT-PNLF.aml   ← 背光控制
├── SSDT-GPRW.aml   ← 睡眠修复
└── SSDT-XOSI.aml   ← OS 模拟
```

---

## 第三部分：config.plist 详细配置

### 3.1 DeviceProperties

#### 显卡 (iGPU) - PciRoot(0x0)/Pci(0x2,0x0)

| 键 | 类型 | 值 (十六进制) | 说明 |
|---|------|--------------|------|
| AAPL,ig-platform-id | Data | `0900A53E` | Comet Lake 笔记本 |
| device-id | Data | `A53E0000` | 欺骗为支持的设备 |
| framebuffer-patch-enable | Data | `01000000` | 启用补丁 |
| framebuffer-stolenmem | Data | `00003001` | 19MB Stolen |
| framebuffer-fbmem | Data | `00009000` | 9MB VRAM |
| framebuffer-unifiedmem | Data | `00000080` | 2GB VRAM |
| framebuffer-con1-enable | Data | `01000000` | 启用 con1 |
| framebuffer-con1-type | Data | `00080000` | HDMI |
| framebuffer-con1-busid | Data | `01000000` | Bus ID |
| enable-backlight-registers-alternative-fix | Data | `01000000` | 背光修复 |
| force-online | Data | `01000000` | 强制在线 |
| hda-gfx | String | onboard-1 | HDMI 音频 |

#### 声卡 - PciRoot(0x0)/Pci(0x1F,0x3)

| 键 | 类型 | 值 | 说明 |
|---|------|---|------|
| layout-id | Number | 11 | ALC236 布局 |
| alctsel | Data | `01000000` | 自动切换 |

### 3.2 Kernel -> Quirks

| 选项 | 值 | 说明 |
|------|---|------|
| AppleCpuPmCfgLock | true | 绕过 CFG Lock |
| AppleXcpmCfgLock | true | 绕过 XCPM CFG Lock |
| DisableIoMapper | true | 禁用 VT-d |
| LapicKernelPanic | false | |
| PanicNoKextDump | true | |
| PowerTimeoutKernelPanic | true | |
| XhciPortLimit | false | 使用 USBMap 后关闭 |

### 3.3 Kernel -> Patch (RTC 唤醒修复) ⚠️关键

```
Arch: Any
Base: __ZN8AppleRTC18setupDateTimeAlarmEPK11RTCDateTime
Comment: Disable RTC wake scheduling
Count: 1
Enabled: true
Find: <空>
Identifier: com.apple.driver.AppleRTC
MinKernel: 19.0.0
Replace: <需要使用正确的补丁数据>
Skip: 0
```

> 这是解决睡眠掉电的关键补丁！

### 3.4 Misc -> Boot

| 选项 | 值 |
|------|---|
| HideAuxiliary | true |
| PickerMode | External |
| PollAppleHotKeys | true |
| ShowPicker | true |
| Timeout | 5 |

### 3.5 Misc -> Security

| 选项 | 值 | 说明 |
|------|---|------|
| AllowSetDefault | true | |
| ScanPolicy | 0 | 扫描所有设备 |
| SecureBootModel | Disabled | Intel WiFi 必须 |
| Vault | Optional | |

### 3.6 NVRAM -> 7C436110-AB2A-4BBB-A880-FE41995C9F82

| 键 | 值 | 说明 |
|---|---|------|
| boot-args | `nvmefix-mode=1 ipc_control_port_options=0 amfi=0x80` | |
| csr-active-config | `00380000` | SIP 部分禁用 |
| prev-lang:kbd | `en:0` 或留空 | 语言 |

### 3.7 PlatformInfo -> Generic

使用 GenSMBIOS 生成：

| 键 | 说明 |
|---|------|
| SystemProductName | MacBookPro16,2 |
| SystemSerialNumber | 生成的序列号 |
| MLB | 生成的主板序列号 |
| SystemUUID | 生成的 UUID |
| ROM | 网卡 MAC 地址 (6 字节) |

---

## 第四部分：Kext 加载顺序

必须按此顺序在 config.plist 中排列：

```
1.  Lilu.kext
2.  VirtualSMC.kext
3.  SMCBatteryManager.kext
4.  SMCDellSensors.kext
5.  ECEnabler.kext
6.  CPUFriend.kext
7.  CPUFriendDataProvider.kext
8.  WhateverGreen.kext
9.  AppleALC.kext
10. VoodooPS2Controller.kext
11. VoodooI2C.kext
12. VoodooI2CHID.kext
13. IO80211FamilyLegacy.kext
14. IOSkywalkFamily.kext
15. AirportItlwm.kext
16. IntelBluetoothFirmware.kext
17. BlueToolFixup.kext
18. AMFIPass.kext
19. RealtekRTL8111.kext
20. NVMeFix.kext
21. USBMap.kext
```

---

## 第五部分：USB 映射

### 5.1 使用 Hackintool
1. 插入 USB 2.0 设备到每个端口
2. 插入 USB 3.0 设备到每个端口
3. 导出 USBMap.kext

### 5.2 端口类型
- USB 2.0: Type 0
- USB 3.0: Type 3
- Type-C: Type 9
- Internal: Type 255 (蓝牙/摄像头)

---

## 第六部分：CPUFriendDataProvider 生成

```bash
# 使用 CPUFriendFriend 或手动生成
# 推荐设置:
# - LFM (最低频率): 400 MHz
# - EPP (能效偏好): 0x80 (平衡)
```

---

## 第七部分：睡眠优化

安装后运行 power_save.sh：

```bash
#!/bin/bash
sudo pmset -a hibernatemode 0
sudo pmset -a standby 0
sudo pmset -a autopoweroff 0
sudo pmset -a powernap 0
sudo pmset -a tcpkeepalive 0
sudo pmset -a proximitywake 0
sudo pmset -a ttyskeepawake 0
sudo pmset -a womp 0
sudo pmset -a acwake 0
sudo pmset -a networkoversleep 0
sudo pmset schedule cancelall
sudo rm -f /var/vm/sleepimage
sudo pmset -a hibernatefile /dev/null
```

---

## 第八部分：完整验证方法

### 8.1 系统基础验证

```bash
# 查看系统版本
sw_vers

# 查看 SMBIOS
ioreg -l | grep -m1 "product-name" | awk -F'"' '{print $4}'

# 预期: MacBookPro16,2
```

---

### 8.2 CPU 验证

```bash
# 查看 CPU 型号
sysctl -n machdep.cpu.brand_string

# 验证 XCPM 电源管理
ioreg -l | grep "plugin-type"
# 预期: "plugin-type" = 1

# 查看 P-States 变频档位
ioreg -l | grep "CPUPStates" | grep -oE "Frequency\"=[0-9]+" | wc -l
# 预期: 30+ 档

# 查看变频范围
echo "最高: $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | head -1 | cut -d= -f2) MHz"
echo "最低: $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | tail -1 | cut -d= -f2) MHz"
# 预期: 400MHz ~ 4200MHz

# 验证 CPUFriend 加载
kextstat | grep -i cpufriend
# 预期: 显示 CPUFriend kext
```

---

### 8.3 显卡 (iGPU) 验证

```bash
# 查看显卡信息
system_profiler SPDisplaysDataType | grep -E "Chipset|VRAM|Device ID"
# 预期:
#   Chipset Model: Intel UHD Graphics (Comet Lake)
#   VRAM: 2048 MB
#   Device ID: 0x3ea5

# 验证背光控制
ioreg -l | grep -i AppleBacklightDisplay
# 预期: 有输出表示正常
```

---

### 8.4 硬件加速验证 ⭐重要

#### Metal 支持
```bash
# 查看 Metal 版本
system_profiler SPDisplaysDataType | grep Metal
# 预期: Metal Support: Metal 3
```

#### GVA 硬件解码
```bash
# 查看 GVA Codec
ioreg -l | grep IOGVACodec
# 预期: "IOGVACodec" = "Gen95"
```

#### H.264 硬解码
```bash
ioreg -l | grep "IOGVAH264Decode"
# 预期: 有输出
```

#### HEVC/H.265 硬解码
```bash
ioreg -l | grep "IOGVAHEVCDecode"
# 预期: "IOGVAHEVCDecode" = "2" 或更高
```

#### H.264 硬编码 (QuickSync)
```bash
ioreg -l | grep "IOGVAH264Encode"
# 预期: 显示 VTRating
```

#### HEVC 硬编码
```bash
ioreg -l | grep "IOGVAHEVCEncode"
# 预期: 有输出
```

#### VideoToolbox 完整测试
```bash
# 安装 Homebrew (如未安装)
# /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 安装 ffmpeg
brew install ffmpeg

# 测试 H.264 硬解码
ffmpeg -hwaccel videotoolbox -i test.mp4 -f null - 2>&1 | grep "hwaccel"

# 测试 H.264 硬编码
ffmpeg -i test.mp4 -c:v h264_videotoolbox -b:v 5M output.mp4

# 测试 HEVC 硬编码
ffmpeg -i test.mp4 -c:v hevc_videotoolbox -b:v 5M output_hevc.mp4
```

#### 使用 VideoProc 验证 (GUI)
1. 下载 VideoProc Vlogger (免费)
2. 导入视频
3. 查看是否显示 "Hardware Acceleration: Enabled"

---

### 8.5 声卡验证

```bash
# 查看声卡设备
system_profiler SPAudioDataType | grep -E "Device|Output|Input"

# 验证 AppleALC 加载
kextstat | grep -i AppleALC

# 测试扬声器
afplay /System/Library/Sounds/Ping.aiff

# 测试麦克风
# 打开 QuickTime Player -> 文件 -> 新建音频录制
```

---

### 8.6 WiFi 验证

```bash
# 查看 WiFi 状态
system_profiler SPAirPortDataType | grep -E "Card Type|Status|PHY Mode|Channel"
# 预期:
#   Status: Connected
#   PHY Mode: 802.11ac 或 ax
#   Channel: 5GHz

# 验证 itlwm 加载
kextstat | grep -i itlwm

# 测试速度
networkQuality
```

---

### 8.7 蓝牙验证

```bash
# 查看蓝牙状态
system_profiler SPBluetoothDataType | grep -E "State|Chipset|Firmware"
# 预期: State: On

# 验证固件加载
kextstat | grep -i IntelBluetooth

# 测试 AirDrop
# 打开 Finder -> AirDrop -> 查看是否发现设备
```

---

### 8.8 存储验证

```bash
# 查看 NVMe 信息
system_profiler SPNVMeDataType | grep -E "Model|TRIM|Link"
# 预期: TRIM Support: Yes

# 验证 NVMeFix
kextstat | grep -i NVMeFix

# 测试读写速度 (使用 Blackmagic Disk Speed Test)
```

---

### 8.9 USB 验证

```bash
# 查看 USB 设备
system_profiler SPUSBDataType

# 验证 USBMap 加载
kextstat | grep -i USBMap

# 测试: 插入 USB 设备到每个端口，确认识别
```

---

### 8.10 输入设备验证

```bash
# 验证键盘驱动
kextstat | grep -i VoodooPS2
# 预期: VoodooPS2Controller

# 验证触控板驱动
kextstat | grep -i VoodooI2C
# 预期: VoodooI2C, VoodooI2CHID

# 测试手势
# 系统偏好设置 -> 触控板 -> 测试所有手势
```

---

### 8.11 电池验证

```bash
# 查看电池信息
ioreg -rn AppleSmartBattery | grep -E "MaxCapacity|DesignCapacity|CycleCount|Temperature"

# 计算健康度
echo "scale=1; $(ioreg -rn AppleSmartBattery | grep MaxCapacity | awk '{print $3}') * 100 / $(ioreg -rn AppleSmartBattery | grep DesignCapacity | head -1 | awk '{print $3}')" | bc
# 输出百分比

# 验证 ECEnabler
kextstat | grep -i ECEnabler

# 验证 SMCBatteryManager
kextstat | grep -i SMCBattery
```

---

### 8.12 睡眠验证

```bash
# 查看睡眠配置
pmset -g custom | grep -E "hibernatemode|standby|powernap"
# 预期:
#   hibernatemode 0
#   standby 0
#   powernap 0

# 查看计划唤醒任务
pmset -g sched
# 预期: 无任务

# 测试睡眠
sudo pmset sleepnow

# 睡眠后查看唤醒日志
pmset -g log | grep -E "Wake|DarkWake" | tail -10
```

---

### 8.13 传感器验证

```bash
# 验证 SMCDellSensors
kextstat | grep -i SMCDellSensors

# 查看温度 (需要 iStats 或 iStatMenus)
# brew install iStats
# istats
```

---

### 8.14 摄像头验证

```bash
# 查看摄像头
system_profiler SPCameraDataType | grep -E "Model|Unique"
# 预期: UVC Camera

# 测试
# 打开 FaceTime 或 Photo Booth
```

---

### 8.15 iServices 验证

```bash
# 检查 Apple ID
defaults read MobileMeAccounts 2>/dev/null | grep AccountID

# 测试:
# 1. 打开 App Store -> 登录
# 2. 打开 iMessage -> 发送消息
# 3. 打开 FaceTime -> 拨打电话
```

---

### 8.16 一键验证脚本

将以下内容保存为 `verify_hackintosh.sh`:

```bash
#!/bin/bash
echo "=========================================="
echo "  Dell Vostro 5490 黑苹果验证脚本"
echo "=========================================="

echo ""
echo "【系统】"
sw_vers | head -3

echo ""
echo "【CPU】"
sysctl -n machdep.cpu.brand_string
echo "XCPM: $(ioreg -l | grep -q 'plugin-type.*1' && echo '✅' || echo '❌')"
echo "P-States: $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | wc -l | tr -d ' ') 档"

echo ""
echo "【显卡】"
system_profiler SPDisplaysDataType 2>/dev/null | grep -E "Chipset|VRAM|Metal" | head -3

echo ""
echo "【硬件加速】"
echo "GVA: $(ioreg -l | grep IOGVACodec | awk -F'\"' '{print $4}')"
echo "HEVC Decode: $(ioreg -l | grep -q IOGVAHEVCDecode && echo '✅' || echo '❌')"
echo "H264 Encode: $(ioreg -l | grep -q IOGVAH264Encode && echo '✅' || echo '❌')"

echo ""
echo "【声卡】"
echo "AppleALC: $(kextstat 2>/dev/null | grep -q AppleALC && echo '✅' || echo '❌')"

echo ""
echo "【网络】"
echo "WiFi: $(system_profiler SPAirPortDataType 2>/dev/null | grep -q 'Status: Connected' && echo '✅ 已连接' || echo '❌')"
echo "蓝牙: $(system_profiler SPBluetoothDataType 2>/dev/null | grep -q 'State: On' && echo '✅' || echo '❌')"

echo ""
echo "【睡眠】"
echo "hibernatemode: $(pmset -g | grep hibernatemode | awk '{print $2}')"
echo "powernap: $(pmset -g | grep powernap | awk '{print $2}')"

echo ""
echo "【电池】"
ioreg -rn AppleSmartBattery 2>/dev/null | grep -E "CycleCount|MaxCapacity" | head -2

echo ""
echo "=========================================="
```

使用方法:
```bash
chmod +x verify_hackintosh.sh
./verify_hackintosh.sh
```

---

## 附录：常见问题

### 即开即醒
启用 SSDT-GPRW + GPRW to XPRW 补丁

### 睡眠掉电严重
1. 启用 RTC wake scheduling 内核补丁
2. 运行 power_save.sh
3. 关闭无线鼠标

### 无声音
检查 layout-id，尝试：11, 13, 15, 36

### WiFi 无法连接
确保加载顺序：IO80211FamilyLegacy -> IOSkywalkFamily -> AirportItlwm

---

*指南版本: 2.0 | 适用: macOS Ventura ~ Tahoe*
