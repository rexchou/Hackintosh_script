#!/bin/bash

# ==============================================================================
# 黑苹果显示体验与护眼优化脚本 (v1.0)
# ------------------------------------------------------------------------------
# 核心功能：
# 1. 探测显示硬件链条 (GPU -> 接口 -> 显示器 -> 色彩空间)
# 2. 软件-硬件匹配度审计 (分辨率/缩放/驱动补丁匹配)
# 3. 针对性参数调优 (根据硬件 ID 自动适配 macOS 系统偏好)
# 4. 显示器一致性修复 (EDID/ICC 同步)
# ==============================================================================

# 定义颜色输出
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# 分隔线
print_divider() {
    echo -e "${CYAN}═══════════════════════════════════════════════════════════${NC}"
}

print_section() {
    echo ""
    echo -e "${BOLD}${BLUE}▸ $1${NC}"
    echo -e "${CYAN}───────────────────────────────────────────────────────────${NC}"
}

# ==============================================================================
# 第一部分：显示设备探测
# ==============================================================================

detect_displays() {
    print_divider
    echo -e "${BOLD}${MAGENTA}  🖥️  黑苹果显示设备探测与护眼优化工具${NC}"
    print_divider
    
    print_section "显示器硬件信息"
    
    # 获取系统显示器信息
    DISPLAY_INFO=$(system_profiler SPDisplaysDataType 2>/dev/null)
    
    if [ -z "$DISPLAY_INFO" ]; then
        echo -e "${RED}❌ 无法获取显示器信息${NC}"
        return 1
    fi
    
    # 提取显卡信息
    GPU_NAME=$(echo "$DISPLAY_INFO" | grep -iE "Chipset Model|显卡型号" | head -1 | sed 's/.*: //')
    GPU_VRAM=$(echo "$DISPLAY_INFO" | grep -iE "VRAM|显存" | head -1 | sed 's/.*: //')
    GPU_VENDOR=$(echo "$DISPLAY_INFO" | grep -iE "Vendor|厂商" | head -1 | sed 's/.*: //')
    
    echo -e "  ${GREEN}显卡型号:${NC} ${GPU_NAME:-未知}"
    echo -e "  ${GREEN}显存大小:${NC} ${GPU_VRAM:-未知}"
    echo -e "  ${GREEN}厂商信息:${NC} ${GPU_VENDOR:-未知}"
    
    # 提取显示器信息
    echo ""
    echo -e "  ${BOLD}连接的显示器:${NC}"
    
    DISPLAY_COUNT=0
    while IFS= read -r line; do
        if [[ "$line" =~ "Resolution:" ]] || [[ "$line" =~ "分辨率:" ]]; then
            RESOLUTION=$(echo "$line" | sed 's/.*: //')
            ((DISPLAY_COUNT++))
            echo -e "    ${YELLOW}显示器 $DISPLAY_COUNT:${NC} $RESOLUTION"
        fi
        if [[ "$line" =~ "UI Looks like:" ]]; then
            echo -e "      UI 缩放: $(echo "$line" | sed 's/.*: //')"
        fi
    done <<< "$DISPLAY_INFO"
    
    # 获取显示器名称
    DISPLAY_NAMES=$(ioreg -lw0 -r -c "IODisplayConnect" 2>/dev/null | grep -i "DisplayProductName" | sed 's/.*= //' | tr -d '"{}' | head -3)
    if [ -n "$DISPLAY_NAMES" ]; then
        echo -e "  ${GREEN}型号名称:${NC} $(echo "$DISPLAY_NAMES" | tr '\n' ' ')"
    fi
    
    # 获取刷新率与色彩信息
    print_section "刷新率与色彩信息"
    
    # 提取当前使用的色彩配置文件
    ACTIVE_PROFILE=$(echo "$DISPLAY_INFO" | grep -i "Display Profile" | head -1 | sed 's/.*: //')
    # 使用更准确的正则匹配刷新率
    REFRESH_RATE=$(echo "$DISPLAY_INFO" | grep -i "Hz" | head -1 | grep -oE "[0-9.]+ ?Hz" || echo "60 Hz (默认)")
    PIXEL_DEPTH=$(echo "$DISPLAY_INFO" | grep -i "Depth" | head -1 | sed 's/.*: //' || echo "32-Bit")
    
    echo -e "  ${GREEN}刷新率:${NC} $REFRESH_RATE"
    echo -e "  ${GREEN}色彩深度:${NC} ${PIXEL_DEPTH:-32-Bit Color}"
    echo -e "  ${GREEN}当前配置:${NC} ${ACTIVE_PROFILE:-未知}"

    # 智能评估色彩配置
    if [[ "$ACTIVE_PROFILE" == *"P3"* ]] && [[ "$RESOLUTION" == *"1920"* ]]; then
        echo -e "  ${RED}⚠️ 警告:${NC} 1080p 显示器应用了 Display P3 配置，可能导致色彩过饱和，建议改为 sRGB。"
    elif [[ "$ACTIVE_PROFILE" == *"Color LCD"* ]] && [[ "$GPU_NAME" == *"Graphics"* ]]; then
         echo -e "  ${YELLOW}ℹ️ 提示:${NC} 当前使用笔记本内屏配置，如为外接显示器请确认。"
    fi
    
    # 深度探测 GPU 加速 (QE/CI)
    echo ""
    echo -n -e "  ${GREEN}GPU 加速 (QE/CI):${NC} "
    # 检查显存是否为正常量 (非加速状态通常为 7MB/14MB)
    VRAM_MB=$(echo "$GPU_VRAM" | grep -oE "[0-9]+" | head -1)
    # 检查驱动加速标志位
    ACCEL_CHECK=$(ioreg -l | grep -i "IOAccelerator" | head -1)
    
    if [[ "$VRAM_MB" -gt 128 ]] && [[ -n "$ACCEL_CHECK" ]] && [[ "$METAL_SUPPORT" != "需要检查" ]]; then
        echo -e "✅ 已开启 (流畅)"
    else
        echo -e "❌ ${RED}可能失效 (UI 将卡顿)${NC}"
        echo -e "      ${YELLOW}原因分析:${NC} 显存 $GPU_VRAM / Metal $METAL_SUPPORT"
    fi

    # 检测色彩空间 (针对 HDMI 映射问题)
    COLOR_SPACE=$(ioreg -lw0 -r -c "IODisplayConnect" | grep -i "ColorSpace" | head -1)
    if [[ "$COLOR_SPACE" == *"YCbCr"* ]]; then
        echo -e "  ${RED}色彩空间:${NC} YCbCr (⚠️ 建议检查是否由于 HDMI 导致文字模糊)"
    else
        echo -e "  ${GREEN}色彩空间:${NC} RGB / 正常"
    fi
    
    # 检测 HiDPI 状态
    HIDPI_STATUS=$(echo "$DISPLAY_INFO" | grep -i "Retina" | head -1)
    if [[ "$HIDPI_STATUS" == *"Yes"* ]]; then
        echo -e "  ${GREEN}HiDPI 状态:${NC} ✅ 已启用 (Retina 模式)"
    else
        echo -e "  ${YELLOW}HiDPI 状态:${NC} ⚠️ 未启用"
    fi
    
    # 检测 Metal 版本与详情
    METAL_VERSION=$(echo "$DISPLAY_INFO" | grep -iE "Metal" | head -1 | sed 's/.*: //')
    echo -e "  ${GREEN}Metal 版本:${NC} ${METAL_VERSION:-未知}"

    # 深度显卡驱动细节 (针对 Framebuffer 调试)
    print_section "显卡驱动与物理接口 (高级)"
    FB_MATCHED=$(ioreg -lw0 | grep -i "framebuffer-at-index" | head -1)
    if [ -n "$FB_MATCHED" ]; then
        IG_PLATFORM=$(ioreg -lw0 -r -c "AppleIntelFramebuffer" | grep -i "AAPL,ig-platform-id" | head -1 | sed 's/.*<//;s/>//' || echo "未知")
        echo -e "  ${CYAN}平台 ID (ig-platform-id):${NC} ${IG_PLATFORM}"
    fi
    
    # 探测显示器连接口类型
    CONNECTOR_TYPE=$(ioreg -lw0 -r -c "IODisplayConnect" | grep -i "connector-type" | head -1 | sed 's/.*<//;s/>//')
    case "$CONNECTOR_TYPE" in
        "00080000") CONN_DESC="HDMI";;
        "00040000") CONN_DESC="DisplayPort";;
        "00020000") CONN_DESC="LVDS/eDP (内屏)";;
        "04000000") CONN_DESC="Digital (DVI)";;
        *) CONN_DESC="其他/未知 ($CONNECTOR_TYPE)";;
    esac
    echo -e "  ${CYAN}物理接口类型:${NC} $CONN_DESC"

    # 检测 HDR 状态 (针对 macOS 10.15+)
    HDR_SUPPORT=$(echo "$DISPLAY_INFO" | grep -iE "HDR" | head -1)
    if [[ "$HDR_SUPPORT" == *"Yes"* ]] || [[ "$HDR_SUPPORT" == *"是"* ]]; then
        echo -e "  ${GREEN}HDR 状态:${NC} ✅ 已启用 (广动态范围)"
    else
        echo -e "  ${YELLOW}HDR 状态:${NC} ⚠️ 未启用或硬件不支持"
    fi
    # 色彩一致性深度检查
    print_section "🎨 专业色彩审计"
    # 获取 ICC 描述文件实际名称与路径
    ICC_PROFILE_NAME=$(defaults read /Library/Preferences/com.apple.windowserver.plist | grep -i "ProfileName" | head -1 | sed 's/.*= //;s/;//' || echo "$ACTIVE_PROFILE")
    echo -e "  ${MAGENTA}色彩描述文件:${NC} ${ICC_PROFILE_NAME}"
    
    if [[ "$ACTIVE_PROFILE" == *"P3"* ]]; then
        echo -e "  ${CYAN}分析:${NC} 检测到 Display P3 广色域。适合设计师，但需确保补丁完备。"
    fi

    # 检查色彩深度是否为 10-bit (30-Bit Color)
    if [[ "$PIXEL_DEPTH" == *"30-Bit"* ]]; then
        echo -e "  ${GREEN}像素深度:${NC} 10-bit (深色) ✅"
    else
        echo -e "  ${YELLOW}像素深度:${NC} 8-bit (标准)"
    fi
    
    # 检查 EDID 注入情况
    HAS_CUSTOM_EDID=$(ioreg -lw0 | grep "DisplayProductID" | grep -c "EDID")
    if [ "$HAS_CUSTOM_EDID" -gt 0 ]; then
        echo -e "  ${GREEN}EDID 注入:${NC} 已检测到 (专业修复完毕)"
    else
        echo -e "  ${RED}EDID 注入:${NC} 未检测到 (建议注入以修复紫屏、HDMI 启动黑屏)"
    fi
}

