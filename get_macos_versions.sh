#!/bin/bash
#
# get_macos_versions.sh
# 获取 macOS 版本信息和 pkg 下载地址（包括 Beta 版本）
#
# 使用方法:
#   ./get_macos_versions.sh              # 获取所有可用版本
#   ./get_macos_versions.sh --json       # JSON 格式输出
#   ./get_macos_versions.sh --help       # 显示帮助信息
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

# Apple Software Update Catalog URLs
CATALOG_URLS=(
    # 正式版
    "https://swscan.apple.com/content/catalogs/others/index-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
    # 公测版 (PublicSeed)
    "https://swscan.apple.com/content/catalogs/others/index-15seed-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
    # 开发者测试版
    "https://swscan.apple.com/content/catalogs/others/index-15beta-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
)

# 临时目录
TEMP_DIR="/tmp/macos_versions_$$"

# 清理函数
cleanup() {
    rm -rf "$TEMP_DIR" 2>/dev/null || true
}
trap cleanup EXIT

# 打印帮助信息
print_help() {
    echo -e "${BOLD}macOS 版本信息获取工具${NC}"
    echo ""
    echo "使用方法:"
    echo "  $0 [选项]"
    echo ""
    echo "选项:"
    echo "  --json, -j      以 JSON 格式输出"
    echo "  --help, -h      显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0              # 获取所有可用版本和下载地址"
    echo "  $0 --json       # JSON 格式输出"
}

# 打印信息
info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

# 获取当前系统版本
get_current_version() {
    echo -e "\n${BOLD}${CYAN}=== 当前系统信息 ===${NC}"
    echo -e "macOS 版本: ${GREEN}$(sw_vers -productVersion)${NC}"
    echo -e "构建版本:   ${GREEN}$(sw_vers -buildVersion)${NC}"
    echo -e "产品名称:   ${GREEN}$(sw_vers -productName)${NC}"
    
    local hw_model
    hw_model=$(sysctl -n hw.model 2>/dev/null || echo "未知")
    echo -e "硬件型号:   ${GREEN}${hw_model}${NC}"
}

