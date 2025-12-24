# Hackintosh Scripts

> 🍎 Dell Vostro 5490 黑苹果优化工具集

本仓库包含一组专为 **Dell Vostro 5490 黑苹果** 设计的优化与修复脚本，涵盖电源管理、显示护眼、音频修复、WiFi 补丁等功能模块。

## 📋 脚本列表

| 脚本 | 功能描述 |
|------|----------|
| [power_save.sh](#power_savesh) | 电源管理优化，修复睡眠问题 |
| [display_eyecare.sh](#display_eyecaresh) | 显示器检测与护眼优化 |
| [edid_extractor.sh](#edid_extractorsh) | EDID 提取，解决显示器兼容问题 |
| [fix_combojack.sh](#fix_combojacksh) | ComboJack 安装，修复 3.5mm 耳麦切换 |
| [pacth_wifi.sh](#pacth_wifish) | Intel WiFi 补丁注入工具 |

---

## 🔋 power_save.sh

**Dell Vostro 5490 黑苹果电源优化脚本 (v4.0)**

### 功能

- ✅ 强制 S3 纯内存睡眠 (`hibernatemode 0`)，修复死机/重启问题
- ✅ 禁用深度休眠写盘，保护 SSD 寿命
- ✅ 封杀所有隐形唤醒源 (RTC、网络、邻近设备等)
- ✅ 电池/接电模式差异化配置

### 使用方法

```bash
chmod +x power_save.sh
./power_save.sh
```

### 配置效果

| 模式 | 屏幕关闭 | 系统睡眠 |
|------|---------|---------|
| 电池 | 2 分钟 | 5 分钟 |
| 接电 | 10 分钟 | 20 分钟 |

---

## 🖥️ display_eyecare.sh

**黑苹果显示体验与护眼优化脚本 (v1.0)**

### 功能

- 🔍 显示硬件链条探测 (GPU → 接口 → 显示器 → 色彩空间)
- 🎨 软件-硬件匹配度审计 (分辨率/缩放/驱动补丁)
- ⚙️ 针对性参数调优 (根据硬件 ID 自动适配)
- 🛠️ 显示器一致性修复 (EDID/ICC 同步)
- 💡 护眼最佳实践建议

### 使用方法

```bash
chmod +x display_eyecare.sh
./display_eyecare.sh
```

### 检测项目

- GPU 加速状态 (QE/CI)
- Metal 版本与支持
- HiDPI 状态
- 色彩空间 (RGB/YCbCr)
- 刷新率与色彩深度
- EDID 注入状态
- 常见黑苹果显示问题诊断

---

## 📺 edid_extractor.sh

**黑苹果 EDID 提取与生成工具**

### 功能

提取当前连接显示器的 EDID 数据，生成 OpenCore 注入参数，用于解决：

- HDMI 启动黑屏
- 紫屏/偏色问题
- 分辨率识别错误

### 使用方法

```bash
chmod +x edid_extractor.sh
./edid_extractor.sh
```

### 输出示例

```
💉 OpenCore 注入参数:
  • 键 (Key):   AAPL00,override-no-connect
  • 类型 (Type): Data
  • 值 (Value): <EDID_HEX_DATA>
```

---

## 🎧 fix_combojack.sh

**Dell Vostro 5490 ComboJack 自动化安装脚本**

### 功能

自动安装 ComboJack，解决 3.5mm 耳麦接口检测问题：

- 插入耳麦时自动弹出选择框 (Headphones / Headset)
- 支持外置麦克风输入

### 使用方法

```bash
chmod +x fix_combojack.sh
sudo ./fix_combojack.sh
```

### 前置条件

- 已将 `VerbStub.kext` 添加到 EFI/OC/Kexts
- 已在 config.plist 中启用 VerbStub.kext

---

## 📶 pacth_wifi.sh

**Intel WiFi 补丁自动注入工具 (Auto Patcher V3)**

### 功能

为不受 macOS 原生支持的 Intel 无线网卡注入驱动补丁：

- 自动下载 OCLP PatcherSupportPkg
- 挂载系统分区并注入补丁
- 重建内核缓存并创建系统快照

### 使用方法

```bash
chmod +x pacth_wifi.sh
sudo ./pacth_wifi.sh
```

### 注意事项

- ⚠️ 需要禁用 SIP (System Integrity Protection)
- ⚠️ 执行后需要重启生效
- 💡 补丁会被缓存到 `~/Downloads/OCLP_Patch_Cache`，支持复用

---

## 💻 硬件兼容性

这些脚本主要针对以下配置设计：

| 组件 | 型号 |
|------|------|
| 机型 | Dell Vostro 5490 |
| CPU | Intel Core (Comet Lake) |
| GPU | Intel UHD Graphics |
| 音频 | Realtek ALC236 |
| 网卡 | Intel Wireless |

---

## ⚠️ 免责声明

- 这些脚本仅供学习和个人使用
- 使用前请备份重要数据
- 修改系统文件有风险，请谨慎操作
- 作者不对因使用这些脚本造成的任何损失负责

---

## 📄 License

MIT License