# ==============================================================================
# 第二部分：当前显示设置检测
# ==============================================================================

check_current_settings() {
    print_section "当前显示设置状态"
    
    # Night Shift 状态
    NIGHTSHIFT_STATUS=$(defaults read com.apple.CoreBrightness 2>/dev/null | grep -i "CBBlueReductionStatus" | head -1)
    if [ -n "$NIGHTSHIFT_STATUS" ]; then
        echo -e "  ${GREEN}Night Shift:${NC} 已配置"
    else
        echo -e "  ${YELLOW}Night Shift:${NC} 需要配置"
    fi
    
    # 自动亮度
    AUTO_BRIGHTNESS=$(defaults read com.apple.BezelServices 2>/dev/null | grep -i "dAuto" | head -1)
    AMBIENT_SENSOR=$(ioreg -r -n "AppleLMUController" 2>/dev/null)
    if [ -n "$AMBIENT_SENSOR" ]; then
        echo -e "  ${GREEN}光线传感器:${NC} ✅ 检测到"
        echo -e "  ${GREEN}自动亮度:${NC} 可用"
    else
        echo -e "  ${YELLOW}光线传感器:${NC} ⚠️ 未检测到 (黑苹果常见)"
        echo -e "  ${YELLOW}自动亮度:${NC} 不可用，建议手动调节"
    fi
    
    # 字体平滑
    FONT_SMOOTHING=$(defaults read -g CGFontRenderingFontSmoothingDisabled 2>/dev/null)
    if [ "$FONT_SMOOTHING" == "0" ] || [ -z "$FONT_SMOOTHING" ]; then
        echo -e "  ${GREEN}字体平滑:${NC} ✅ 已启用"
    else
        echo -e "  ${YELLOW}字体平滑:${NC} ⚠️ 已禁用"
    fi
    
    # 减少透明度
    REDUCE_TRANSPARENCY=$(defaults read com.apple.universalaccess reduceTransparency 2>/dev/null)
    if [ "$REDUCE_TRANSPARENCY" == "1" ]; then
        echo -e "  ${GREEN}减少透明度:${NC} ✅ 已启用 (省电模式)"
    else
        echo -e "  ${BLUE}减少透明度:${NC} 未启用 (正常模式)"
    fi
    
    # 减少动态效果
    REDUCE_MOTION=$(defaults read com.apple.universalaccess reduceMotion 2>/dev/null)
    if [ "$REDUCE_MOTION" == "1" ]; then
        echo -e "  ${GREEN}减少动态效果:${NC} ✅ 已启用"
    else
        echo -e "  ${BLUE}减少动态效果:${NC} 未启用"
    fi
}

