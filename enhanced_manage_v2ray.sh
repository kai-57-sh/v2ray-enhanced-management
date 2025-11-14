#!/bin/bash

# V2Ray 增强管理脚本
# 支持节点选择、动态监控、交互模式
# 作者: V2Ray 配置助手
# 版本: 2.0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
V2RAY_BIN="${SCRIPT_DIR}/v2ray"
CONFIG_FILE="${SCRIPT_DIR}/client_config.json"
LOG_FILE="${SCRIPT_DIR}/v2ray.log"
PID_FILE="${SCRIPT_DIR}/v2ray.pid"
SELECTED_NODE_FILE="${SCRIPT_DIR}/selected_node.txt"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${WHITE}==================================${NC}"
    echo -e "${WHITE}$1${NC}"
    echo -e "${WHITE}==================================${NC}"
}

# 节点列表
declare -A NODES=(
    ["hk-main"]="香港主节点 (推荐) - cn2.mlinuu.top:3503"
    ["hk-iepl1"]="香港IEPL1 - oc.462371482.xyz:3504"
    ["hk-iepl2"]="香港IEPL2 - oc.462371482.xyz:3503"
    ["kr-iepl"]="韩国IEPL - oc.462371482.xyz:3508"
    ["us-smart"]="美国智能 - oc.462371482.xyz:10006"
    ["us-iepl"]="美国IEPL - oc.462371482.xyz:3505"
    ["au-node"]="澳大利亚 - oc.462371482.xyz:7006"
    ["jp-iepl1"]="日本IEPL1 - oc.462371482.xyz:3502"
    ["jp-iepl2"]="日本IEPL2 - ocean.iepl.mlinuu.top:3500"
    ["tw-xj"]="台湾新疆 - xj-tw-ocean.mlinuu.top:777"
    ["sg-iepl"]="新加坡IEPL - oc.462371482.xyz:3506"
    ["sg-netflix"]="新加坡Netflix - oc.462371482.xyz:7002"
    ["sg-iepl2"]="新加坡IEPL2 - oc.462371482.xyz:7003"
    ["tw-smart"]="台湾智能 - oc.462371482.xyz:10008"
    ["tw-iepl"]="台湾IEPL - oc.462371482.xyz:3507"
    ["ru-smart"]="俄罗斯智能 - oc.462371482.xyz:10010"
    ["tr-node"]="土耳其 - oc.462371482.xyz:3006"
)

# 检查服务状态
check_status() {
    if [ -f "$PID_FILE" ]; then
        PID=$(cat "$PID_FILE")
        if ps -p "$PID" > /dev/null 2>&1; then
            return 0  # 服务运行中
        else
            rm -f "$PID_FILE"
            return 1  # PID文件存在但进程不存在
        fi
    else
        return 1  # PID文件不存在
    fi
}

# 显示节点选择菜单
show_node_menu() {
    print_header "V2Ray 节点选择"
    echo -e "${CYAN}请选择要使用的代理节点:${NC}"
    echo ""

    local count=1
    # 按地区分组显示
    echo -e "${YELLOW}🇭🇰 香港节点:${NC}"
    for tag in hk-main hk-iepl1 hk-iepl2; do
        if [[ -v NODES[$tag] ]]; then
            echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
            ((count++))
        fi
    done
    echo ""

    echo -e "${YELLOW}🇺🇸 美国节点:${NC}"
    for tag in us-smart us-iepl; do
        if [[ -v NODES[$tag] ]]; then
            echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
            ((count++))
        fi
    done
    echo ""

    echo -e "${YELLOW}🇯🇵 日本节点:${NC}"
    for tag in jp-iepl1 jp-iepl2; do
        if [[ -v NODES[$tag] ]]; then
            echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
            ((count++))
        fi
    done
    echo ""

    echo -e "${YELLOW}🇸🇬 新加坡节点:${NC}"
    for tag in sg-iepl sg-netflix sg-iepl2; do
        if [[ -v NODES[$tag] ]]; then
            echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
            ((count++))
        fi
    done
    echo ""

    echo -e "${YELLOW}🇹🇼 台湾节点:${NC}"
    for tag in tw-xj tw-smart tw-iepl; do
        if [[ -v NODES[$tag] ]]; then
            echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
            ((count++))
        fi
    done
    echo ""

    echo -e "${YELLOW}🌍 其他节点:${NC}"
    local other_nodes=()
    for tag in kr-iepl au-node ru-smart tr-node; do
        if [[ -v NODES[$tag] ]]; then
            other_nodes+=("$tag")
        fi
    done

    for tag in "${other_nodes[@]}"; do
        echo -e "  ${GREEN}$count)${NC} ${NODES[$tag]}"
        ((count++))
    done
    echo ""

    echo -e "${YELLOW}特殊选项:${NC}"
    echo -e "  ${GREEN}$count)${NC} 自动选择最佳节点"
    ((count++))
    echo -e "  ${GREEN}$count)${NC} 返回主菜单"
    echo ""
}

