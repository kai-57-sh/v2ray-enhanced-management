#!/bin/bash

# V2Ray 节点连接测试脚本
# 测试所有代理节点的连接性和延迟

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/client_config.json"
TEST_URL="https://www.google.com"
TIMEOUT=10

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 节点列表
declare -A NODES=(
    ["hk-main"]="香港主节点 - cn2.mlinuu.top:3503"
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

# 创建临时配置文件函数
create_temp_config() {
    local node_tag=$1
    local temp_file="${SCRIPT_DIR}/temp_${node_tag}.json"

    # 复制主配置文件
    cp "$CONFIG_FILE" "$temp_file"

    # 修改路由规则，将所有流量指向指定节点
    sed -i "s/\"outboundTag\": \"hk-main\"/\"outboundTag\": \"$node_tag\"/g" "$temp_file"
    sed -i "s/\"outboundTag\": \"us-smart\"/\"outboundTag\": \"$node_tag\"/g" "$temp_file"

    echo "$temp_file"
}

# 测试单个节点
test_node() {
    local node_tag=$1
    local node_name=$2

    echo -e "${BLUE}测试节点: ${node_name}${NC}"

    # 创建临时配置文件
    local temp_config=$(create_temp_config "$node_tag")

    # 停止现有服务
    pkill -f "v2ray.*config" 2>/dev/null
    sleep 2

    # 启动V2Ray服务使用临时配置
    nohup ./v2ray run -config "$temp_config" > /tmp/v2ray_test.log 2>&1 &
    local v2ray_pid=$!
    sleep 3

    # 测试连接
    local start_time=$(date +%s%3N)
    if curl -x socks5://127.0.0.1:1080 -s --connect-timeout $TIMEOUT -I "$TEST_URL" > /dev/null 2>&1; then
        local end_time=$(date +%s%3N)
        local latency=$((end_time - start_time))

        if [ $latency -lt 1000 ]; then
            echo -e "  ${GREEN}✅ 连接成功 - 延迟: ${latency}ms${NC}"
        else
            echo -e "  ${GREEN}✅ 连接成功 - 延迟: ${latency}ms${NC}"
        fi

        # 获取IP信息
        local ip_info=$(curl -x socks5://127.0.0.1:1080 -s --connect-timeout 5 "https://httpbin.org/ip" 2>/dev/null | grep -o '"origin": "[^"]*"' | cut -d'"' -f4)
        if [ -n "$ip_info" ]; then
            echo -e "  ${BLUE}🌐 IP: $ip_info${NC}"
        fi

        echo "$node_tag|$node_name|SUCCESS|$latency|$ip_info" >> /tmp/node_results.txt

    else
        echo -e "  ${RED}❌ 连接失败${NC}"
        echo "$node_tag|$node_name|FAILED|-|-" >> /tmp/node_results.txt
    fi

    # 清理
    kill $v2ray_pid 2>/dev/null
    rm -f "$temp_config"
    sleep 1
}

# 显示帮助信息
show_help() {
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help     显示帮助信息"
    echo "  -f, --fast     快速测试模式（超时5秒）"
    echo "  -v, --verbose  详细模式"
    echo ""
    echo "示例:"
    echo "  $0              # 完整测试"
    echo "  $0 --fast       # 快速测试"
}

# 主测试函数
main() {
    local fast_mode=false
    local verbose=false

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -f|--fast)
                fast_mode=true
                TIMEOUT=5
                shift
                ;;
            -v|--verbose)
                verbose=true
                shift
                ;;
            *)
                echo "未知参数: $1"
                show_help
                exit 1
                ;;
        esac
    done

    echo "=================================="
    echo "V2Ray 节点连接性测试"
    echo "=================================="

    if [ "$fast_mode" = true ]; then
        echo "模式: 快速测试 (超时 ${TIMEOUT}s)"
    else
        echo "模式: 完整测试 (超时 ${TIMEOUT}s)"
    fi

    echo "测试目标: $TEST_URL"
    echo "开始时间: $(date)"
    echo ""

    # 清空之前的测试结果
    > /tmp/node_results.txt

    # 统计变量
    local total_nodes=${#NODES[@]}
    local success_count=0
    local failed_count=0

    # 测试每个节点
    for node_tag in "${!NODES[@]}"; do
        test_node "$node_tag" "${NODES[$node_tag]}"

        # 读取结果更新统计
        local result=$(tail -1 /tmp/node_results.txt)
        if [[ $result == *"SUCCESS"* ]]; then
            ((success_count++))
        else
            ((failed_count++))
        fi

        echo ""
    done

    # 最终停止所有V2Ray进程
    pkill -f "v2ray.*config" 2>/dev/null

    # 显示测试结果汇总
    echo "=================================="
    echo "测试结果汇总"
    echo "=================================="
    echo "总节点数: $total_nodes"
    echo -e "成功连接: ${GREEN}$success_count${NC}"
    echo -e "连接失败: ${RED}$failed_count${NC}"
    echo "成功率: $(( success_count * 100 / total_nodes ))%"
    echo ""

    # 显示成功节点列表
    echo "✅ 成功连接的节点:"
    while IFS='|' read -r tag name status latency ip; do
        if [ "$status" = "SUCCESS" ]; then
            echo "  • $name (${latency}ms)"
        fi
    done < /tmp/node_results.txt

    if [ $failed_count -gt 0 ]; then
        echo ""
        echo "❌ 连接失败的节点:"
        while IFS='|' read -r tag name status latency ip; do
            if [ "$status" = "FAILED" ]; then
                echo "  • $name"
            fi
        done < /tmp/node_results.txt
    fi

    echo ""
    echo "详细结果已保存到: /tmp/node_results.txt"
    echo "测试完成时间: $(date)"
}

# 检查是否在正确的目录
if [ ! -f "$CONFIG_FILE" ]; then
    echo -e "${RED}错误: 找不到配置文件 $CONFIG_FILE${NC}"
    echo "请确保在v2ray_core目录下运行此脚本"
    exit 1
fi

# 检查V2Ray可执行文件
if [ ! -f "${SCRIPT_DIR}/v2ray" ]; then
    echo -e "${RED}错误: 找不到V2Ray可执行文件${NC}"
    exit 1
fi

# 运行主函数
main "$@"