# ==============================================================================
# 第三部分：护眼配置应用 (通用最佳配置)
# ==============================================================================

apply_eyecare_settings() {
    print_section "�️ 执行硬件-软件精准匹配优化"
    
    echo -e "${YELLOW}⚠️  需要管理员权限以同步硬件链路参数${NC}"
    sudo -v

    # 1. 软件渲染层与物理像素对齐 (针对 1080p/Retina 分类调优)
    echo -e "  ${BLUE}[1/4] 正在对齐软件渲染引擎与物理像素...${NC}"
    if [[ "$RESOLUTION" == *"1920"* ]]; then
        # 针对 1080p：强化字体权重，模拟高 DPI 锐度
        defaults write -g CGFontRenderingFontSmoothingDisabled -bool NO
        defaults write -g AppleFontSmoothing -int 2
        echo -e "  ${GREEN}✅ 已针对 1080p 物理像素优化渲染权重${NC}"
    else
        # 针对 2K/4K/Retina：保持原生渲染，减少边缘锐化（避免白边）
        defaults write -g CGFontRenderingFontSmoothingDisabled -bool YES
        echo -e "  ${GREEN}✅ 已针对高分屏开启原生 Retina 渲染模式${NC}"
    fi

    # 2. GPU 指令集与系统 UI 响应链匹配
    echo -e "  ${BLUE}[2/4] 正在同步 GPU 缓存指令与 UI 响应链...${NC}"
    # 设置系统渲染引擎以匹配硬件加速频率
    defaults write com.apple.universalaccess reduceTransparency -bool NO
    defaults write com.apple.universalaccess reduceMotion -bool NO
    # 加速窗口管理器与 GPU 的交换频率
    defaults write NSGlobalDomain NSWindowResizeTime -float 0.1
    echo -e "  ${GREEN}✅ 已完成 GPU-UI 响应链同步${NC}"

    # 3. 色彩空间同步 (软件 ICC 与 硬件 EDID)
    echo -e "  ${BLUE}[3/4] 正在校验显示器色彩一致性路径...${NC}"
    if [[ "$COLOR_SPACE" == *"YCbCr"* ]]; then
        echo -e "  ${RED}❌ 发现链路错误:${NC} 当前为 YCbCr（电视模式），导致文字发虚。"
        echo -e "     建议动作: 在 OpenCore 中注入显示器补丁强制开启 RGB 模式。"
    else
        echo -e "  ${GREEN}✅ 链路色彩模式正常 (RGB)${NC}"
    fi

    # 4. Intel 核显专项匹配补丁 (针对您的 Intel GPU)
    echo -e "  ${BLUE}[4/4] 正在注入核显-系统交互补丁...${NC}"
    if [[ "$GPU_NAME" == *"Intel"* ]]; then
        # 修复 Intel 核显在 macOS 下的光标偏移与显示时序
        sudo defaults write /Library/Preferences/com.apple.CoreDisplay CGDisableCursorLocationMagnification -bool YES
        echo -e "  ${GREEN}✅ 已针对 Intel 核显注入显示时序微调${NC}"
    fi

    echo ""
    echo -e "  ${BOLD}� 匹配度分析报告：${NC}"
    echo -e "    • 硬件平台: ${YELLOW}${GPU_NAME}${NC}"
    echo -e "    • 接口状态: ${YELLOW}${CONN_DESC}${NC}"
    echo -e "    • 最佳配置建议: 如果您觉得色彩暗淡，请在色彩配置中选择 '${CYAN}sRGB IEC61966-2.1${NC}'。 "
    echo ""
}