# 获取节点标签
get_node_tag() {
    local choice=$1
    local tags_array=()

    # 按菜单顺序收集所有节点标签
    local order_tags=(
        "hk-main" "hk-iepl1" "hk-iepl2"
        "us-smart" "us-iepl"
        "jp-iepl1" "jp-iepl2"
        "sg-iepl" "sg-netflix" "sg-iepl2"
        "tw-xj" "tw-smart" "tw-iepl"
        "kr-iepl" "au-node" "ru-smart" "tr-node"
    )

    # 过滤存在的节点
    for tag in "${order_tags[@]}"; do
        if [[ -v NODES[$tag] ]]; then
            tags_array+=("$tag")
        fi
    done

    # 处理选项
    local total_nodes=${#tags_array[@]}

    if [ "$choice" -le "$total_nodes" ]; then
        # 返回选中的节点标签
        local index=$((choice - 1))
        echo "${tags_array[$index]}"
    elif [ "$choice" -eq $((total_nodes + 1)) ]; then
        # 自动选择最佳节点
        echo "auto"
    else
        echo ""
    fi
}

# 修改配置文件的默认节点
change_default_node() {
    local node_tag=$1

    if [ "$node_tag" = "auto" ]; then
        # 自动选择最佳节点（根据测试结果选择香港主节点）
        node_tag="hk-main"
        print_info "自动选择最佳节点: ${NODES[$node_tag]}"
    fi

    print_info "修改默认节点为: ${NODES[$node_tag]}"

    # 备份原配置文件
    cp "$CONFIG_FILE" "${CONFIG_FILE}.backup"

    # 修改配置文件中的路由规则
    sed -i "s/\"outboundTag\": \"hk-main\"/\"outboundTag\": \"$node_tag\"/g" "$CONFIG_FILE"
    sed -i "s/\"outboundTag\": \"us-smart\"/\"outboundTag\": \"$node_tag\"/g" "$CONFIG_FILE"

    # 保存选择的节点
    echo "$node_tag" > "$SELECTED_NODE_FILE"

    print_success "默认节点已修改"
}

# 显示节点选择界面
node_selection_menu() {
    while true; do
        clear
        show_node_menu

        # 显示当前选择的节点
        if [ -f "$SELECTED_NODE_FILE" ]; then
            current_node=$(cat "$SELECTED_NODE_FILE")
            if [[ -v NODES[$current_node] ]]; then
                echo -e "${CYAN}当前选择: ${NODES[$current_node]}${NC}"
            fi
        fi

        echo -ne "${YELLOW}请输入选项 (1-$(( ${#NODES[@]} + 2 ))): ${NC}"
        read -r choice

        case "$choice" in
            [0-9]*)
                node_tag=$(get_node_tag "$choice")
                if [ -n "$node_tag" ] && [[ "$choice" -le $((${#NODES[@]} + 2)) ]]; then
                    if [ "$choice" -eq $((${#NODES[@]} + 2)) ]; then
                        break  # 返回主菜单
                    else
                        change_default_node "$node_tag"
                        echo -ne "${YELLOW}按回车继续...${NC}"
                        read -r
                        break
                    fi
                else
                    print_error "无效的选项，请重新选择"
                    sleep 1
                fi
                ;;
            *)
                print_error "无效的输入，请输入数字"
                sleep 1
                ;;
        esac
    done
}

# 显示实时状态
show_live_status() {
    while true; do
        clear
        print_header "V2Ray 实时监控"

        # 显示当前时间
        echo -e "${CYAN}当前时间: $(date '+%Y-%m-%d %H:%M:%S')${NC}"
        echo ""

        if check_status; then
            PID=$(cat "$PID_FILE")
            echo -e "${GREEN}✅ V2Ray 运行状态: 正常${NC}"
            echo -e "   进程ID: $PID"
            echo -e "   运行时长: $(ps -p "$PID" -o etime= | tr -d ' ')"

            # 显示选择的节点
            if [ -f "$SELECTED_NODE_FILE" ]; then
                current_node=$(cat "$SELECTED_NODE_FILE")
                if [[ -v NODES[$current_node] ]]; then
                    echo -e "${BLUE}🌐 当前节点: ${NODES[$current_node]}${NC}"
                fi
            fi

            # 显示代理端口
            echo -e "${YELLOW}🔌 代理端口:${NC}"
            echo -e "   SOCKS5: 127.0.0.1:1080"
            echo -e "   HTTP:   127.0.0.1:8080"

            # 显示网络连接统计
            local connections=$(netstat -an 2>/dev/null | grep ":1080" | wc -l)
            echo -e "${PURPLE}📊 活动连接: $connections${NC}"

            # 显示资源使用情况
            if command -v ps > /dev/null; then
                echo -e "${CYAN}💻 资源使用:${NC}"
                ps -p "$PID" -o %cpu,%mem 2>/dev/null | tail -1 | awk '{printf "   CPU: %.1f%%, 内存: %.1f%%\n", $1, $2}'
            fi

        else
            echo -e "${RED}❌ V2Ray 运行状态: 已停止${NC}"
        fi

        echo ""
        echo -e "${WHITE}控制选项:${NC}"
        echo -e "  ${GREEN}enter${NC} - 主菜单"
        echo -e "  ${GREEN}r${NC}     - 重启服务"
        echo -e "  ${GREEN}s${NC}     - 停止服务"
        echo -e "  ${GREEN}n${NC}     - 切换节点"
        echo -e "  ${GREEN}l${NC}     - 查看日志"
        echo -e "  ${GREEN}t${NC}     - 测试连接"
        echo -e "  ${RED}q/exit/x${NC} - 退出程序"
        echo ""

        # 等待用户输入，带超时自动刷新
        echo -ne "${YELLOW}输入命令 (5秒后自动刷新): ${NC}"
        read -t 5 -n 1 input

        case "$input" in
            "")
                # 超时，继续循环
                ;;
            $'\n' | "")
                show_main_menu
                break
                ;;
            "r" | "R")
                print_info "重启V2Ray服务..."
                stop_service
                sleep 1
                start_service
                echo -ne "${YELLOW}按回车继续监控...${NC}"
                read -r
                ;;
            "s" | "S")
                print_info "停止V2Ray服务..."
                stop_service
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "n" | "N")
                node_selection_menu
                if check_status; then
                    print_info "重启服务以应用新节点..."
                    stop_service
                    sleep 1
                    start_service
                fi
                echo -ne "${YELLOW}按回车继续监控...${NC}"
                read -r
                ;;
            "l" | "L")
                show_logs
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "t" | "T")
                test_connection
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "q" | "Q" | "x" | "X" | "exit" | "quit")
                print_info "退出监控模式"
                return 0
                ;;
        esac
    done
}