# 下载并解析所有 catalogs
fetch_and_parse_catalogs() {
    local output_mode="${1:-table}"
    
    mkdir -p "$TEMP_DIR"
    
    info "正在获取 Apple Software Update Catalogs..."
    
    # 下载所有 catalogs
    local catalog_count=0
    for i in "${!CATALOG_URLS[@]}"; do
        local url="${CATALOG_URLS[$i]}"
        local catalog_file="$TEMP_DIR/catalog_$i.plist"
        
        if curl -s -f -o "$catalog_file" "$url" 2>/dev/null; then
            ((catalog_count++)) || true
        fi
    done
    
    if [[ $catalog_count -eq 0 ]]; then
        error "无法获取任何 Apple Software Update Catalog"
        return 1
    fi
    
    success "成功获取 $catalog_count 个 catalog"
    info "正在解析 macOS 安装程序..."
    
    # 使用 Python 解析并获取版本信息
    python3 << 'PYTHON_SCRIPT' - "$TEMP_DIR" "$output_mode"
import sys
import os
import plistlib
import json
import re
import urllib.request
from datetime import datetime
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor, as_completed

temp_dir = sys.argv[1]
output_mode = sys.argv[2]

# macOS 版本名称映射
VERSION_NAMES = {
    '10.9': 'Mavericks',
    '10.10': 'Yosemite',
    '10.11': 'El Capitan',
    '10.12': 'Sierra',
    '10.13': 'High Sierra',
    '10.14': 'Mojave',
    '10.15': 'Catalina',
    '10.16': 'Big Sur',
    '11': 'Big Sur',
    '12': 'Monterey',
    '13': 'Ventura',
    '14': 'Sonoma',
    '15': 'Sequoia',
    '26': 'Tahoe',
}

def get_version_name(version):
    """根据版本号获取 macOS 名称"""
    if not version:
        return 'Unknown'
    major = version.split('.')[0]
    if major in VERSION_NAMES:
        return VERSION_NAMES[major]
    if version.startswith('10.'):
        minor = '.'.join(version.split('.')[:2])
        if minor in VERSION_NAMES:
            return VERSION_NAMES[minor]
    return 'Unknown'

def get_dist_info(dist_url):
    """从 Distribution 文件获取版本信息"""
    try:
        with urllib.request.urlopen(dist_url, timeout=15) as response:
            content = response.read().decode('utf-8', errors='ignore')
            
            version = None
            build = None
            name = None
            is_beta = False
            
            # 新格式 (Big Sur+): versStr="26.2" 在 choice 元素中
            vers_match = re.search(r'versStr="([^"]+)"', content)
            if vers_match and vers_match.group(1) != 'SU_VERS':
                version = vers_match.group(1)
            
            # 新格式: title>macOS Tahoe<
            title_match = re.search(r'<title>([^<]+)</title>', content)
            if title_match:
                title = title_match.group(1)
                if title not in ['SU_TITLE'] and 'macOS' in title:
                    name = title
            
            # 新格式: pkg-ref id="InstallAssistant" version="25.2.56"
            build_match = re.search(r'pkg-ref id="InstallAssistant"[^>]*version="([^"]+)"', content)
            if build_match:
                build = build_match.group(1)
            
            # 旧格式 - 从 pkg-ref 的 version 属性提取版本号
            # 格式如: version="10.15.7.0.0.1604077749"
            if not version:
                # 查找 pkg-ref 标签中的 version 属性
                pkg_versions = re.findall(r'<pkg-ref[^>]*version="(\d+\.\d+(?:\.\d+)?)', content)
                for v in pkg_versions:
                    # 找到有效的 macOS 版本号
                    if v.startswith('10.') or (v.split('.')[0].isdigit() and int(v.split('.')[0]) >= 11):
                        version = v
                        break
            
            # 旧格式: <auxinfo> 中的 BUILD
            if not build:
                auxinfo_build = re.search(r'<key>BUILD</key>\s*<string>([^<]+)</string>', content, re.DOTALL)
                if auxinfo_build:
                    build = auxinfo_build.group(1)
            
            # 尝试从 SUBBUNDLE tag 获取名称
            if not name:
                tag_match = re.search(r'SUBBUNDLE:com\.apple\.InstallAssistant\.(\w+)', content, re.IGNORECASE)
                if tag_match:
                    name = 'macOS ' + tag_match.group(1)
            
            # 检测是否是 Beta
            if 'beta' in content.lower() or 'seed' in content.lower():
                is_beta = True
            
            # 如果有版本但没有名称，根据版本号推断
            if version and not name:
                name = 'macOS ' + get_version_name(version)
            
            return {
                'version': version,
                'name': name,
                'build': build,
                'is_beta': is_beta
            }
    except Exception as e:
        return None

def size_to_human(size_bytes):
    """转换字节为人类可读格式"""
    if size_bytes >= 1024 * 1024 * 1024:
        return f"{size_bytes / (1024*1024*1024):.1f} GB"
    elif size_bytes >= 1024 * 1024:
        return f"{size_bytes / (1024*1024):.1f} MB"
    else:
        return f"{size_bytes / 1024:.1f} KB"

# 收集所有产品
all_products = {}

catalog_files = list(Path(temp_dir).glob('catalog_*.plist'))
for catalog_file in catalog_files:
    try:
        with open(catalog_file, 'rb') as f:
            catalog = plistlib.load(f)
        for pid, pinfo in catalog.get('Products', {}).items():
            if pid not in all_products:
                all_products[pid] = pinfo
    except Exception:
        continue

print(f"\033[34m[INFO]\033[0m 共找到 {len(all_products)} 个产品，正在筛选 macOS 安装程序...", file=sys.stderr)

# 筛选 macOS 安装程序
macos_installers = []

for pid, pinfo in all_products.items():
    packages = pinfo.get('Packages', [])
    
    # 查找完整的 macOS 安装包 (> 5GB)
    main_pkg = None
    
    for pkg in packages:
        url = pkg.get('URL', '')
        size = pkg.get('Size', 0)
        
        if ('InstallAssistant.pkg' in url or 'InstallESDDmg.pkg' in url) and size > 5 * 1024 * 1024 * 1024:
            main_pkg = {
                'url': url,
                'size': size,
                'size_human': size_to_human(size),
                'type': 'InstallAssistant.pkg' if 'InstallAssistant.pkg' in url else 'InstallESDDmg.pkg'
            }
            break
    
    if not main_pkg:
        continue
    
    # 获取 Distribution URL
    dist = pinfo.get('Distributions', {})
    dist_url = dist.get('English') or (list(dist.values())[0] if dist else None)
    
    # 获取发布日期
    post_date = pinfo.get('PostDate')
    if isinstance(post_date, datetime):
        post_date_str = post_date.strftime('%Y-%m-%d')
    else:
        post_date_str = str(post_date)[:10] if post_date else 'Unknown'
    
    macos_installers.append({
        'product_id': pid,
        'post_date': post_date_str,
        'main_pkg': main_pkg,
        'dist_url': dist_url,
    })

print(f"\033[34m[INFO]\033[0m 找到 {len(macos_installers)} 个 macOS 安装程序，正在获取版本信息...", file=sys.stderr)

# 并行获取版本信息
def fetch_version(installer):
    if installer['dist_url']:
        info = get_dist_info(installer['dist_url'])
        if info:
            installer.update(info)
    return installer

with ThreadPoolExecutor(max_workers=10) as executor:
    futures = [executor.submit(fetch_version, inst) for inst in macos_installers]
    macos_installers = [f.result() for f in as_completed(futures)]

# 排序 (按版本号降序)
def version_key(inst):
    ver = inst.get('version', '0')
    if not ver:
        return (0, 0, 0, 0)
    parts = ver.replace('.', ' ').split()
    result = []
    for p in parts[:4]:
        try:
            result.append(int(p))
        except ValueError:
            result.append(0)
    while len(result) < 4:
        result.append(0)
    return tuple(result)

macos_installers.sort(key=version_key, reverse=True)

# 输出结果
if output_mode == 'json':
    output_data = []
    for inst in macos_installers:
        entry = {
            'version': inst.get('version', 'Unknown'),
            'name': inst.get('name', 'Unknown'),
            'build': inst.get('build', 'N/A'),
            'is_beta': inst.get('is_beta', False),
            'post_date': inst['post_date'],
            'product_id': inst['product_id'],
            'download_url': inst['main_pkg']['url'],
            'size': inst['main_pkg']['size_human'],
            'size_bytes': inst['main_pkg']['size'],
        }
        output_data.append(entry)
    print(json.dumps(output_data, indent=2, ensure_ascii=False))
else:
    # 分离正式版和 Beta 版
    release_versions = [i for i in macos_installers if not i.get('is_beta', False)]
    beta_versions = [i for i in macos_installers if i.get('is_beta', False)]
    
    print(f"\n\033[1;36m{'='*120}\033[0m")
    print(f"\033[1;32m正式版本 (Release) - 共 {len(release_versions)} 个\033[0m")
    print(f"\033[1;36m{'='*120}\033[0m\n")
    
    for inst in release_versions:
        version = inst.get('version') or 'Unknown'
        name = inst.get('name') or 'macOS ' + get_version_name(version)
        build = inst.get('build') or 'N/A'
        
        print(f"\033[1;32m▶ {name} {version}\033[0m")
        print(f"  构建版本:   {build}")
        print(f"  Product ID: {inst['product_id']}")
        print(f"  发布日期:   {inst['post_date']}")
        print(f"  文件大小:   {inst['main_pkg']['size_human']}")
        print(f"  \033[1;33m下载链接:\033[0m")
        print(f"    {inst['main_pkg']['url']}")
        print()
    
    if beta_versions:
        print(f"\n\033[1;36m{'='*120}\033[0m")
        print(f"\033[1;35mBeta 版本 - 共 {len(beta_versions)} 个\033[0m")
        print(f"\033[1;36m{'='*120}\033[0m\n")
        
        for inst in beta_versions:
            version = inst.get('version') or 'Unknown'
            name = inst.get('name') or 'macOS ' + get_version_name(version)
            build = inst.get('build') or 'N/A'
            
            print(f"\033[1;35m▶ {name} {version} Beta\033[0m")
            print(f"  构建版本:   {build}")
            print(f"  Product ID: {inst['product_id']}")
            print(f"  发布日期:   {inst['post_date']}")
            print(f"  文件大小:   {inst['main_pkg']['size_human']}")
            print(f"  \033[1;33m下载链接:\033[0m")
            print(f"    {inst['main_pkg']['url']}")
            print()
    
    print(f"\033[1;36m{'='*120}\033[0m")
    print(f"\033[1m总计: {len(macos_installers)} 个版本 ({len(release_versions)} 正式版, {len(beta_versions)} Beta版)\033[0m")
    print(f"\033[1;36m{'='*120}\033[0m")

PYTHON_SCRIPT
}

# 主函数
main() {
    local json_output=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --json|-j)
                json_output=true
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
    
    if ! $json_output; then
        echo -e "${BOLD}${GREEN}"
        echo "╔════════════════════════════════════════════════════════════════════════════════╗"
        echo "║              macOS 版本信息及下载地址获取工具                                  ║"
        echo "║                    (包括正式版和 Beta 版本)                                    ║"
        echo "╚════════════════════════════════════════════════════════════════════════════════╝"
        echo -e "${NC}"
        
        get_current_version
        echo ""
    fi
    
    if $json_output; then
        fetch_and_parse_catalogs "json"
    else
        fetch_and_parse_catalogs "table"
        
        echo -e "\n${BOLD}${CYAN}=== 使用提示 ===${NC}"
        echo "• 使用 curl 或 wget 下载 InstallAssistant.pkg/InstallESDDmg.pkg"
        echo "  例如: curl -O <下载链接>"
        echo "• 下载完成后双击 .pkg 文件可安装完整的 macOS 安装器到 /Applications"
        echo "• 也可使用: sudo softwareupdate --fetch-full-installer --full-installer-version <版本号>"
        echo ""
    fi
}

main "$@"
