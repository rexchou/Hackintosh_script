#!/bin/bash

# ==============================================================================
# Dell Vostro 5490 黑苹果验证脚本
# 一键检查所有硬件和功能状态
# ==============================================================================

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

check() {
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌${NC}"
    fi
}

echo "=========================================="
echo "  Dell Vostro 5490 黑苹果验证脚本"
echo "=========================================="

echo ""
echo "【1】系统基础"
echo "版本: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "SMBIOS: $(ioreg -l | grep -m1 'product-name' | awk -F'\"' '{print $4}')"

echo ""
echo "【2】CPU"
echo "型号: $(sysctl -n machdep.cpu.brand_string)"
echo "核心: $(sysctl -n hw.physicalcpu) / 线程: $(sysctl -n hw.logicalcpu)"
echo -n "XCPM: "; ioreg -l | grep -q "plugin-type.*1" && echo -e "${GREEN}✅ 已启用${NC}" || echo -e "${RED}❌ 未启用${NC}"
echo "P-States: $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | wc -l | tr -d ' ') 档"
echo "变频范围: $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | tail -1 | cut -d= -f2)MHz ~ $(ioreg -l | grep CPUPStates | grep -oE 'Frequency\"=[0-9]+' | head -1 | cut -d= -f2)MHz"
echo -n "CPUFriend: "; kextstat 2>/dev/null | grep -q CPUFriend && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【3】显卡"
system_profiler SPDisplaysDataType 2>/dev/null | grep -E "Chipset|VRAM|Device ID" | sed 's/^[ ]*/  /'
echo -n "背光控制: "; ioreg -l | grep -q AppleBacklightDisplay && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【4】硬件加速 ⭐"
echo -n "Metal: "; system_profiler SPDisplaysDataType 2>/dev/null | grep -q "Metal" && echo -e "${GREEN}$(system_profiler SPDisplaysDataType 2>/dev/null | grep Metal | awk '{print $NF}')${NC}" || echo -e "${RED}❌${NC}"
echo "GVA Codec: $(ioreg -l | grep IOGVACodec | awk -F'\"' '{print $4}')"
echo -n "H.264 解码: "; ioreg -l | grep -q 'IOGVAXDecode\|VDADecoderCreate' && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️${NC}"
echo -n "HEVC 解码: "; ioreg -l | grep -q "IOGVAHEVCDecode" && echo -e "${GREEN}✅ $(ioreg -l | grep IOGVAHEVCDecode | head -1 | awk -F'= ' '{print $2}' | tr -d '\n')${NC}" || echo -e "${RED}❌${NC}"
echo -n "H.264 编码: "; ioreg -l | grep -q "IOGVAH264Encode" && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"
echo -n "HEVC 编码: "; ioreg -l | grep -q "IOGVAHEVCEncode" && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️ (可能不支持)${NC}"

echo ""
echo "【5】声卡"
echo -n "AppleALC: "; kextstat 2>/dev/null | grep -q AppleALC && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"
echo "输出设备: $(system_profiler SPAudioDataType 2>/dev/null | grep "Output Source" | head -1 | awk -F': ' '{print $2}' | sed 's/^[ ]*//')"
echo "输入设备: $(system_profiler SPAudioDataType 2>/dev/null | grep "Input Source" | head -1 | awk -F': ' '{print $2}' | sed 's/^[ ]*//')"

echo ""
echo "【6】WiFi"
WIFI_STATUS=$(system_profiler SPAirPortDataType 2>/dev/null | grep "Status:" | head -1 | awk '{print $NF}')
echo -n "状态: "; [ "$WIFI_STATUS" == "Connected" ] || [ "$WIFI_STATUS" == "已连接" ] && echo -e "${GREEN}✅ 已连接${NC}" || echo -e "${RED}❌ 未连接${NC}"
echo "协议: $(system_profiler SPAirPortDataType 2>/dev/null | grep "PHY Mode:" | head -1 | awk -F': ' '{print $2}' | sed 's/^[ ]*//')"
echo -n "驱动: "; kextstat 2>/dev/null | grep -qiE "itlwm|AirPort" && echo -e "${GREEN}✅ itlwm/AirPort${NC}" || echo -e "${YELLOW}未检测${NC}"