# 启动服务
start_service() {
    if check_status; then
        print_warning "V2Ray 服务已在运行中 (PID: $(cat $PID_FILE))"
        return 0
    fi

    if [ ! -f "$V2RAY_BIN" ]; then
        print_error "V2Ray 二进制文件不存在: $V2RAY_BIN"
        return 1
    fi

    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "配置文件不存在: $CONFIG_FILE"
        return 1
    fi

    # 测试配置文件
    print_info "测试配置文件..."
    if ! "$V2RAY_BIN" test -config "$CONFIG_FILE" > /dev/null 2>&1; then
        print_error "配置文件测试失败"
        return 1
    fi

    # 启动服务
    print_info "启动 V2Ray 服务..."
    nohup "$V2RAY_BIN" run -config "$CONFIG_FILE" > "$LOG_FILE" 2>&1 &
    PID=$!
    echo $PID > "$PID_FILE"

    sleep 2

    if check_status; then
        print_success "V2Ray 服务启动成功 (PID: $PID)"
        print_info "代理端口: 127.0.0.1:1080"
        print_info "日志文件: $LOG_FILE"
        return 0
    else
        print_error "V2Ray 服务启动失败"
        if [ -f "$LOG_FILE" ]; then
            print_error "错误信息:"
            tail -10 "$LOG_FILE"
        fi
        return 1
    fi
}

