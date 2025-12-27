#!/bin/bash

# ==============================================================================
# Dell Vostro 5490 黑苹果电源优化脚本 (v5.0 DarkWake 终极修复版)
# ------------------------------------------------------------------------------
# 核心目标：
# 1. 强制 S3 睡眠 (hibernatemode 0) -> 修复死机/重启问题
# 2. 禁用所有写盘动作 -> 保护 SSD 寿命 (零写入)
# 3. 封杀所有隐形唤醒源 -> 极致省电 (0 掉电)
# 4. [NEW] 禁止 DarkWake/RTC Maintenance -> 解决一晚掉电20%问题
# ==============================================================================

# 定义颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 错误检查函数
check_error() {
    if [ $? -ne 0 ]; then
        echo -e "${RED}❌ [失败] $1 配置未生效${NC}"
    else
        echo -e "${GREEN}✅ [成功] $1${NC}"
    fi
}

# 警告提示函数 (用于可选项)
check_warning() {
    if [ $? -ne 0 ]; then
        echo -e "${YELLOW}⚠️  [跳过] $1 (不影响核心功能)${NC}"
    else
        echo -e "${GREEN}✅ [成功] $1${NC}"
    fi
}

echo "========================================================"
echo "  正在应用黑苹果终极电源策略 (v5.0 DarkWake Fix)"
echo "========================================================"
echo "🔑 提示：需要管理员权限，请在下方输入密码"
sudo -v

# ------------------------------------------------------------------------------
# 第一步：全局核心安全策略 (解决死机与硬盘磨损)
# ------------------------------------------------------------------------------
echo ""
echo "🛡️  [1/6] 配置核心睡眠机制..."

# 1. 强制纯内存睡眠 (修复 EFI 崩溃的核心)
sudo pmset -a hibernatemode 0
check_error "强制 S3 纯内存睡眠 (hibernatemode 0)"

# 2. 禁用深度休眠计时器 (防止系统尝试写盘导致逻辑错误)
sudo pmset -a standby 0
sudo pmset -a autopoweroff 0
check_error "禁用深度休眠倒计时 (standby/autopoweroff)"

# 3. 物理锁定休眠文件 (释放空间 + 防止写盘)
# 先删除旧文件释放空间
if [ -f /var/vm/sleepimage ]; then
    sudo rm /var/vm/sleepimage
    echo "   -> 已删除旧的 sleepimage 文件 (释放空间)"
fi
# 指向黑洞
sudo pmset -a hibernatefile /dev/null
check_error "锁定休眠文件为 /dev/null (零 SSD 占用)"

# ------------------------------------------------------------------------------
# 第二步：封杀隐形唤醒源 (解决每2小时醒一次/异常唤醒)
# ------------------------------------------------------------------------------
echo ""
echo "👻 [2/6] 封杀隐形唤醒源..."

# 0. 清除所有系统计划唤醒任务 (如定时备份/更新等)
sudo pmset schedule cancelall
check_error "清除所有计划唤醒任务 (schedule cancelall)"

# 1. 禁止网络唤醒 (RTC 唤醒的罪魁祸首)
sudo pmset -a tcpkeepalive 0
check_error "禁止 TCP 网络唤醒 (tcpkeepalive)"

# 2. 禁止终端/后台阻止睡眠
sudo pmset -a ttyskeepawake 0
check_error "禁止终端阻止睡眠 (ttyskeepawake)"

# 3. 禁止局域网唤醒 (补漏)
sudo pmset -a womp 0
check_error "禁止局域网唤醒信号 (womp)"

# 4. 禁止插拔电源唤醒屏幕 (补漏 - 防止半夜插电亮屏)
sudo pmset -a acwake 0
check_error "禁止插拔电源唤醒屏幕 (acwake)"

# 5. 禁止临近唤醒 (防止 iPhone 靠近唤醒)
sudo pmset -a proximitywake 0
check_error "禁止 iCloud 设备临近唤醒 (proximitywake)"