echo ""
echo "【7】蓝牙"
BT_STATE=$(system_profiler SPBluetoothDataType 2>/dev/null | grep "State:" | head -1 | awk '{print $NF}')
echo -n "状态: "; [[ "$BT_STATE" == "On" || "$BT_STATE" == "开启" ]] && echo -e "${GREEN}✅ 已开启${NC}" || echo -e "${RED}❌ 已关闭${NC}"
echo -n "固件: "; kextstat 2>/dev/null | grep -qiE "IntelBluetooth|BrcmPatch" && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【8】存储"
echo "型号: $(system_profiler SPNVMeDataType 2>/dev/null | grep "Model:" | head -1 | awk -F': ' '{print $2}' | sed 's/^[ ]*//')"
echo -n "TRIM: "; system_profiler SPNVMeDataType 2>/dev/null | grep -q "TRIM Support: Yes" && echo -e "${GREEN}✅ 已启用${NC}" || echo -e "${RED}❌${NC}"
echo -n "NVMeFix: "; kextstat 2>/dev/null | grep -qi NVMeFix && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️${NC}"

echo ""
echo "【9】输入设备"
echo -n "键盘 (VoodooPS2): "; kextstat 2>/dev/null | grep -qiE "VoodooPS2|PS2Controller" && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"
echo -n "触控板 (VoodooI2C): "; kextstat 2>/dev/null | grep -qi VoodooI2C && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【10】电池"
MAX_CAP=$(ioreg -rn AppleSmartBattery 2>/dev/null | grep '"MaxCapacity"' | head -1 | awk '{print $3}')
DESIGN_CAP=$(ioreg -rn AppleSmartBattery 2>/dev/null | grep '"DesignCapacity"' | head -1 | awk '{print $3}')
CYCLE=$(ioreg -rn AppleSmartBattery 2>/dev/null | grep '"CycleCount"' | head -1 | awk '{print $3}')
if [ -n "$DESIGN_CAP" ] && [ -n "$MAX_CAP" ] && [ "$DESIGN_CAP" -gt 0 ] 2>/dev/null; then
    HEALTH=$(echo "scale=0; $MAX_CAP * 100 / $DESIGN_CAP" | bc 2>/dev/null)
    echo "健康度: ${HEALTH}% ($MAX_CAP / $DESIGN_CAP mAh)"
    echo "循环次数: $CYCLE"
else
    echo "容量: $MAX_CAP mAh"
    echo "循环次数: $CYCLE"
fi
echo -n "ECEnabler: "; kextstat 2>/dev/null | grep -q ECEnabler && echo -e "${GREEN}✅${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【11】睡眠"
HIBERNATE=$(pmset -g | grep hibernatemode | awk '{print $2}')
STANDBY=$(pmset -g | grep " standby " | awk '{print $2}')
POWERNAP=$(pmset -g | grep powernap | awk '{print $2}')
echo -n "hibernatemode: $HIBERNATE "; [ "$HIBERNATE" == "0" ] && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️ 建议设为0${NC}"
echo -n "standby: $STANDBY "; [ "$STANDBY" == "0" ] && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️ 建议设为0${NC}"
echo -n "powernap: $POWERNAP "; [ "$POWERNAP" == "0" ] && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️ 建议设为0${NC}"

echo ""
echo "【12】传感器"
echo -n "SMCDellSensors: "; kextstat 2>/dev/null | grep -q SMCDellSensors && echo -e "${GREEN}✅${NC}" || echo -e "${YELLOW}⚠️${NC}"

echo ""
echo "【13】摄像头"
CAM=$(system_profiler SPCameraDataType 2>/dev/null | grep "Model ID:" | head -1)
echo -n "FaceTime: "; [ -n "$CAM" ] && echo -e "${GREEN}✅ 已识别${NC}" || echo -e "${RED}❌${NC}"

echo ""
echo "【14】iServices"
echo -n "Apple ID: "; defaults read MobileMeAccounts 2>/dev/null | grep -q AccountID && echo -e "${GREEN}✅ 已登录${NC}" || echo -e "${YELLOW}⚠️ 需手动检查${NC}"

echo ""
echo "=========================================="
echo "验证完成！"
echo "=========================================="
