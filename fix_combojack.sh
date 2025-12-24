#!/bin/bash

# ==============================================================================
# Dell Vostro 5490 ComboJack 自动化安装脚本
# ==============================================================================

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${YELLOW}开始安装 ComboJack 修复程序...${NC}"

# 1. 检查权限
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}请使用 sudo 运行此脚本。${NC}"
    exit 1
fi

# 2. 创建目录
mkdir -p /usr/local/bin

# 3. 下载必要组件 (使用 macos86 的 2024 更新版)
BASE_URL="https://raw.githubusercontent.com/macos86/ComboJack/master"

echo -e "正在从 GitHub 获取组件..."

curl -L -o /usr/local/bin/ComboJack "${BASE_URL}/ComboJack"
curl -L -o /usr/local/bin/alc-verb "${BASE_URL}/alc-verb"
curl -L -o /Library/LaunchDaemons/com.hieplpvip.ComboJack.plist "${BASE_URL}/com.hieplpvip.ComboJack.plist"

# 4. 设置权限
echo -e "正在配置系统权限..."
chmod +x /usr/local/bin/ComboJack
chmod +x /usr/local/bin/alc-verb
chown root:wheel /Library/LaunchDaemons/com.hieplpvip.ComboJack.plist
chmod 644 /Library/LaunchDaemons/com.hieplpvip.ComboJack.plist

# 5. 加载服务
echo -e "正在启动后台服务..."
launchctl load /Library/LaunchDaemons/com.hieplpvip.ComboJack.plist

echo -e "${GREEN}======================================================${NC}"
echo -e "${GREEN}✅ ComboJack 软件层安装完成！${NC}"
echo -e ""
echo -e "${YELLOW}重要后续步骤：${NC}"
echo -e "1. 确保您已将 ${YELLOW}VerbStub.kext${NC} 添加到 EFI/OC/Kexts 并已在 config.plist 中启用。"
echo -e "2. 请重启电脑。"
echo -e "3. 重启后插入耳麦，观察是否弹出 'Headphones / Headset' 选择框。"
echo -e "${GREEN}======================================================${NC}"
