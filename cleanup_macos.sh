#!/bin/bash
#
# cleanup_macos.sh
# macOS 系统垃圾清理工具
#
# 使用方法:
#   ./cleanup_macos.sh              # 显示可清理内容（干运行模式）
#   ./cleanup_macos.sh --clean      # 执行清理
#   ./cleanup_macos.sh --all        # 清理所有（包括可选项）
#   ./cleanup_macos.sh --help       # 显示帮助信息
#

set -euo pipefail

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# 全局变量
DRY_RUN=true
CLEAN_ALL=false
TOTAL_SIZE=0
TOTAL_FILES=0

# 打印帮助信息
print_help() {
    echo -e "${BOLD}macOS 系统垃圾清理工具${NC}"
    echo ""
    echo "使用方法:"
    echo "  $0 [选项]"
    echo ""
    echo "选项:"
    echo "  --clean, -c     执行清理（默认为干运行模式）"
    echo "  --all, -a       清理所有项目（包括可选的缓存）"
    echo "  --help, -h      显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0              # 显示可清理内容，不实际删除"
    echo "  $0 --clean      # 执行基础清理"
    echo "  $0 --clean --all # 执行完整清理"
    echo ""
    echo "清理内容:"
    echo "  基础清理:"
    echo "    - 系统日志 (/var/log, ~/Library/Logs)"
    echo "    - 系统缓存 (/Library/Caches, ~/Library/Caches)"
    echo "    - .DS_Store 文件"
    echo "    - 临时文件 (/tmp, /private/var/tmp)"
    echo "    - 废纸篓"
    echo ""
    echo "  完整清理 (--all):"
    echo "    - 以上所有"
    echo "    - Xcode 派生数据"
    echo "    - Homebrew 缓存"
    echo "    - npm/yarn/pnpm 缓存"
    echo "    - pip 缓存"
    echo "    - iOS 设备备份"
    echo "    - Safari 缓存"
    echo "    - 系统快照（仅显示，不自动清理）"
}

# 打印函数
info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 获取目录大小（字节）
get_size_bytes() {
    local path="$1"
    if [[ -e "$path" ]]; then
        du -sk "$path" 2>/dev/null | awk '{print $1 * 1024}' || echo 0
    else
        echo 0
    fi
}

# 格式化大小
format_size() {
    local bytes=$1
    if [[ $bytes -ge 1073741824 ]]; then
        printf "%.2f GB" "$(echo "scale=2; $bytes / 1073741824" | bc)"
    elif [[ $bytes -ge 1048576 ]]; then
        printf "%.2f MB" "$(echo "scale=2; $bytes / 1048576" | bc)"
    elif [[ $bytes -ge 1024 ]]; then
        printf "%.2f KB" "$(echo "scale=2; $bytes / 1024" | bc)"
    else
        printf "%d B" "$bytes"
    fi
}

# 获取文件数量
get_file_count() {
    local path="$1"
    if [[ -e "$path" ]]; then
        find "$path" -type f 2>/dev/null | wc -l | tr -d ' '
    else
        echo 0
    fi
}