# 停止服务
stop_service() {
    if ! check_status; then
        print_warning "V2Ray 服务未运行"
        return 0
    fi

    PID=$(cat "$PID_FILE")
    print_info "停止 V2Ray 服务 (PID: $PID)..."

    if kill "$PID" 2>/dev/null; then
        sleep 2
        if kill -0 "$PID" 2>/dev/null; then
            print_warning "正常停止失败，强制终止进程..."
            kill -9 "$PID" 2>/dev/null
        fi
    fi

    rm -f "$PID_FILE"
    print_success "V2Ray 服务已停止"
}

# 重启服务
restart_service() {
    print_info "重启 V2Ray 服务..."
    stop_service
    sleep 2
    start_service
}

# 查看状态
show_status() {
    print_header "V2Ray 服务状态"

    if check_status; then
        PID=$(cat "$PID_FILE")
        echo -e "状态: ${GREEN}运行中${NC}"
        echo "进程ID: $PID"

        # 显示进程信息
        if command -v ps > /dev/null; then
            echo "进程信息:"
            ps -p "$PID" -o pid,ppid,cmd,etime,pcpu,pmem 2>/dev/null || echo "无法获取进程信息"
        fi

        # 检查端口
        echo ""
        echo "端口监听状态:"
        if command -v netstat > /dev/null; then
            netstat -tlnp 2>/dev/null | grep -E "(1080|8080)" || echo "未找到监听端口"
        elif command -v ss > /dev/null; then
            ss -tlnp 2>/dev/null | grep -E "(1080|8080)" || echo "未找到监听端口"
        fi

        # 显示当前节点
        if [ -f "$SELECTED_NODE_FILE" ]; then
            current_node=$(cat "$SELECTED_NODE_FILE")
            if [[ -v NODES[$current_node] ]]; then
                echo ""
                echo -e "${BLUE}🌐 当前节点: ${NODES[$current_node]}${NC}"
            fi
        fi
    else
        echo -e "状态: ${RED}未运行${NC}"
    fi

    echo ""
    echo "配置文件: $CONFIG_FILE"
    echo "日志文件: $LOG_FILE"
    echo "PID文件: $PID_FILE"
}

# 查看日志
show_logs() {
    if [ ! -f "$LOG_FILE" ]; then
        print_warning "日志文件不存在: $LOG_FILE"
        return 1
    fi

    print_header "V2Ray 日志 (最后 50 行)"
    tail -50 "$LOG_FILE"
}

