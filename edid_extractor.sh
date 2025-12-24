#!/bin/bash

# ==============================================================================
# 黑苹果 EDID 提取与生成工具
# ==============================================================================

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

echo -e "${BOLD}${CYAN}🔍 正在探测当前显示器的 EDID 链条...${NC}\n"

# 提取所有原始 EDID 并存入数组
IFS=$'\n' read -d '' -r -a EDID_LIST <<< "$(ioreg -lw0 -r -c "IODisplayConnect" | grep "EDID" | sed 's/.*<//;s/>//')"

DISPLAY_COUNT=${#EDID_LIST[@]}

if [ "$DISPLAY_COUNT" -eq 0 ]; then
    echo -e "${RED}❌ 无法获取任何 EDID 数据。请检查显示器是否已连接。${NC}"
    exit 1
fi

echo -e "${BOLD}${GREEN}✅ 发现 $DISPLAY_COUNT 个显示设备:${NC}\n"

for (( i=0; i<DISPLAY_COUNT; i++ )); do
    EDID_RAW="${EDID_LIST[$i]}"
    INDEX_HEX=$(printf "%02d" $i)
    
    # 基础分析
    VENDOR_ID=$(echo "$EDID_RAW" | cut -c 17-20)
    PRODUCT_ID=$(echo "$EDID_RAW" | cut -c 21-24)
    
    echo -e "${BOLD}${MAGENTA}--- 显示设备 #$i ---${NC}"
    echo -e "${CYAN}硬件 ID:${NC} 厂商 $VENDOR_ID / 产品 $PRODUCT_ID"
    
    echo -e "${BOLD}${CYAN}💉 OpenCore 注入参数:${NC}"
    echo -e "  • 键 (Key):   ${BOLD}AAPL$INDEX_HEX,override-no-connect${NC}"
    echo -e "  • 类型 (Type): ${BOLD}Data${NC}"
    echo -e "  • 值 (Value): ${YELLOW}$EDID_RAW${NC}\n"
done

echo -e "${YELLOW}提示: 如果您有内屏和外接屏，请根据上面的硬件 ID 区分。${NC}"
echo -e "${YELLOW}AAPL00 通常对应主显或内屏，AAPL01 对应第二个接口。${NC}"