# ------------------------------------------------------------------------------
# 第三步：禁止 DarkWake/RTC Maintenance (v5.0 新增 - 核心修复)
# ------------------------------------------------------------------------------
echo ""
echo "🌙 [3/6] 禁止 DarkWake 暗唤醒 (解决一晚掉电20%问题)..."

# 1. 禁止延迟后台唤醒服务 (阻止 mDNSResponder/dasd 的 RTC 唤醒)
#    deferred_maintenance = 0 表示不允许系统延迟维护任务到睡眠期间执行
sudo pmset -a deferred_maintenance 0 2>/dev/null
check_warning "禁止延迟维护服务 (deferred_maintenance)"

# 2. 再次确认清除所有计划唤醒 (包括刚注册的)
#    这会清除 calaccessd.travelEngine 和 acmd.alarm 等任务
sudo pmset schedule cancelall 2>/dev/null
check_error "二次清除所有计划唤醒任务"

# 3. 禁用低电量模式自动唤醒 (防止系统在低电量时唤醒检查)
sudo pmset -a lowpowermode 0 2>/dev/null
check_warning "禁用低电量自动唤醒检查 (lowpowermode)"

# 4. 显式禁用睡眠期间的网络服务 (networkoversleep)
#    这会阻止系统在睡眠时响应网络请求
sudo pmset -a networkoversleep 0 2>/dev/null
check_warning "禁止睡眠期间网络服务 (networkoversleep)"

echo ""
echo "   💡 提示: DarkWake 仍可能因 USB 设备触发，建议睡眠前拔除非必要 USB"

# ------------------------------------------------------------------------------
# 第四步：电池模式配置 (Battery Power)
# ------------------------------------------------------------------------------
echo ""
echo "🔋  [4/6] 配置电池模式 (移动办公)..."

# 逻辑：屏幕 2 分钟关，系统 5 分钟睡
sudo pmset -b displaysleep 2 sleep 5
check_error "时间逻辑：屏幕 2min / 系统 5min"

# 确保 PowerNap 关闭
sudo pmset -b powernap 0
check_error "禁止 PowerNap"

# ------------------------------------------------------------------------------
# 第五步：接电模式配置 (AC Power)
# ------------------------------------------------------------------------------
echo ""
echo "🔌  [5/6] 配置接电模式 (桌面性能)..."

# 逻辑：屏幕 10 分钟关，系统 20 分钟睡
sudo pmset -c displaysleep 10 sleep 20
check_error "时间逻辑：屏幕 10min / 系统 20min"

# 接电也不允许 PowerNap (黑苹果稳定性优先)
sudo pmset -c powernap 0
check_error "禁止 PowerNap"

# 接电也不允许 TCP 唤醒 (防止睡死)
sudo pmset -c tcpkeepalive 0
check_error "保持接电时静默 (tcpkeepalive 0)"

# ------------------------------------------------------------------------------
# 第六步：验证并显示结果
# ------------------------------------------------------------------------------
echo ""
echo "📋 [6/6] 验证配置..."

echo ""
echo "========================================================"
echo "🎉 配置全部完成！"
echo "========================================================"
echo "📊 当前生效配置快照："
pmset -g custom | grep -E "hibernatemode|standby|hibernatefile|tcpkeepalive|acwake|powernap|networkoversleep"

echo ""
echo "📅 计划唤醒任务检查："
SCHED=$(pmset -g sched 2>/dev/null)
if echo "$SCHED" | grep -q "No scheduled"; then
    echo -e "${GREEN}   ✅ 无计划唤醒任务 (Good!)${NC}"
else
    echo -e "${YELLOW}   ⚠️  仍有计划任务，系统服务可能会重新注册：${NC}"
    echo "$SCHED" | head -5
fi

echo ""
echo "⚠️  重要提示："
echo "   1. 部分系统服务 (如日历/iCloud) 可能在几分钟后重新注册唤醒任务"
echo "   2. 如需彻底禁止，可在「系统偏好设置 → 通知」关闭相关应用的通知"
echo "   3. 睡眠前建议退出 Electron 类应用 (如 Cursor/VSCode/Slack)"
echo "   4. 可通过运行 'pmset -g log | grep DarkWake' 监控暗唤醒情况"
echo "========================================================"