# 测试连接
test_connection() {
    if ! check_status; then
        print_error "V2Ray 服务未运行，请先启动服务"
        return 1
    fi

    print_info "测试代理连接..."

    # 测试本地代理端口
    if command -v curl > /dev/null; then
        print_info "测试 SOCKS5 代理连接..."
        if curl -x socks5://127.0.0.1:1080 -s --connect-timeout 10 -I https://www.google.com > /dev/null 2>&1; then
            print_success "SOCKS5 代理连接正常"

            # 获取外部IP
            local external_ip=$(curl -x socks5://127.0.0.1:1080 -s --connect-timeout 5 "https://httpbin.org/ip" 2>/dev/null | grep -o '"origin": "[^"]*"' | cut -d'"' -f4)
            if [ -n "$external_ip" ]; then
                print_info "外部IP: $external_ip"
            fi
        else
            print_error "SOCKS5 代理连接失败"
        fi

        print_info "测试直连..."
        if curl -s --connect-timeout 5 -I https://www.baidu.com > /dev/null 2>&1; then
            print_success "网络直连正常"
        else
            print_warning "网络直连可能存在问题"
        fi
    else
        print_warning "curl 命令不存在，无法测试连接"
    fi
}

# 运行节点测试
run_node_test() {
    if [ -f "${SCRIPT_DIR}/test_nodes.sh" ]; then
        print_info "运行节点连通性测试..."
        "${SCRIPT_DIR}/test_nodes.sh" --fast
    else
        print_error "节点测试脚本不存在"
    fi
}

# 显示帮助
show_help() {
    print_header "V2Ray 增强管理脚本"
    echo "用法: $0 [命令]"
    echo ""
    echo "命令:"
    echo "  start       启动 V2Ray 服务"
    echo "  stop        停止 V2Ray 服务"
    echo "  restart     重启 V2Ray 服务"
    echo "  status      显示服务状态"
    echo "  logs        显示日志信息"
    echo "  test        测试代理连接"
    echo "  nodes       运行节点测试"
    echo "  monitor     进入实时监控模式"
    echo "  menu        显示交互菜单"
    echo "  help        显示帮助信息"
    echo ""
    echo "交互模式选项:"
    echo "  选择节点    - 切换代理节点"
    echo "  启动服务    - 启动V2Ray服务"
    echo "  停止服务    - 停止V2Ray服务"
    echo "  重启服务    - 重启V2Ray服务"
    echo "  查看状态    - 显示运行状态"
    echo "  查看日志    - 显示服务日志"
    echo "  测试连接    - 测试代理连接"
    echo "  节点测试    - 测试所有节点"
    echo "  实时监控    - 动态状态监控"
    echo "  退出程序    - 退出管理脚本"
    echo ""
    echo "示例:"
    echo "  $0              # 启动交互菜单"
    echo "  $0 start        # 直接启动服务"
    echo "  $0 monitor      # 进入监控模式"
}

# 显示主菜单
show_main_menu() {
    while true; do
        clear
        print_header "V2Ray 增强管理面板"

        # 显示服务状态
        if check_status; then
            echo -e "服务状态: ${GREEN}🟢 运行中${NC}"
            if [ -f "$SELECTED_NODE_FILE" ]; then
                current_node=$(cat "$SELECTED_NODE_FILE")
                if [[ -v NODES[$current_node] ]]; then
                    echo -e "当前节点: ${BLUE}${NODES[$current_node]}${NC}"
                fi
            fi
        else
            echo -e "服务状态: ${RED}🔴 已停止${NC}"
        fi

        echo ""
        echo -e "${WHITE}主菜单:${NC}"
        echo -e "  ${GREEN}1)${NC} 启动服务"
        echo -e "  ${GREEN}2)${NC} 停止服务"
        echo -e "  ${GREEN}3)${NC} 重启服务"
        echo -e "  ${GREEN}4)${NC} 选择节点"
        echo -e "  ${GREEN}5)${NC} 查看状态"
        echo -e "  ${GREEN}6)${NC} 查看日志"
        echo -e "  ${GREEN}7)${NC} 测试连接"
        echo -e "  ${GREEN}8)${NC} 节点测试"
        echo -e "  ${GREEN}9)${NC} 实时监控"
        echo -e "  ${GREEN}0)${NC} 退出程序"
        echo ""

        echo -ne "${YELLOW}请选择操作 (0-9): ${NC}"
        read -r choice

        case "$choice" in
            "1")
                start_service
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "2")
                stop_service
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "3")
                restart_service
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "4")
                node_selection_menu
                ;;
            "5")
                show_status
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "6")
                show_logs
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "7")
                test_connection
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "8")
                run_node_test
                echo -ne "${YELLOW}按回车继续...${NC}"
                read -r
                ;;
            "9")
                show_live_status
                ;;
            "0" | "q" | "Q" | "exit" | "quit")
                print_info "感谢使用 V2Ray 管理脚本！"
                exit 0
                ;;
            *)
                print_error "无效的选项，请重新选择"
                sleep 1
                ;;
        esac
    done
}

# 主函数
main() {
    case "${1:-}" in
        start)
            start_service
            ;;
        stop)
            stop_service
            ;;
        restart)
            restart_service
            ;;
        status)
            show_status
            ;;
        logs)
            show_logs
            ;;
        test)
            test_connection
            ;;
        nodes)
            run_node_test
            ;;
        monitor)
            show_live_status
            ;;
        menu|"")
            show_main_menu
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            echo "错误: 未知命令 '$1'"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

# 检查是否在正确的目录
if [ ! -f "$CONFIG_FILE" ]; then
    print_error "找不到配置文件 $CONFIG_FILE"
    echo "请确保在v2ray_core目录下运行此脚本"
    exit 1
fi

# 检查V2Ray可执行文件
if [ ! -f "$V2RAY_BIN" ]; then
    print_error "找不到V2Ray可执行文件"
    exit 1
fi

# 运行主函数
main "$@"