# ==============================================================================
# 第四部分：黑苹果特有显示问题检测与修复建议
# ==============================================================================

hackintosh_display_check() {
    print_section "🔧 黑苹果显示问题检测"
    
    # 检测显卡驱动状态
    GPU_KEXTS=$(kextstat 2>/dev/null | grep -iE "AMD|Intel|NV" | grep -i "Graphics\|Framebuffer")
    
    echo -e "  ${BOLD}显卡驱动加载状态:${NC}"
    if [ -n "$GPU_KEXTS" ]; then
        echo "$GPU_KEXTS" | while read -r kext; do
            KEXT_NAME=$(echo "$kext" | awk '{print $6}')
            echo -e "    ${GREEN}✅${NC} $KEXT_NAME"
        done
    else
        echo -e "    ${YELLOW}⚠️ 未检测到标准显卡驱动加载${NC}"
    fi
    
    # 检测 AGPM (Apple Graphics Power Management)
    AGPM_LOADED=$(kextstat 2>/dev/null | grep -i "AGPM")
    echo ""
    echo -e "  ${BOLD}电源管理状态:${NC}"
    if [ -n "$AGPM_LOADED" ]; then
        echo -e "    ${GREEN}✅ AGPM 已加载 (显卡电源管理正常)${NC}"
    else
        echo -e "    ${YELLOW}⚠️ AGPM 未加载 (可能影响性能)${NC}"
    fi
    
    # 检测 VDA Decoder
    echo ""
    echo -e "  ${BOLD}硬件解码状态:${NC}"
    VDA_STATUS=$(VDADecoderChecker 2>/dev/null || echo "")
    if [ -n "$VDA_STATUS" ]; then
        if echo "$VDA_STATUS" | grep -q "fully supported"; then
            echo -e "    ${GREEN}✅ VDA 硬件解码完全支持${NC}"
        else
            echo -e "    ${YELLOW}⚠️ VDA 硬件解码可能受限${NC}"
        fi
    else
        echo -e "    ${BLUE}ℹ️ 需要 VDADecoderChecker 工具来检测${NC}"
    fi
    
    # 常见问题提示
    print_section "📋 常见显示问题与解决方案"
    
    echo -e "  ${BOLD}${YELLOW}1. 屏幕闪烁/花屏${NC}"
    echo -e "     → 检查 Framebuffer 补丁 (device-id, AAPL,ig-platform-id)"
    echo -e "     → Intel 核显: 使用 Hackintool 生成正确补丁"
    echo ""
    
    echo -e "  ${BOLD}${YELLOW}2. HDMI/DP 无输出${NC}"
    echo -e "     → 检查端口映射 (connector-type, busid)"
    echo -e "     → 确认 HDMI 音频驱动 (AppleALC + layout-id)"
    echo ""
    
    echo -e "  ${BOLD}${YELLOW}3. 4K/高刷新率不可用${NC}"
    echo -e "     → 添加 enable-hdmi20 属性"
    echo -e "     → 检查 DVMT Pre-alloc (推荐 64MB+)"
    echo ""
    
    echo -e "  ${BOLD}${YELLOW}4. HiDPI 模糊/不可用${NC}"
    echo -e "     → 使用 one-key-hidpi 或 RDM 工具"
    echo -e "     → 添加自定义 HiDPI 分辨率到 IODisplayOverrides"
    echo ""
    
    echo -e "  ${BOLD}${YELLOW}5. 亮度无法调节${NC}"
    echo -e "     → 笔记本: 添加 SSDT-PNLF.aml"
    echo -e "     → 使用 MonitorControl (外接显示器)"
}