# 清理指定目录（区分用户目录和系统目录）
clean_directory() {
    local name="$1"
    local paths=("${@:2}")
    local total_bytes=0
    local total_count=0
    local user_paths=()
    local system_paths=()
    
    echo -e "\n${CYAN}▶ $name${NC}"
    
    for path in "${paths[@]}"; do
        if [[ -e "$path" ]]; then
            local bytes=$(get_size_bytes "$path")
            local count=$(get_file_count "$path")
            total_bytes=$((total_bytes + bytes))
            total_count=$((total_count + count))
            echo -e "  ${MAGENTA}路径:${NC} $path"
            
            # 区分用户目录和系统目录
            if [[ "$path" == "$HOME"* ]]; then
                user_paths+=("$path")
            else
                system_paths+=("$path")
            fi
        fi
    done
    
    if [[ $total_bytes -gt 0 ]]; then
        echo -e "  ${YELLOW}大小:${NC} $(format_size $total_bytes) (${total_count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + total_bytes))
        TOTAL_FILES=$((TOTAL_FILES + total_count))
        
        if [[ "$DRY_RUN" == false ]]; then
            local cleaned=false
            
            # 清理用户目录（不需要 sudo）
            for path in "${user_paths[@]}"; do
                if [[ -e "$path" ]]; then
                    rm -rf "$path"/* 2>/dev/null && cleaned=true
                fi
            done
            
            # 清理系统目录（需要 sudo）
            if [[ ${#system_paths[@]} -gt 0 ]]; then
                for path in "${system_paths[@]}"; do
                    if [[ -e "$path" ]]; then
                        # 尝试用 sudo 清理
                        sudo rm -rf "$path"/* 2>/dev/null && cleaned=true
                    fi
                done
            fi
            
            if [[ "$cleaned" == true ]]; then
                echo -e "  ${GREEN}✓ 已清理${NC}"
            else
                echo -e "  ${YELLOW}⚠ 清理失败（可能需要权限）${NC}"
            fi
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理 DS_Store 文件
clean_ds_store() {
    echo -e "\n${CYAN}▶ .DS_Store 文件${NC}"
    
    local count=0
    local total_bytes=0
    
    # 从用户主目录开始搜索
    while IFS= read -r -d '' file; do
        local size=$(stat -f%z "$file" 2>/dev/null || echo 0)
        total_bytes=$((total_bytes + size))
        ((count++)) || true
    done < <(find "$HOME" -name ".DS_Store" -type f -print0 2>/dev/null)
    
    if [[ $count -gt 0 ]]; then
        echo -e "  ${YELLOW}发现:${NC} $count 个文件 ($(format_size $total_bytes))"
        TOTAL_SIZE=$((TOTAL_SIZE + total_bytes))
        TOTAL_FILES=$((TOTAL_FILES + count))
        
        if [[ "$DRY_RUN" == false ]]; then
            find "$HOME" -name ".DS_Store" -type f -delete 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理${NC}"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理废纸篓
clean_trash() {
    echo -e "\n${CYAN}▶ 废纸篓${NC}"
    
    local trash_path="$HOME/.Trash"
    local bytes=$(get_size_bytes "$trash_path")
    local count=$(get_file_count "$trash_path")
    
    if [[ $bytes -gt 0 ]]; then
        echo -e "  ${YELLOW}大小:${NC} $(format_size $bytes) (${count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + bytes))
        TOTAL_FILES=$((TOTAL_FILES + count))
        
        if [[ "$DRY_RUN" == false ]]; then
            rm -rf "$trash_path"/* 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理${NC}"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}废纸篓为空${NC}"
    fi
}

# 清理 Xcode 相关
clean_xcode() {
    echo -e "\n${CYAN}▶ Xcode 派生数据 & 缓存${NC}"
    
    local paths=(
        "$HOME/Library/Developer/Xcode/DerivedData"
        "$HOME/Library/Developer/Xcode/Archives"
        "$HOME/Library/Developer/CoreSimulator/Caches"
        "$HOME/Library/Developer/CoreSimulator/Devices"
    )
    
    local total_bytes=0
    local total_count=0
    
    for path in "${paths[@]}"; do
        if [[ -e "$path" ]]; then
            local bytes=$(get_size_bytes "$path")
            local count=$(get_file_count "$path")
            total_bytes=$((total_bytes + bytes))
            total_count=$((total_count + count))
            if [[ $bytes -gt 0 ]]; then
                echo -e "  ${MAGENTA}路径:${NC} $path"
                echo -e "       大小: $(format_size $bytes)"
            fi
        fi
    done
    
    if [[ $total_bytes -gt 0 ]]; then
        echo -e "  ${YELLOW}总计:${NC} $(format_size $total_bytes) (${total_count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + total_bytes))
        TOTAL_FILES=$((TOTAL_FILES + total_count))
        
        if [[ "$DRY_RUN" == false ]]; then
            rm -rf "$HOME/Library/Developer/Xcode/DerivedData"/* 2>/dev/null || true
            rm -rf "$HOME/Library/Developer/CoreSimulator/Caches"/* 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理 DerivedData 和 CoreSimulator 缓存${NC}"
            warning "Archives 和 Devices 已保留，如需删除请手动处理"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理 Homebrew 缓存
clean_homebrew() {
    echo -e "\n${CYAN}▶ Homebrew 缓存${NC}"
    
    if ! command -v brew &>/dev/null; then
        echo -e "  ${YELLOW}Homebrew 未安装${NC}"
        return
    fi
    
    local cache_path=$(brew --cache 2>/dev/null || echo "$HOME/Library/Caches/Homebrew")
    local bytes=$(get_size_bytes "$cache_path")
    local count=$(get_file_count "$cache_path")
    
    if [[ $bytes -gt 0 ]]; then
        echo -e "  ${MAGENTA}路径:${NC} $cache_path"
        echo -e "  ${YELLOW}大小:${NC} $(format_size $bytes) (${count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + bytes))
        TOTAL_FILES=$((TOTAL_FILES + count))
        
        if [[ "$DRY_RUN" == false ]]; then
            brew cleanup -s 2>/dev/null || true
            rm -rf "$(brew --cache)" 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理${NC}"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理 npm/yarn/pnpm 缓存
clean_node_caches() {
    echo -e "\n${CYAN}▶ Node.js 包管理器缓存 (npm/yarn/pnpm)${NC}"
    
    local total_bytes=0
    local total_count=0
    
    # npm
    if command -v npm &>/dev/null; then
        local npm_cache=$(npm config get cache 2>/dev/null || echo "$HOME/.npm")
        if [[ -e "$npm_cache" ]]; then
            local bytes=$(get_size_bytes "$npm_cache")
            local count=$(get_file_count "$npm_cache")
            if [[ $bytes -gt 0 ]]; then
                echo -e "  ${MAGENTA}npm:${NC} $npm_cache ($(format_size $bytes))"
                total_bytes=$((total_bytes + bytes))
                total_count=$((total_count + count))
            fi
        fi
    fi
    
    # yarn
    local yarn_cache="$HOME/.yarn/cache"
    if [[ -e "$yarn_cache" ]]; then
        local bytes=$(get_size_bytes "$yarn_cache")
        local count=$(get_file_count "$yarn_cache")
        if [[ $bytes -gt 0 ]]; then
            echo -e "  ${MAGENTA}yarn:${NC} $yarn_cache ($(format_size $bytes))"
            total_bytes=$((total_bytes + bytes))
            total_count=$((total_count + count))
        fi
    fi
    
    # pnpm
    local pnpm_cache="$HOME/Library/pnpm/store"
    if [[ -e "$pnpm_cache" ]]; then
        local bytes=$(get_size_bytes "$pnpm_cache")
        local count=$(get_file_count "$pnpm_cache")
        if [[ $bytes -gt 0 ]]; then
            echo -e "  ${MAGENTA}pnpm:${NC} $pnpm_cache ($(format_size $bytes))"
            total_bytes=$((total_bytes + bytes))
            total_count=$((total_count + count))
        fi
    fi
    
    if [[ $total_bytes -gt 0 ]]; then
        echo -e "  ${YELLOW}总计:${NC} $(format_size $total_bytes) (${total_count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + total_bytes))
        TOTAL_FILES=$((TOTAL_FILES + total_count))
        
        if [[ "$DRY_RUN" == false ]]; then
            command -v npm &>/dev/null && npm cache clean --force 2>/dev/null || true
            [[ -e "$yarn_cache" ]] && rm -rf "$yarn_cache"/* 2>/dev/null || true
            [[ -e "$pnpm_cache" ]] && rm -rf "$pnpm_cache"/* 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理${NC}"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理 pip 缓存
clean_pip() {
    echo -e "\n${CYAN}▶ Python pip 缓存${NC}"
    
    local cache_path="$HOME/Library/Caches/pip"
    local bytes=$(get_size_bytes "$cache_path")
    local count=$(get_file_count "$cache_path")
    
    if [[ $bytes -gt 0 ]]; then
        echo -e "  ${MAGENTA}路径:${NC} $cache_path"
        echo -e "  ${YELLOW}大小:${NC} $(format_size $bytes) (${count} 个文件)"
        TOTAL_SIZE=$((TOTAL_SIZE + bytes))
        TOTAL_FILES=$((TOTAL_FILES + count))
        
        if [[ "$DRY_RUN" == false ]]; then
            pip3 cache purge 2>/dev/null || rm -rf "$cache_path"/* 2>/dev/null || true
            echo -e "  ${GREEN}✓ 已清理${NC}"
        else
            echo -e "  ${BLUE}(干运行模式 - 未执行)${NC}"
        fi
    else
        echo -e "  ${GREEN}无需清理${NC}"
    fi
}

# 清理 iOS 备份
clean_ios_backups() {
    echo -e "\n${CYAN}▶ iOS 设备备份${NC}"
    
    local backup_path="$HOME/Library/Application Support/MobileSync/Backup"
    
    if [[ ! -e "$backup_path" ]]; then
        echo -e "  ${GREEN}无 iOS 备份${NC}"
        return
    fi
    
    local bytes=$(get_size_bytes "$backup_path")
    local count=$(find "$backup_path" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
    
    if [[ $bytes -gt 0 ]]; then
        echo -e "  ${MAGENTA}路径:${NC} $backup_path"
        echo -e "  ${YELLOW}大小:${NC} $(format_size $bytes) (${count} 个备份)"
        TOTAL_SIZE=$((TOTAL_SIZE + bytes))
        
        echo -e "  ${RED}⚠ 警告: iOS 备份包含重要数据，不会自动删除${NC}"
        echo -e "  ${YELLOW}如需删除，请手动在 Finder 或 iTunes/Music 中管理备份${NC}"
    else
        echo -e "  ${GREEN}无 iOS 备份${NC}"
    fi
}

# 显示系统快照
show_snapshots() {
    echo -e "\n${CYAN}▶ APFS 系统快照${NC}"
    
    local snapshot_output
    snapshot_output=$(tmutil listlocalsnapshots / 2>/dev/null || true)
    local count=0
    if [[ -n "$snapshot_output" ]]; then
        count=$(echo "$snapshot_output" | grep -c "com.apple.TimeMachine" 2>/dev/null || true)
    fi
    count=${count:-0}
    
    if [[ "$count" -gt 0 ]]; then
        echo -e "  ${YELLOW}发现 ${count} 个本地 Time Machine 快照${NC}"
        echo -e "  ${BLUE}快照列表:${NC}"
        tmutil listlocalsnapshots / 2>/dev/null | head -10 | while read -r line; do
            echo "    $line"
        done
        [[ $count -gt 10 ]] && echo "    ... 还有 $((count - 10)) 个"
        
        echo ""
        echo -e "  ${RED}⚠ 快照需要手动删除${NC}"
        echo -e "  ${YELLOW}删除命令: sudo tmutil deletelocalsnapshots <日期>${NC}"
        echo -e "  ${YELLOW}或禁用本地快照: sudo tmutil disablelocal${NC}"
    else
        echo -e "  ${GREEN}无本地快照${NC}"
    fi
}

# 主函数
main() {
    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            --clean|-c)
                DRY_RUN=false
                shift
                ;;
            --all|-a)
                CLEAN_ALL=true
                shift
                ;;
            --help|-h)
                print_help
                exit 0
                ;;
            *)
                error "未知选项: $1"
                print_help
                exit 1
                ;;
        esac
    done
    
    # 打印标题
    echo -e "${BOLD}${GREEN}"
    echo "╔════════════════════════════════════════════════════════════════════════════════╗"
    echo "║                       macOS 系统垃圾清理工具                                   ║"
    echo "╚════════════════════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    
    # 显示运行模式
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "${YELLOW}📋 运行模式: 干运行 (仅显示，不实际删除)${NC}"
        echo -e "${YELLOW}   使用 --clean 参数执行实际清理${NC}"
    else
        echo -e "${GREEN}🧹 运行模式: 执行清理${NC}"
    fi
    
    if [[ "$CLEAN_ALL" == true ]]; then
        echo -e "${MAGENTA}📦 范围: 完整清理 (包含开发工具缓存)${NC}"
    else
        echo -e "${BLUE}📦 范围: 基础清理${NC}"
    fi
    
    echo -e "\n${BOLD}${CYAN}=== 系统信息 ===${NC}"
    echo -e "macOS 版本: ${GREEN}$(sw_vers -productVersion)${NC}"
    echo -e "可用空间:   ${GREEN}$(df -h / | awk 'NR==2 {print $4}')${NC}"
    
    echo -e "\n${BOLD}${CYAN}=== 开始扫描 ===${NC}"
    
    # 基础清理
    clean_directory "系统日志" "/var/log" "$HOME/Library/Logs"
    clean_directory "系统缓存" "$HOME/Library/Caches"
    clean_directory "临时文件" "/tmp" "/private/var/tmp"
    clean_ds_store
    clean_trash
    
    # 完整清理
    if [[ "$CLEAN_ALL" == true ]]; then
        echo -e "\n${BOLD}${MAGENTA}=== 开发工具缓存 ===${NC}"
        clean_xcode
        clean_homebrew
        clean_node_caches
        clean_pip
        # Docker 跳过（用户使用远程 Docker 服务器）
        clean_ios_backups
        show_snapshots
    fi
    
    # 显示总结
    echo -e "\n${BOLD}${CYAN}════════════════════════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}📊 扫描结果汇总${NC}"
    echo -e "${BOLD}${CYAN}════════════════════════════════════════════════════════════════════════════════${NC}"
    echo -e "总计可清理: ${YELLOW}$(format_size $TOTAL_SIZE)${NC} (${TOTAL_FILES} 个文件)"
    
    if [[ "$DRY_RUN" == true ]]; then
        echo ""
        echo -e "${YELLOW}💡 提示: 使用 './cleanup_macos.sh --clean' 执行清理${NC}"
        echo -e "${YELLOW}        使用 './cleanup_macos.sh --clean --all' 执行完整清理${NC}"
    else
        echo ""
        echo -e "${GREEN}✅ 清理完成！${NC}"
        echo -e "释放前可用空间: $(df -h / | awk 'NR==2 {print $4}')"
    fi
    
    echo -e "${BOLD}${CYAN}════════════════════════════════════════════════════════════════════════════════${NC}"
}

main "$@"
