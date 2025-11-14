#!/bin/bash

# V2Ray 服务管理脚本
# 作者: V2Ray 配置助手
# 版本: 1.0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
V2RAY_BIN="${SCRIPT_DIR}/v2ray"
CONFIG_FILE="${SCRIPT_DIR}/client_config.json"
LOG_FILE="${SCRIPT_DIR}/v2ray.log"
PID_FILE="${SCRIPT_DIR}/v2ray.pid"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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
    echo "=================================="
    echo "V2Ray 服务状态"
    echo "=================================="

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
    else
        echo -e "状态: ${RED}未运行${NC}"
    fi

    echo ""
    echo "配置文件: $CONFIG_FILE"
    echo "日志文件: $LOG_FILE"
    echo "PID文件: $PID_FILE"
    echo "=================================="
}

# 查看日志
show_logs() {
    if [ ! -f "$LOG_FILE" ]; then
        print_warning "日志文件不存在: $LOG_FILE"
        return 1
    fi

    echo "=================================="
    echo "V2Ray 日志 (最后 30 行)"
    echo "=================================="
    tail -30 "$LOG_FILE"
    echo "=================================="
    echo "实时查看日志: tail -f $LOG_FILE"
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

# 显示帮助
show_help() {
    echo "用法: $0 {start|stop|restart|status|logs|test|help}"
    echo ""
    echo "命令说明:"
    echo "  start   - 启动 V2Ray 服务"
    echo "  stop    - 停止 V2Ray 服务"
    echo "  restart - 重启 V2Ray 服务"
    echo "  status  - 显示服务状态"
    echo "  logs    - 显示日志信息"
    echo "  test    - 测试代理连接"
    echo "  help    - 显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start     # 启动服务"
    echo "  $0 status    # 查看状态"
    echo "  $0 logs      # 查看日志"
}

# 主函数
main() {
    case "$1" in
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

# 执行主函数
main "$@"