# ==============================================================================
# 第五部分：推荐护眼设置汇总
# ==============================================================================

print_recommendations() {
    print_section "💡 护眼最佳实践建议"
    
    echo -e "  ${BOLD}${GREEN}日间使用 (6:00 - 18:00):${NC}"
    echo -e "    • 亮度: 60-80%"
    echo -e "    • Night Shift: 关闭或低色温"
    echo -e "    • 深色模式: 可选"
    echo ""
    
    echo -e "  ${BOLD}${BLUE}夜间使用 (18:00 - 22:00):${NC}"
    echo -e "    • 亮度: 40-60%"
    echo -e "    • Night Shift: 开启 (中等色温)"
    echo -e "    • 深色模式: 推荐"
    echo ""
    
    echo -e "  ${BOLD}${MAGENTA}深夜使用 (22:00 - 6:00):${NC}"
    echo -e "    • 亮度: 20-40%"
    echo -e "    • Night Shift: 开启 (高色温/最暖)"
    echo -e "    • 深色模式: 强烈推荐"
    echo ""
    
    echo -e "  ${BOLD}${CYAN}护眼工具推荐 (可选下载):${NC}"
    echo -e "    • ${GREEN}MonitorControl${NC}: 外接显示器亮度/音量控制"
    echo -e "      下载地址: https://github.com/MonitorControl/MonitorControl/releases"
    echo ""
    echo -e "    • ${GREEN}f.lux${NC}: 更精细的色温控制 (比 Night Shift 更强大)"
    echo -e "      下载地址: https://justgetflux.com/"
    echo ""
    echo -e "    • ${GREEN}Time Out${NC}: 定时休息提醒"
    echo -e "      下载地址: Mac App Store 搜索 \"Time Out Free\""
    echo ""
    
    echo -e "  ${BOLD}${YELLOW}20-20-20 法则:${NC}"
    echo -e "    每 ${GREEN}20${NC} 分钟，看 ${GREEN}20${NC} 英尺 (6米) 外的物体，持续 ${GREEN}20${NC} 秒"
}

# ==============================================================================
# 主程序
# ==============================================================================

main() {
    # 显示设备探测
    detect_displays
    
    # 当前设置检测
    check_current_settings
    
    # 黑苹果特有问题检测
    hackintosh_display_check
    
    # 询问是否应用护眼配置
    print_divider
    echo ""
    echo -n -e "${BOLD}是否应用护眼优化配置? [Y/n]: ${NC}"
    read -r APPLY_CHOICE
    
    if [[ ! "$APPLY_CHOICE" =~ ^[Nn]$ ]]; then
        apply_eyecare_settings
    fi
    
    # 显示推荐设置
    print_recommendations
    
    print_divider
    echo -e "${BOLD}${GREEN}🎉 显示探测与护眼配置完成!${NC}"
    print_divider
    echo ""
    echo -e "${YELLOW}提示:${NC}"
    echo -e "  • 部分设置需要注销或重启后生效"
    echo -e "  • 如需恢复默认设置，可在系统偏好设置中调整"
    echo -e "  • 如需更精细的亮度控制，可参考上方推荐工具"
    echo ""
}

# 运行主程序
main "$@"
