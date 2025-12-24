#!/bin/bash

# ==============================================================================
# 脚本名称: Auto Patcher V3 (Final Fix)
# 修复内容: 仅重建 Release 内核缓存，解决缺少开发版内核导致的报错
# ==============================================================================

# 配置区域
COMMIT_HASH="3d52ebfcfdc0894177ec30fb0e2b7fd7ee268e87"
REPO_USER="crystall1nedev"
REPO_NAME="PatcherSupportPkg"
DOWNLOAD_URL="https://github.com/${REPO_USER}/${REPO_NAME}/archive/${COMMIT_HASH}.zip"
TARGET_VERSION_FOLDER="13.7.2-25" 

# 缓存目录 (会复用你上次下载的文件)
WORK_DIR="$HOME/Downloads/OCLP_Patch_Cache"
MOUNT_POINT="/Users/Shared/RootPatch_Mount"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# ==============================================================================
# 0. 清理残留挂载
# ==============================================================================
if mount | grep -q "$MOUNT_POINT"; then
    echo -e "${YELLOW}[INIT] 清理上次失败的挂载点...${NC}"
    umount "$MOUNT_POINT"
fi

# ==============================================================================
# 1. 环境检查
# ==============================================================================
echo -e "${CYAN}[CHECK] 正在检查系统环境...${NC}"
if [ "$EUID" -ne 0 ]; then echo -e "${RED}[FAIL] 请使用 sudo。${NC}"; exit 1; fi
echo -e "${GREEN}[PASS] 环境检查通过。${NC}"

# ==============================================================================
# 2. 资源准备 (自动复用)
# ==============================================================================
mkdir -p "$WORK_DIR"
cd "$WORK_DIR" || exit 1
EXTRACTED_DIR="${REPO_NAME}-${COMMIT_HASH}"
PATCH_SOURCE="${WORK_DIR}/${EXTRACTED_DIR}/Universal-Binaries/${TARGET_VERSION_FOLDER}"

if [ -d "$PATCH_SOURCE" ]; then
    echo -e "${GREEN}[SKIP] 检测到已解压的补丁，跳过下载。${NC}"
else
    # 这里是防呆逻辑，如果上次被删了会自动重下
    if [ ! -f "patch.zip" ]; then
        echo -e "${YELLOW}[STEP 1] 下载补丁包...${NC}"
        curl -L -o patch.zip "$DOWNLOAD_URL"
        if [ $? -ne 0 ]; then echo -e "${RED}[ERROR] 下载失败。${NC}"; exit 1; fi
    fi
    echo -e "${YELLOW}[STEP 2] 解压文件...${NC}"
    unzip -q -o patch.zip
fi

if [ ! -d "$PATCH_SOURCE" ]; then
    echo -e "${RED}[ERROR] 补丁源路径不存在，请手动清理 $WORK_DIR 后重试。${NC}"; exit 1
fi

# ==============================================================================
# 3. 智能挂载
# ==============================================================================
CURRENT_ROOT=$(mount | grep ' / ' | cut -d' ' -f1)
REAL_DEVICE=${CURRENT_ROOT%s1} # 去除快照后缀

echo -e "${YELLOW}[STEP 3] 挂载系统底层卷 ($REAL_DEVICE)...${NC}"
if [ ! -d "$MOUNT_POINT" ]; then mkdir -p "$MOUNT_POINT"; fi
mount -o nobrowse -t apfs "$REAL_DEVICE" "$MOUNT_POINT"

if [ $? -ne 0 ]; then
    echo -e "${RED}[ERROR] 挂载失败。请检查是否已经被挂载。${NC}"
    exit 1
fi
echo -e "${GREEN}[OK] 挂载成功！${NC}"

# ==============================================================================
# 4. 注入补丁
# ==============================================================================
echo -e "${YELLOW}[STEP 4] 再次注入驱动文件...${NC}"
TARGET_FW="$MOUNT_POINT/System/Library/PrivateFrameworks"
TARGET_LIBEXEC="$MOUNT_POINT/usr/libexec"

do_copy() {
    rm -rf "$2"
    cp -R "$1" "$2"
}

# 再次执行复制，确保文件是最新的
do_copy "$PATCH_SOURCE/System/Library/PrivateFrameworks/IO80211.framework" "$TARGET_FW/IO80211.framework"
chown -R root:wheel "$TARGET_FW/IO80211.framework"

do_copy "$PATCH_SOURCE/System/Library/PrivateFrameworks/WiFiPeerToPeer.framework" "$TARGET_FW/WiFiPeerToPeer.framework"
chown -R root:wheel "$TARGET_FW/WiFiPeerToPeer.framework"

rm -f "$TARGET_LIBEXEC/wifip2pd"
cp "$PATCH_SOURCE/usr/libexec/wifip2pd" "$TARGET_LIBEXEC/"
chown root:wheel "$TARGET_LIBEXEC/wifip2pd"
chmod 755 "$TARGET_LIBEXEC/wifip2pd"

# ==============================================================================
# 5. 重建与封印 (关键修复点)
# ==============================================================================
echo -e "${YELLOW}[STEP 5] 重建内核缓存 (仅 Release 版)...${NC}"

# 修复：添加 --variant-suffix release 参数
# 这会告诉 kmutil 只处理 Release 内核，忽略缺失的 Debug/Development 内核
kmutil install --volume-root "$MOUNT_POINT" --variant-suffix release

# 只要 kmutil 返回 0 就是成功。
# 如果虽然有警告但返回 0，脚本也会继续。
if [ $? -ne 0 ]; then
    echo -e "${RED}[FATAL] 缓存重建依然失败。${NC}"
    echo -e "${YELLOW}尝试强制方案: 使用 kmutil create...${NC}"
    
    # 如果 install 失败，尝试 create 命令作为备选
    kmutil create --volume-root "$MOUNT_POINT" --variant-suffix release
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[FATAL] 强制重建也失败了。未创建快照。${NC}"
        umount "$MOUNT_POINT"
        exit 1
    fi
fi

echo -e "${YELLOW}[STEP 6] 创建并祝福新快照...${NC}"
bless --folder "$MOUNT_POINT/System/Library/CoreServices" --bootefi --create-snapshot

if [ $? -ne 0 ]; then
    echo -e "${RED}[FATAL] 快照创建失败。${NC}"
    umount "$MOUNT_POINT"
    exit 1
fi

# 清理
umount "$MOUNT_POINT"
rmdir "$MOUNT_POINT" 2>/dev/null

echo -e "${GREEN}==============================================${NC}"
echo -e "${GREEN}   SUCCESS! 补丁注入 + 缓存重建 + 快照封印 全部完成。   ${NC}"
echo -e "${GREEN}==============================================${NC}"
echo -e "${YELLOW}>>> 请立即重启电脑以生效 <<<${NC}"

read -p "是否立即重启? (y/n) " choice
if [[ "$choice" == "y" || "$choice" == "Y" ]]; then
  reboot
fi