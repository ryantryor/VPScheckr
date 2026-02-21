#!/usr/bin/env bash
# =================================================================
#  VPScheckr - VPS 全能检测脚本 / VPS All-in-One Check Script
#  Author  : RyanTryor
#  GitHub  : https://github.com/ryantryor/vpscheckr
#  Version : v1.0.0 (based on vpscheck v3.2.0)
# =================================================================

if [[ "${BASH_VERSINFO[0]}" -lt 4 ]]; then
    echo "错误：此脚本需要 Bash 4.0 或更高版本（当前: ${BASH_VERSION}）"
    echo "CentOS 6 用户请先升级 Bash：yum install -y bash"
    exit 1
fi

VER='1.0.0'
SCRIPT_NAME="VPScheckr"
HISTORY_FILE="/tmp/.vpscheckr_history"
REPORT_FILE=""

# ── Colors ──────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'
BLUE='\033[0;36m'; PURPLE='\033[0;35m'; ORANGE='\033[0;33m'
WHITE='\033[0;37m'; PLAIN='\033[0m'; BOLD='\033[1m'; DIM='\033[2m'
CYAN='\033[0;96m'; MAGENTA='\033[0;95m'

# ── User-Agents ──────────────────────────────────────────────────
UA_BROWSER="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"
UA_ANDROID="Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Mobile Safari/537.36"

# ── Runtime vars ─────────────────────────────────────────────────
CURL_OPTS="--max-time 10 --retry 1 -sL"
PROXY_OPTS=""; USE_INTERFACE=""; SHOW_ONLY_UNLOCKED=0
SAVE_REPORT=0; TOTAL_CHECKS=0; UNLOCKED_COUNT=0
FAILED_COUNT=0; BLOCKED_COUNT=0; REPORT_BUFFER=""

# ── IP Analysis ──────────────────────────────────────────────────
LOCAL_IP=""; LOCAL_IP_MASKED=""; LOCAL_COUNTRY=""; LOCAL_COUNTRY_CODE=""
LOCAL_CITY=""; LOCAL_ORG=""; LOCAL_ASN=""; IP_TYPE=""; IP_TYPE_ICON=""
IP_RISK_SCORE=0; IP_IS_PROXY="否"; IP_IS_HOSTING="否"
IP_ABUSE_SCORE=0; IP_BLACKLIST_STATUS="未检测"; IP_STREAM_SCORE=0; SCAM_SCORE="N/A"

# ── History ──────────────────────────────────────────────────────
HISTORY_UNLOCKED=0; HISTORY_BLOCKED=0; HISTORY_TOTAL=0
HISTORY_DATE=""; HISTORY_IP_MASKED=""

# ── Bench ────────────────────────────────────────────────────────
SPEEDTEST_BIN=""; SPEEDTEST_LOG="/tmp/.vpscheckr_speedtest.log"
BENCH_WORKDIR="/tmp/.vpscheckr_bench"

# ── System Info vars ─────────────────────────────────────────────
SYS_OS=""; SYS_KERNEL=""; SYS_ARCH=""; SYS_CPU_MODEL=""
SYS_CPU_CORES=""; SYS_CPU_FREQ=""; SYS_RAM_TOTAL=""; SYS_RAM_USED=""
SYS_SWAP=""; SYS_DISK=""; SYS_LOAD=""; SYS_UPTIME=""
SYS_VIRT=""; SYS_TCP_CC=""; SYS_TCP_QDISC=""

# ── Route summary ────────────────────────────────────────────────
declare -A ROUTE_STATUS
declare -A ROUTE_SUMMARY

# =================================================================
# Utility
# =================================================================
command_exists() { command -v "$1" >/dev/null 2>&1; }

print_line()      { echo -e "${DIM}$(printf '%.0s─' {1..68})${PLAIN}"; }
print_thin_line() { echo -e "${DIM}$(printf '%.0s·' {1..68})${PLAIN}"; }
print_double_line(){ echo -e "${CYAN}$(printf '%.0s═' {1..68})${PLAIN}"; }

recho() {
    echo -e "$1"
    if [[ "$SAVE_REPORT" -eq 1 ]]; then
        REPORT_BUFFER+="$(echo -e "$1" | sed 's/\x1b\[[0-9;]*m//g')\n"
    fi
}

print_result() {
    local service="$1" status="$2" info="$3"
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))
    local padded; padded=$(printf "%-34s" "$service")
    case "$status" in
        ok)   UNLOCKED_COUNT=$((UNLOCKED_COUNT+1))
              recho " ${GREEN}✓${PLAIN} ${WHITE}${padded}${PLAIN} ${GREEN}${info}${PLAIN}" ;;
        no)   BLOCKED_COUNT=$((BLOCKED_COUNT+1))
              [[ "$SHOW_ONLY_UNLOCKED" -eq 1 ]] && return
              recho " ${RED}✗${PLAIN} ${DIM}${padded}${PLAIN} ${RED}${info}${PLAIN}" ;;
        warn) UNLOCKED_COUNT=$((UNLOCKED_COUNT+1))
              recho " ${YELLOW}~${PLAIN} ${WHITE}${padded}${PLAIN} ${YELLOW}${info}${PLAIN}" ;;
        err)  FAILED_COUNT=$((FAILED_COUNT+1))
              [[ "$SHOW_ONLY_UNLOCKED" -eq 1 ]] && return
              recho " ${YELLOW}?${PLAIN} ${DIM}${padded}${PLAIN} ${YELLOW}${info}${PLAIN}" ;;
    esac
}

section_header() {
    recho ""
    recho " ${CYAN}${BOLD}▶  $1${PLAIN}"
    print_line
}

# =================================================================
# Sponsor / Affiliate Links
# =================================================================
show_sponsor() {
    echo ""
    print_double_line
    echo -e " ${BOLD}${YELLOW}💰 精选 VPS & AI 推荐 / Recommended Services${PLAIN}"
    print_line
    echo -e " ${GREEN}🖥  RackNerd${PLAIN}         ${WHITE}高性价比美国 VPS / Best Value US VPS${PLAIN}"
    echo -e "    ${CYAN}https://my.racknerd.com/aff.php?aff=18441${PLAIN}"
    echo ""
    echo -e " ${GREEN}🚀 RunPod${PLAIN}            ${WHITE}GPU 云算力，AI 训练首选 / GPU Cloud for AI${PLAIN}"
    echo -e "    ${CYAN}https://runpod.io?ref=ut0jez4s${PLAIN}"
    echo ""
    echo -e " ${GREEN}🏎  BandwagonHost (搬瓦工)${PLAIN} ${WHITE}CN2 GIA 线路，稳定快速 / CN2 GIA VPS${PLAIN}"
    echo -e "    ${CYAN}https://bandwagonhost.com/aff.php?aff=80854${PLAIN}"
    echo ""
    echo -e " ${GREEN}🎨 哩布哩布AI (LiblibAI)${PLAIN}  ${WHITE}国内 AI 绘画平台，新人专属福利${PLAIN}"
    echo -e "    ${CYAN}https://www.liblib.art/viphome?referralCode=sW2nzHV5${PLAIN}"
    echo ""
    echo -e " ${GREEN}☁️  阿里云${PLAIN}           ${WHITE}点击享受 10% 专属折扣 / 10% Off Aliyun${PLAIN}"
    echo -e "    ${CYAN}https://www.aliyun.com/minisite/goods?userCode=tdk43jyw${PLAIN}"
    echo ""
    echo -e " ${GREEN}🐧 腾讯云${PLAIN}           ${WHITE}国内云服务，稳定可靠 / Tencent Cloud${PLAIN}"
    echo -e "    ${CYAN}https://curl.qcloud.com/7EQPRMGF${PLAIN}"
    print_double_line
    echo ""
}

# =================================================================
# Header / Banner
# =================================================================
show_header() {
    clear
    echo ""
    echo -e "${CYAN}${BOLD}╔══════════════════════════════════════════════════════════════════╗${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${BOLD}   ██╗   ██╗██████╗ ███████╗ ██████╗██╗  ██╗███████╗ ██████╗██╗  ██╗██████╗  ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${BOLD}   ██║   ██║██╔══██╗██╔════╝██╔════╝██║  ██║██╔════╝██╔════╝██║ ██╔╝██╔══██╗ ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${CYAN}${BOLD}   ██║   ██║██████╔╝███████╗██║     ███████║█████╗  ██║     █████╔╝ ██████╔╝ ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${DIM}   ╚██╗ ██╔╝██╔═══╝ ╚════██║██║     ██╔══██║██╔══╝  ██║     ██╔═██╗ ██╔══██╗ ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${DIM}    ╚████╔╝ ██║     ███████║╚██████╗██║  ██║███████╗╚██████╗██║  ██╗██║  ██║ ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}║${PLAIN}${DIM}     ╚═══╝  ╚═╝     ╚══════╝ ╚═════╝╚═╝  ╚═╝╚══════╝ ╚═════╝╚═╝  ╚═╝╚═╝  ╚═╝ ${CYAN}${BOLD}║${PLAIN}"
    echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════════╣${PLAIN}"
    printf "${CYAN}${BOLD}║${PLAIN}  %-63s${CYAN}${BOLD}║${PLAIN}\n" "VPS 全能检测脚本 v${VER}  /  VPS All-in-One Check Script"
    printf "${CYAN}${BOLD}║${PLAIN}  %-63s${CYAN}${BOLD}║${PLAIN}\n" "流媒体 / AI服务 / IP分析 / 测速 / 回程路由 / 磁盘 / 跑分"
    echo -e "${CYAN}${BOLD}╠══════════════════════════════════════════════════════════════════╣${PLAIN}"
    printf "${CYAN}${BOLD}║${PLAIN}  ${GREEN}Author : RyanTryor${PLAIN}%-44s${CYAN}${BOLD}║${PLAIN}\n" ""
    printf "${CYAN}${BOLD}║${PLAIN}  ${GREEN}GitHub : github.com/ryantryor/vpscheckr${PLAIN}%-25s${CYAN}${BOLD}║${PLAIN}\n" ""
    echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════════════════════╝${PLAIN}"
    echo ""
}

# =================================================================
# IP Analysis
# =================================================================
get_ip_info() {
    echo -ne " ${BLUE}正在获取 IP 基础信息...${PLAIN}\r"
    local ip_info
    ip_info=$(curl $CURL_OPTS -s "https://api.ip.sb/geoip" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    LOCAL_IP=$(echo "$ip_info"           | grep -oP '"ip"\s*:\s*"\K[^"]+')
    LOCAL_COUNTRY=$(echo "$ip_info"      | grep -oP '"country"\s*:\s*"\K[^"]+')
    LOCAL_COUNTRY_CODE=$(echo "$ip_info" | grep -oP '"country_code"\s*:\s*"\K[^"]+')
    LOCAL_CITY=$(echo "$ip_info"         | grep -oP '"city"\s*:\s*"\K[^"]+')
    LOCAL_ORG=$(echo "$ip_info"          | grep -oP '"organization"\s*:\s*"\K[^"]+')
    LOCAL_ASN=$(echo "$ip_info"          | grep -oP '"asn"\s*:\s*\K[0-9]+')
    if [[ "$LOCAL_IP" =~ ^[0-9]+\.[0-9]+\. ]]; then
        LOCAL_IP_MASKED=$(echo "$LOCAL_IP" | sed 's/\([0-9]*\.[0-9]*\)\.[0-9]*\.[0-9]*/\1.*.*/')
    elif [[ -n "$LOCAL_IP" ]]; then
        LOCAL_IP_MASKED=$(echo "$LOCAL_IP" | sed 's/\(.*:\).*:\(.*\)/\1*:\2/')
    else
        LOCAL_IP_MASKED="获取失败"
    fi
}

detect_ip_type() {
    echo -ne " ${BLUE}正在分析 IP 类型...${PLAIN}          \r"
    local ipapi_res
    ipapi_res=$(curl $CURL_OPTS -s \
        "http://ip-api.com/json/${LOCAL_IP}?fields=status,proxy,hosting,mobile,isp,org,as" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if echo "$ipapi_res" | grep -qi '"message"\s*:\s*"you have exceeded'; then
        echo -e " ${YELLOW}ip-api.com 触发限速，等待 10 秒后重试...${PLAIN}"
        sleep 10
        ipapi_res=$(curl $CURL_OPTS -s \
            "http://ip-api.com/json/${LOCAL_IP}?fields=status,proxy,hosting,mobile,isp,org,as" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    fi
    local is_proxy is_hosting is_mobile isp
    is_proxy=$(echo "$ipapi_res"   | grep -oP '"proxy"\s*:\s*\K(true|false)')
    is_hosting=$(echo "$ipapi_res" | grep -oP '"hosting"\s*:\s*\K(true|false)')
    is_mobile=$(echo "$ipapi_res"  | grep -oP '"mobile"\s*:\s*\K(true|false)')
    isp=$(echo "$ipapi_res"        | grep -oP '"isp"\s*:\s*"\K[^"]+')
    [[ -z "$LOCAL_ORG" ]] && LOCAL_ORG="$isp"
    local ipinfo_res ipinfo_org ipinfo_hostname
    ipinfo_res=$(curl $CURL_OPTS -s "https://ipinfo.io/${LOCAL_IP}/json" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    ipinfo_org=$(echo "$ipinfo_res"      | grep -oP '"org"\s*:\s*"\K[^"]+')
    ipinfo_hostname=$(echo "$ipinfo_res" | grep -oP '"hostname"\s*:\s*"\K[^"]+')
    local org_lower
    org_lower=$(echo "${LOCAL_ORG}${ipinfo_org}${isp}${ipinfo_hostname}" | tr '[:upper:]' '[:lower:]')
    local dc_kw="amazon|aws|google|microsoft|azure|alibaba|tencent|cloudflare|linode|digitalocean|vultr|hetzner|ovh|choopa|zenlayer|leaseweb|hosting|server|cloud|vps|dedicated|datacenter|data center|cdn|coloc|idc"
    local mob_kw="mobile|cellular|t-mobile|verizon wireless|at&t wireless|sprint|china mobile|china unicom|docomo|softbank|kddi|singtel|airtel|jio|vodafone|orange"
    local vpn_kw="vpn|proxy|tor |nordvpn|expressvpn|surfshark|protonvpn|mullvad| pia |purevpn|cyberghost|ipvanish|windscribe"
    if [[ "$is_proxy" == "true" ]] || echo "$org_lower" | grep -qiE "$vpn_kw"; then
        IP_TYPE="VPN / 代理"; IP_TYPE_ICON="🔒"; IP_IS_PROXY="是"; IP_RISK_SCORE=$((IP_RISK_SCORE+40))
    elif [[ "$is_hosting" == "true" ]] || echo "$org_lower" | grep -qiE "$dc_kw"; then
        IP_TYPE="机房 IP (Datacenter/IDC)"; IP_TYPE_ICON="🏢"; IP_IS_HOSTING="是"; IP_RISK_SCORE=$((IP_RISK_SCORE+20))
    elif [[ "$is_mobile" == "true" ]] || echo "$org_lower" | grep -qiE "$mob_kw"; then
        IP_TYPE="移动网络 IP (Mobile)"; IP_TYPE_ICON="📱"; IP_RISK_SCORE=$((IP_RISK_SCORE+5))
    else
        IP_TYPE="家庭宽带 IP (Residential)"; IP_TYPE_ICON="🏠"
    fi
}

assess_ip_risk() {
    echo -ne " ${BLUE}正在进行风险评估...${PLAIN}          \r"
    local abuse_res
    abuse_res=$(curl $CURL_OPTS -s "https://www.abuseipdb.com/check/${LOCAL_IP}" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local abuse_confidence abuse_reports
    abuse_confidence=$(echo "$abuse_res" | grep -oP 'Confidence of Abuse.*?(\d+)%' | grep -oP '\d+' | head -1)
    abuse_reports=$(echo "$abuse_res"    | grep -oP 'reported \K[0-9,]+(?= time)' | tr -d ',' | head -1)
    [[ -z "$abuse_confidence" ]] && abuse_confidence=0
    [[ -z "$abuse_reports"    ]] && abuse_reports=0
    IP_ABUSE_SCORE="$abuse_confidence"
    if [[ "$abuse_confidence" -gt 0 ]]; then
        IP_BLACKLIST_STATUS="已被举报 ${abuse_reports} 次 (置信度: ${abuse_confidence}%)"
        IP_RISK_SCORE=$((IP_RISK_SCORE + abuse_confidence / 3))
    else
        IP_BLACKLIST_STATUS="✓ 未在举报数据库中"
    fi
    local scam_res scam_score
    scam_res=$(curl $CURL_OPTS -s "https://scamalytics.com/ip/${LOCAL_IP}" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    scam_score=$(echo "$scam_res" | grep -oP '"score"\s*:\s*"\K[0-9]+' | head -1)
    [[ -z "$scam_score" ]] && scam_score=$(echo "$scam_res" | grep -oP 'Fraud Score:\s*\K[0-9]+' | head -1)
    if [[ -n "$scam_score" && "$scam_score" -gt 0 ]]; then
        SCAM_SCORE="$scam_score"
        IP_RISK_SCORE=$((IP_RISK_SCORE + scam_score * 30 / 100))
    fi
    [[ "$IP_RISK_SCORE" -gt 100 ]] && IP_RISK_SCORE=100
    [[ "$IP_RISK_SCORE" -lt 0   ]] && IP_RISK_SCORE=0
}

calc_stream_score() {
    if [[ $TOTAL_CHECKS -gt 0 ]]; then
        IP_STREAM_SCORE=$(( UNLOCKED_COUNT * 10 / TOTAL_CHECKS ))
    fi
    [[ "$IP_STREAM_SCORE" -gt 10 ]] && IP_STREAM_SCORE=10
}

draw_bar() {
    local val="${1:-0}" width=20
    local filled=$(( val * width / 100 )) empty=$(( width - filled ))
    local bar="" color
    if   [[ "$val" -le 30 ]]; then color="$GREEN"
    elif [[ "$val" -le 60 ]]; then color="$YELLOW"
    else                           color="$RED"
    fi
    for ((i=0;i<filled;i++)); do bar+="█"; done
    for ((i=0;i<empty;i++));  do bar+="░"; done
    echo -e "${color}${bar}${PLAIN} ${val}/100"
}

draw_score_bar() {
    local val="${1:-0}" width=20
    local filled=$(( val * width / 10 )) empty=$(( width - filled ))
    local bar="" color
    if   [[ "$val" -ge 7 ]]; then color="$GREEN"
    elif [[ "$val" -ge 4 ]]; then color="$YELLOW"
    else                          color="$RED"
    fi
    for ((i=0;i<filled;i++)); do bar+="█"; done
    for ((i=0;i<empty;i++));  do bar+="░"; done
    echo -e "${color}${bar}${PLAIN} ${val}/10"
}

# =================================================================
# History
# =================================================================
load_history() {
    [[ -f "$HISTORY_FILE" ]] || return
    HISTORY_UNLOCKED=$(grep "^UNLOCKED=" "$HISTORY_FILE" | cut -d= -f2)
    HISTORY_BLOCKED=$(grep  "^BLOCKED="  "$HISTORY_FILE" | cut -d= -f2)
    HISTORY_TOTAL=$(grep    "^TOTAL="    "$HISTORY_FILE" | cut -d= -f2)
    HISTORY_DATE=$(grep     "^DATE="     "$HISTORY_FILE" | cut -d= -f2)
    HISTORY_IP_MASKED=$(grep "^IP="      "$HISTORY_FILE" | cut -d= -f2)
}

save_history() {
    cat > "$HISTORY_FILE" <<EOF
DATE=$(date '+%Y-%m-%d %H:%M')
IP=${LOCAL_IP_MASKED}
UNLOCKED=${UNLOCKED_COUNT}
BLOCKED=${BLOCKED_COUNT}
TOTAL=${TOTAL_CHECKS}
EOF
}

show_history_diff() {
    [[ -z "$HISTORY_DATE" ]] && return
    echo ""
    echo -e " ${DIM}上次检测: ${HISTORY_DATE}  (IP: ${HISTORY_IP_MASKED})${PLAIN}"
    local diff=$(( UNLOCKED_COUNT - ${HISTORY_UNLOCKED:-0} ))
    if [[ "$diff" -gt 0 ]]; then
        echo -e " ${GREEN}▲ 比上次多解锁 ${diff} 个服务${PLAIN}"
    elif [[ "$diff" -lt 0 ]]; then
        echo -e " ${RED}▼ 比上次少解锁 ${diff#-} 个服务${PLAIN}"
    else
        echo -e " ${DIM}= 与上次结果相同${PLAIN}"
    fi
}

# =================================================================
# Streaming & AI Check Functions
# =================================================================
check_netflix() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://www.netflix.com/title/70143836" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Netflix" "err" "网络连接失败"; return; }
    local res_orig
    res_orig=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}" "https://www.netflix.com/title/80057281" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if [[ "$http_code" == "200" ]]; then
        local region
        region=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            "https://www.netflix.com/title/80018499" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null | \
            grep -oP '"requestCountry"\s*:\s*"\K[^"]+' | head -1)
        [[ -z "$region" ]] && region="$LOCAL_COUNTRY_CODE"
        print_result "Netflix" "ok" "完全解锁 (${region:-已解锁})"
    elif [[ "$http_code" == "403" ]]; then
        print_result "Netflix" "no" "已屏蔽"
    elif echo "$final_url" | grep -qi "not-available\|unavailable" && [[ "$res_orig" == "200" ]]; then
        print_result "Netflix" "warn" "仅自制内容 (Originals Only)"
    elif [[ "$http_code" == "404" && "$res_orig" == "200" ]]; then
        print_result "Netflix" "warn" "仅自制内容 (Originals Only)"
    else
        print_result "Netflix" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_disney_plus() {
    local token_res
    token_res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://disney.api.edge.bamgrid.com/devices" \
        -X POST -H "Content-Type: application/json; charset=UTF-8" \
        -H "User-Agent: ${UA_BROWSER}" \
        -H "authorization: ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -d '{"deviceFamily":"browser","applicationRuntime":"chrome","deviceProfile":"windows","attributes":{}}' \
        2>/dev/null)
    [[ -z "$token_res" ]] && { print_result "Disney+" "err" "网络连接失败"; return; }
    if echo "$token_res" | grep -qi '"assertion"'; then
        local assert token_res2
        assert=$(echo "$token_res" | grep -oP '"assertion"\s*:\s*"\K[^"]+')
        token_res2=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            "https://disney.api.edge.bamgrid.com/token" -X POST \
            -H "User-Agent: ${UA_BROWSER}" \
            -H "authorization: ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
            -d "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Atoken-exchange&latitude=0&longitude=0&platform=browser&subject_token=${assert}&subject_token_type=urn%3Abamtech%3Aparams%3Aoauth%3Atoken-type%3Adevice" \
            2>/dev/null)
        if echo "$token_res2" | grep -qi '"forbidden"\|"FORBIDDEN"'; then
            print_result "Disney+" "no" "地区不支持"; return
        fi
        local location
        location=$(echo "$token_res2" | grep -oP '"country_code"\s*:\s*"\K[^"]+' | head -1)
        [[ -z "$location" ]] && location="$LOCAL_COUNTRY_CODE"
        print_result "Disney+" "ok" "解锁 (${location:-已解锁})"
    elif echo "$token_res" | grep -qi 'ip-country-blocked\|GEO_BLOCKED'; then
        print_result "Disney+" "no" "地区已屏蔽"
    else
        local page_code
        page_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://www.disneyplus.com/" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        [[ "$page_code" == "200" ]] && print_result "Disney+" "warn" "可能可用" || print_result "Disney+" "no" "不可用"
    fi
}

check_youtube_premium() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://www.youtube.com/premium" \
        -H "User-Agent: ${UA_BROWSER}" -H "Accept-Language: en-US,en;q=0.9" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "YouTube Premium" "err" "网络连接失败"; return; }
    if echo "$res" | grep -qi 'NotAvailable\|not available in your country'; then
        print_result "YouTube Premium" "no" "地区不支持"
    elif echo "$res" | grep -qi 'Premium\|youtubepremium'; then
        local region
        region=$(echo "$res" | grep -oP '"locationCountryCode"\s*:\s*"\K[^"]+' | head -1)
        [[ -z "$region" ]] && region="$LOCAL_COUNTRY_CODE"
        print_result "YouTube Premium" "ok" "解锁 (${region:-已解锁})"
    else
        print_result "YouTube Premium" "err" "检测失败"
    fi
}

check_youtube_cdn() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://redirector.googlevideo.com/report_mapping?di=no" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "YouTube CDN 节点" "err" "网络连接失败"; return; }
    local server
    server=$(echo "$res" | grep -oP 'http://[\w.]+\.googlevideo\.com' | head -1 | grep -oP '(?<=http://)[\w]+(?=\.)')
    [[ -n "$server" ]] && print_result "YouTube CDN 节点" "ok" "节点: ${server}" || print_result "YouTube CDN 节点" "warn" "节点未知"
}

check_spotify() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://spclient.wg.spotify.com/signup/public/v1/account" \
        -H "User-Agent: ${UA_BROWSER}" -H "app-platform: WebPlayer" \
        -d "birth_month=1&birth_year=1990&collectioncountry=US&creation_point=client_mobile&gender=male&iagree=1&key=a1e486e2729f46d6bb368d6b2bcea9b0&password=SpotifyPassword0420&password_repeat=SpotifyPassword0420&platform=Android-ARM&referrer&send_email=0&username=testaaajdd6kl" \
        2>/dev/null)
    [[ -z "$res" ]] && { print_result "Spotify" "err" "网络连接失败"; return; }
    local status
    status=$(echo "$res" | grep -oP '"status"\s*:\s*\K[0-9]+')
    case "$status" in
        320) local cc; cc=$(echo "$res" | grep -oP '"country"\s*:\s*"\K[^"]+')
             print_result "Spotify" "ok" "解锁 (${cc:-已解锁})" ;;
        301|303) print_result "Spotify" "no" "地区不支持" ;;
        *)   print_result "Spotify" "err" "检测失败" ;;
    esac
}

check_tiktok() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://www.tiktok.com/" \
        -H "User-Agent: ${UA_BROWSER}" -H "Accept-Language: en-US,en;q=0.9" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "TikTok" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'us-unavailable\|ban\|block\|restricted'; then
        print_result "TikTok" "no" "地区屏蔽"; return
    fi
    if [[ "$http_code" == "200" || "$http_code" == "301" ]]; then
        local res2 err_code
        res2=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            "https://www.tiktok.com/api/recommend/item_list/?count=1&id=1&type=5" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        err_code=$(echo "$res2" | grep -oP '"statusCode"\s*:\s*\K[0-9]+' | head -1)
        [[ "$err_code" == "10204" || "$err_code" == "7180" ]] && \
            print_result "TikTok" "no" "地区屏蔽 (API ${err_code})" || \
            print_result "TikTok" "ok" "解锁"
    else
        print_result "TikTok" "no" "不可用 (HTTP ${http_code})"
    fi
}

check_amazon_prime() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://www.primevideo.com/region/na/ref=atv_nav_reg" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "Amazon Prime Video" "err" "网络连接失败"; return; }
    local region
    region=$(echo "$res" | grep -oP '"currentTerritory"\s*:\s*"\K[^"]+' | head -1)
    if [[ -n "$region" ]]; then
        print_result "Amazon Prime Video" "ok" "解锁 (${region})"
    elif echo "$res" | grep -qi 'GeoBlocked\|not available in your region'; then
        print_result "Amazon Prime Video" "no" "地区不支持"
    else
        local code
        code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://www.primevideo.com/" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        [[ "$code" == "200" ]] && print_result "Amazon Prime Video" "ok" "解锁" || print_result "Amazon Prime Video" "err" "检测失败"
    fi
}

check_apple_tv() {
    local code
    code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}" "https://tv.apple.com/" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ "$code" == "200" ]] && print_result "Apple TV+" "ok" "解锁" && return
    [[ "$code" == "403" ]] && print_result "Apple TV+" "no" "地区不支持" && return
    print_result "Apple TV+" "err" "检测失败 (HTTP ${code})"
}

check_hbo_max() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" "https://www.max.com/" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "HBO Max / Max" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|not-available\|geo' || [[ "$http_code" == "403" ]]; then
        print_result "HBO Max / Max" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "301" ]]; then
        print_result "HBO Max / Max" "ok" "解锁 (美区)"
    else
        print_result "HBO Max / Max" "no" "不可用 (HTTP ${http_code})"
    fi
}

check_hulu() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}" "https://www.hulu.com/welcome" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" || "$res" == "000" ]] && { print_result "Hulu" "err" "网络连接失败"; return; }
    [[ "$res" == "200" ]] && print_result "Hulu" "ok" "解锁 (美区)" && return
    [[ "$res" == "403" ]] && print_result "Hulu" "no" "地区不支持" && return
    print_result "Hulu" "err" "检测失败 (HTTP ${res})"
}

check_paramount_plus() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" "https://www.paramountplus.com/" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Paramount+" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'geo\|blocked\|unavailable' || [[ "$http_code" == "403" ]]; then
        print_result "Paramount+" "no" "地区不支持"
    elif [[ "$http_code" == "200" ]]; then
        print_result "Paramount+" "ok" "解锁"
    else
        print_result "Paramount+" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_peacock() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" "https://www.peacocktv.com/" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Peacock TV" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'geo\|blocked' || [[ "$http_code" == "403" ]]; then
        print_result "Peacock TV" "no" "地区不支持 (仅限美国)"
    elif [[ "$http_code" == "200" ]]; then
        print_result "Peacock TV" "ok" "解锁 (美区)"
    else
        print_result "Peacock TV" "no" "不可用 (HTTP ${http_code})"
    fi
}

check_hotstar() {
    local code
    code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}" "https://www.hotstar.com/in/" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if [[ "$code" == "200" || "$code" == "302" ]]; then print_result "HotStar" "ok" "解锁 (IN)"; return; fi
    for cc in sg my th us; do
        local c
        c=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://www.hotstar.com/${cc}/" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        if [[ "$c" == "200" || "$c" == "301" || "$c" == "302" ]]; then
            print_result "HotStar" "ok" "解锁 (${cc^^})"; return
        fi
    done
    print_result "HotStar" "no" "地区不支持"
}

check_bahamut() {
    local bahamut_ck="/tmp/bahamut_ck_$$.txt"
    local device_res
    device_res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://ani.gamer.com.tw/ajax/getdeviceid.php" \
        -c "$bahamut_ck" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if [[ -z "$device_res" ]]; then
        rm -f "$bahamut_ck"; print_result "Bahamut Anime (動畫瘋)" "err" "网络连接失败"; return
    fi
    local deviceid
    deviceid=$(echo "$device_res" | grep -oP '"deviceid"\s*:\s*"\K[^"]+')
    if [[ -z "$deviceid" ]]; then
        rm -f "$bahamut_ck"; print_result "Bahamut Anime (動畫瘋)" "err" "获取设备ID失败"; return
    fi
    local token_res
    token_res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://ani.gamer.com.tw/ajax/token.php?adID=89422&sn=37783&device=${deviceid}" \
        -b "$bahamut_ck" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    rm -f "$bahamut_ck"
    if echo "$token_res" | grep -qi '"animeSn"'; then
        print_result "Bahamut Anime (動畫瘋)" "ok" "解锁 (台灣)"
    elif echo "$token_res" | grep -qi 'out of service area\|overseas\|非台灣'; then
        print_result "Bahamut Anime (動畫瘋)" "no" "地区不支持 (仅限台湾)"
    else
        print_result "Bahamut Anime (動畫瘋)" "err" "检测失败"
    fi
}

check_abema() {
    local uuid
    uuid=$(cat /proc/sys/kernel/random/uuid 2>/dev/null || echo "12345678-1234-1234-1234-123456789012")
    local user_token
    user_token=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -X POST "https://api.abema.io/v1/users" \
        -H "Content-Type: application/json" -H "User-Agent: ${UA_ANDROID}" \
        -d "{\"deviceId\":\"${uuid}\",\"applicationKeySecret\":\"hd74014f7\",\"deviceType\":\"android\"}" \
        2>/dev/null | grep -oP '"token"\s*:\s*"\K[^"]+')
    [[ -z "$user_token" ]] && { print_result "AbemaTV" "err" "获取 Token 失败"; return; }
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://api.abema.io/v1/ip/check?device=android" \
        -H "User-Agent: ${UA_ANDROID}" -H "Authorization: Bearer ${user_token}" 2>/dev/null)
    if echo "$res" | grep -qi '"country"\s*:\s*"JP"'; then
        print_result "AbemaTV" "ok" "解锁 (日本)"
    elif echo "$res" | grep -qi '"country"'; then
        local country
        country=$(echo "$res" | grep -oP '"country"\s*:\s*"\K[^"]+')
        print_result "AbemaTV" "no" "地区不支持 (当前: ${country})"
    else
        print_result "AbemaTV" "err" "检测失败"
    fi
}

check_niconico() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}" "https://www.nicovideo.jp/watch/sm9" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" || "$res" == "000" ]] && { print_result "NicoNico" "err" "网络连接失败"; return; }
    [[ "$res" == "200" ]] && print_result "NicoNico" "ok" "解锁 (日本)" && return
    [[ "$res" == "403" ]] && print_result "NicoNico" "no" "地区不支持" && return
    print_result "NicoNico" "err" "检测失败 (HTTP ${res})"
}

check_tvbanywhere() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://www.tvbanywhere.com/api/apps/v2/getInfo" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if echo "$res" | grep -qi '"isGeoBlocked"\s*:\s*true'; then
        print_result "TVBAnywhere+" "no" "地区不支持"
    elif echo "$res" | grep -qi '"success"\s*:\s*true\|"appId"'; then
        print_result "TVBAnywhere+" "ok" "解锁"
    else
        print_result "TVBAnywhere+" "err" "检测失败"
    fi
}

check_bbc_iplayer() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://open.live.bbc.co.uk/mediaselector/6/select/version/2.0/mediaset/iptv-all/vpid/b0507b57/format/json/jsfunc/JS_callbacks0" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "BBC iPlayer" "err" "网络连接失败"; return; }
    if echo "$res" | grep -qi '"geolocation"'; then
        print_result "BBC iPlayer" "no" "地区不支持 (仅限英国)"
    elif echo "$res" | grep -qi '"connection"\|"media"'; then
        print_result "BBC iPlayer" "ok" "解锁 (英国)"
    else
        print_result "BBC iPlayer" "err" "检测失败"
    fi
}

check_dazn() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://startup.core.indazn.com/misl/v5/Startup" \
        -X POST -H "Content-Type: application/json" -H "User-Agent: ${UA_BROWSER}" \
        -d '{"LandingPageKey":"generic","Languages":"en-US,en","Platform":"web","PlatformAttributes":{},"Manufacturer":"","PromoCode":"","Version":"2"}' \
        2>/dev/null)
    [[ -z "$res" ]] && { print_result "DAZN" "err" "网络连接失败"; return; }
    if echo "$res" | grep -qi '"Region"'; then
        local region allowed
        region=$(echo "$res"  | grep -oP '"Region"\s*:\s*"\K[^"]+' | head -1)
        allowed=$(echo "$res" | grep -oP '"isAllowed"\s*:\s*\K(true|false)' | head -1)
        [[ "$allowed" == "true" ]] && print_result "DAZN" "ok" "解锁 (${region:-已解锁})" || print_result "DAZN" "no" "地区不支持 (${region})"
    else
        print_result "DAZN" "no" "地区不支持"
    fi
}

check_f1tv() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://f1tv.formula1.com/1.0/R/ENG/BIG_SCREEN_HLS/ALL/PAGE/395/F1_TV_Pro_Annual/14" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "F1 TV" "err" "网络连接失败"; return; }
    if echo "$res" | grep -qi '"resultCode"\s*:\s*"GeoBlocked"'; then
        print_result "F1 TV" "no" "地区不支持"
    elif echo "$res" | grep -qi '"resultCode"\s*:\s*"Ok"'; then
        print_result "F1 TV" "ok" "解锁"
    else
        print_result "F1 TV" "err" "检测失败"
    fi
}

check_steam() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://store.steampowered.com/app/761830" \
        -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ -z "$res" ]] && { print_result "Steam 货币区" "err" "网络连接失败"; return; }
    local currency
    currency=$(echo "$res" | grep -oP '"priceCurrency"\s*:\s*"\K[^"]+' | head -1)
    [[ -n "$currency" ]] && print_result "Steam 货币区" "ok" "${currency}" || print_result "Steam 货币区" "err" "检测失败"
}

# ── AI Services ────────────────────────────────────────────────
check_openai() {
    local res_chat
    res_chat=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://chat.openai.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local code_chat="${res_chat%%:*}" url_chat="${res_chat#*:}"
    local res_trace trace_loc trace_colo
    res_trace=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://chat.openai.com/cdn-cgi/trace" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    trace_loc=$(echo  "$res_trace" | grep -oP '^loc=\K.+')
    trace_colo=$(echo "$res_trace" | grep -oP '^colo=\K.+')
    if echo "$url_chat" | grep -qi 'sorry\|blocked\|unsupported_country' || [[ "$code_chat" == "403" ]]; then
        print_result "ChatGPT (Web)" "no" "地区不支持"
    elif [[ "$code_chat" == "200" || "$code_chat" == "307" ]]; then
        local info="解锁"
        [[ -n "$trace_loc" ]] && info="解锁 (出口: ${trace_loc}${trace_colo:+/${trace_colo}})"
        print_result "ChatGPT (Web)" "ok" "$info"
    elif [[ "$code_chat" == "000" || -z "$code_chat" ]]; then
        print_result "ChatGPT (Web)" "err" "网络连接失败"
    else
        print_result "ChatGPT (Web)" "err" "检测失败 (HTTP ${code_chat})"
    fi
    local res_api
    res_api=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        "https://api.openai.com/v1/models" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    if echo "$res_api" | grep -qi 'unsupported_country\|country_not_supported'; then
        print_result "OpenAI API" "no" "地区不支持"
    elif echo "$res_api" | grep -qi '"data"\s*:\s*\['; then
        print_result "OpenAI API" "ok" "可访问"
    elif echo "$res_api" | grep -qi 'invalid_api_key'; then
        print_result "OpenAI API" "ok" "可访问 (需要 API Key)"
    else
        print_result "OpenAI API" "err" "检测失败"
    fi
}

check_gemini() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://gemini.google.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Google Gemini" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'sorry\|geo\|blocked' || [[ "$http_code" == "403" ]]; then
        print_result "Google Gemini" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        print_result "Google Gemini" "ok" "可访问"
    else
        print_result "Google Gemini" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_claude() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://claude.ai/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Claude (Anthropic)" "err" "网络连接失败"; return; }
    if [[ "$http_code" == "403" ]]; then
        print_result "Claude (Anthropic)" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "307" ]]; then
        print_result "Claude (Anthropic)" "ok" "可访问"
    else
        print_result "Claude (Anthropic)" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_copilot() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://copilot.microsoft.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Microsoft Copilot" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'cn\.bing\|blocked\|sorry' || [[ "$http_code" == "403" ]]; then
        print_result "Microsoft Copilot" "no" "地区不支持 (重定向至国内版)"; return
    fi
    if [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        local api_code
        api_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://copilot.microsoft.com/c/api/user" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        if [[ "$api_code" == "200" || "$api_code" == "401" ]]; then
            print_result "Microsoft Copilot" "ok" "可访问"
        elif [[ "$api_code" == "403" ]]; then
            print_result "Microsoft Copilot" "no" "API 拒绝访问"
        else
            print_result "Microsoft Copilot" "warn" "主页可达 (API: ${api_code})"
        fi
    else
        print_result "Microsoft Copilot" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_grok() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://grok.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Grok (xAI)" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|geo\|unavailable\|sorry' || [[ "$http_code" == "403" ]]; then
        print_result "Grok (xAI)" "no" "地区不支持"; return
    fi
    if [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        local api_res
        api_res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://api.x.ai/v1/models" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        [[ "$api_res" == "401" ]] && print_result "Grok (xAI)" "ok" "可访问 (API 需认证)" && return
        [[ "$api_res" == "403" ]] && print_result "Grok (xAI)" "no" "API 地区受限" && return
        print_result "Grok (xAI)" "ok" "可访问"
    else
        print_result "Grok (xAI)" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_perplexity() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://www.perplexity.ai/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Perplexity AI" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|geo\|unavailable' || [[ "$http_code" == "403" ]]; then
        print_result "Perplexity AI" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "307" ]]; then
        print_result "Perplexity AI" "ok" "可访问"
    else
        print_result "Perplexity AI" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_mistral() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://chat.mistral.ai/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Mistral AI" "err" "网络连接失败"; return; }
    [[ "$http_code" == "403" ]] && print_result "Mistral AI" "no" "地区不支持" && return
    if [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        local api_code
        api_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://api.mistral.ai/v1/models" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        [[ "$api_code" == "401" || "$api_code" == "200" ]] && \
            print_result "Mistral AI" "ok" "可访问 (API 需认证)" || \
            print_result "Mistral AI" "ok" "主页可访问"
    else
        print_result "Mistral AI" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_character_ai() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://character.ai/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Character.AI" "err" "网络连接失败"; return; }
    [[ "$http_code" == "403" ]] && print_result "Character.AI" "no" "地区不支持" && return
    if [[ "$http_code" == "200" || "$http_code" == "307" ]]; then
        local neo_code
        neo_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://neo.character.ai/turns/" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        if [[ "$neo_code" == "400" || "$neo_code" == "401" || "$neo_code" == "405" ]]; then
            print_result "Character.AI" "ok" "可访问"
        elif [[ "$neo_code" == "403" ]]; then
            print_result "Character.AI" "warn" "主页可达 (API 受限)"
        else
            print_result "Character.AI" "ok" "可访问"
        fi
    else
        print_result "Character.AI" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_poe() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://poe.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Poe (Quora)" "err" "网络连接失败"; return; }
    [[ "$http_code" == "403" ]] && print_result "Poe (Quora)" "no" "地区不支持" && return
    if [[ "$http_code" == "200" || "$http_code" == "307" || "$http_code" == "302" ]]; then
        local api_code
        api_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://poe.com/api/settings" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        if [[ "$api_code" == "200" || "$api_code" == "401" || "$api_code" == "405" ]]; then
            print_result "Poe (Quora)" "ok" "可访问"
        else
            print_result "Poe (Quora)" "warn" "主页可达 (API: ${api_code})"
        fi
    else
        print_result "Poe (Quora)" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_sora() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://sora.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "OpenAI Sora" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|geo\|not-supported\|sorry' || [[ "$http_code" == "403" ]]; then
        print_result "OpenAI Sora" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "307" ]]; then
        print_result "OpenAI Sora" "ok" "可访问 (需要 ChatGPT Plus)"
    else
        print_result "OpenAI Sora" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_deepseek() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://chat.deepseek.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "DeepSeek" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|geo\|unavailable' || [[ "$http_code" == "403" ]]; then
        print_result "DeepSeek" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        local api_code
        api_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://api.deepseek.com/v1/models" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        [[ "$api_code" == "401" || "$api_code" == "200" ]] && \
            print_result "DeepSeek" "ok" "可访问 (API 需认证)" || \
            print_result "DeepSeek" "ok" "主页可访问"
    else
        print_result "DeepSeek" "err" "检测失败 (HTTP ${http_code})"
    fi
}

check_kimi() {
    local res
    res=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
        -o /dev/null -w "%{http_code}:%{url_effective}" \
        "https://kimi.moonshot.cn/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    local http_code="${res%%:*}" final_url="${res#*:}"
    [[ -z "$http_code" || "$http_code" == "000" ]] && { print_result "Kimi (月之暗面)" "err" "网络连接失败"; return; }
    if echo "$final_url" | grep -qi 'blocked\|geo\|unavailable' || [[ "$http_code" == "403" ]]; then
        print_result "Kimi (月之暗面)" "no" "地区不支持"
    elif [[ "$http_code" == "200" || "$http_code" == "301" || "$http_code" == "302" ]]; then
        local api_code
        api_code=$(curl $CURL_OPTS $PROXY_OPTS $USE_INTERFACE \
            -o /dev/null -w "%{http_code}" "https://api.moonshot.cn/v1/models" \
            -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
        if [[ "$api_code" == "401" || "$api_code" == "200" ]]; then
            print_result "Kimi (月之暗面)" "ok" "可访问 (API 需认证)"
        else
            print_result "Kimi (月之暗面)" "ok" "主页可访问"
        fi
    else
        print_result "Kimi (月之暗面)" "err" "检测失败 (HTTP ${http_code})"
    fi
}

# ── Run Groups ─────────────────────────────────────────────────
run_global_streaming() {
    section_header "全球流媒体  Global Streaming"
    check_netflix; check_disney_plus; check_amazon_prime
    check_apple_tv; check_hbo_max; check_hulu
    check_paramount_plus; check_peacock
}
run_asia_pacific() {
    section_header "亚太流媒体  Asia Pacific"
    check_hotstar; check_bahamut; check_abema; check_niconico; check_tvbanywhere
}
run_music_video() {
    section_header "音乐 & 短视频  Music & Short Video"
    check_spotify; check_youtube_premium; check_youtube_cdn; check_tiktok
}
run_ai_services() {
    section_header "AI 服务  AI Services"
    check_openai; check_gemini; check_claude; check_copilot; check_grok
    check_perplexity; check_mistral; check_character_ai; check_poe
    check_sora; check_deepseek; check_kimi
}
run_sports_uk() {
    section_header "体育 & 英国  Sports & UK"
    check_dazn; check_f1tv; check_bbc_iplayer
}
run_tools() {
    section_header "工具类  Utilities"
    check_steam
}
run_all() {
    run_global_streaming; run_asia_pacific; run_music_video
    run_ai_services; run_sports_uk; run_tools
}

# =================================================================
# System Info
# =================================================================
get_system_info() {
    if [[ -f /etc/os-release ]]; then
        SYS_OS=$(grep -oP '(?<=PRETTY_NAME=")[^"]+' /etc/os-release)
    elif [[ -f /etc/redhat-release ]]; then
        SYS_OS=$(cat /etc/redhat-release)
    else
        SYS_OS=$(uname -s)
    fi
    SYS_KERNEL=$(uname -r); SYS_ARCH=$(uname -m)
    SYS_CPU_MODEL=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ //')
    SYS_CPU_CORES=$(nproc 2>/dev/null || grep -c 'processor' /proc/cpuinfo)
    SYS_CPU_FREQ=$(grep -m1 'cpu MHz' /proc/cpuinfo | awk '{printf "%.0f MHz", $4}')
    local cpu_max; cpu_max=$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)
    [[ -n "$cpu_max" ]] && SYS_CPU_FREQ=$(awk "BEGIN{printf \"%.0f MHz\", ${cpu_max}/1000}")
    local mem_total mem_avail mem_used
    mem_total=$(awk '/MemTotal/{print $2}' /proc/meminfo)
    mem_avail=$(awk '/MemAvailable/{print $2}' /proc/meminfo)
    mem_used=$((mem_total - mem_avail))
    SYS_RAM_TOTAL=$(awk "BEGIN{printf \"%.1f GB\", ${mem_total}/1024/1024}")
    SYS_RAM_USED=$(awk "BEGIN{printf \"%.1f GB\", ${mem_used}/1024/1024}")
    local swap_total swap_free swap_used
    swap_total=$(awk '/SwapTotal/{print $2}' /proc/meminfo)
    swap_free=$(awk '/SwapFree/{print $2}' /proc/meminfo)
    swap_used=$((swap_total - swap_free))
    if [[ "$swap_total" -gt 0 ]]; then
        SYS_SWAP=$(awk "BEGIN{printf \"%.1f / %.1f GB\", ${swap_used}/1024/1024, ${swap_total}/1024/1024}")
    else
        SYS_SWAP="未启�?/ Disabled"
    fi
    SYS_DISK=$(df -h / | tail -1 | awk '{print $3 " / " $2 " (" $5 " used)"}')
    SYS_LOAD=$(awk '{print $1, $2, $3}' /proc/loadavg)
    local uptime_sec; uptime_sec=$(awk '{print int($1)}' /proc/uptime)
    SYS_UPTIME="$((uptime_sec/86400))�?$(((uptime_sec%86400)/3600))�?$(((uptime_sec%3600)/60))�?
    SYS_VIRT="物理�?/ Bare Metal"
    if [[ -f /proc/1/cgroup ]] && grep -qa docker /proc/1/cgroup 2>/dev/null; then SYS_VIRT="Docker"
    elif [[ -f /proc/1/cgroup ]] && grep -qa lxc /proc/1/cgroup 2>/dev/null; then SYS_VIRT="LXC"
    elif [[ -f /proc/user_beancounters ]]; then SYS_VIRT="OpenVZ"
    elif grep -qa "QEMU\|kvm-clock" /proc/cpuinfo 2>/dev/null; then SYS_VIRT="KVM"
    elif grep -qa "VMware" /sys/class/dmi/id/product_name 2>/dev/null; then SYS_VIRT="VMware"
    elif grep -qa "Microsoft Corporation" /sys/class/dmi/id/sys_vendor 2>/dev/null; then SYS_VIRT="Hyper-V"
    elif [[ -d /proc/xen ]]; then SYS_VIRT="Xen"
    elif command_exists systemd-detect-virt; then
        local sv; sv=$(systemd-detect-virt 2>/dev/null)
        [[ "$sv" != "none" && -n "$sv" ]] && SYS_VIRT="$sv"
    fi
    SYS_TCP_CC=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo "unknown")
    SYS_TCP_QDISC=$(sysctl -n net.core.default_qdisc 2>/dev/null || echo "unknown")
}

show_system_info() {
    get_system_info
    section_header "系统信息  System Information"
    echo ""
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "操作系统 OS:"    "$SYS_OS"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "内核 Kernel:"    "$SYS_KERNEL"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "架构 Arch:"      "$SYS_ARCH"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "虚拟�?Virt:"    "$SYS_VIRT"
    echo ""
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "CPU 型号:"               "$SYS_CPU_MODEL"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s �? @  %s${PLAIN}\n" "CPU 核心/频率:" "$SYS_CPU_CORES" "$SYS_CPU_FREQ"
    echo ""
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s / %s${PLAIN}\n" "内存 (�?�?:"  "$SYS_RAM_USED" "$SYS_RAM_TOTAL"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "Swap 交换分区:"   "$SYS_SWAP"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "根磁�?Disk:"     "$SYS_DISK"
    echo ""
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "运行时间 Uptime:" "$SYS_UPTIME"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"  "系统负载 Load:"   "$SYS_LOAD"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s / %s${PLAIN}\n" "TCP 优化:" "$SYS_TCP_CC" "$SYS_TCP_QDISC"
    echo ""
}

# =================================================================
# Disk I/O Test
# =================================================================
disk_io_test() {
    section_header "磁盘 I/O 测试  Disk I/O Test"
    echo ""
    local test_file="/tmp/.vpscheckr_io_$$"
    local disk_type="未知 / Unknown"
    local root_dev; root_dev=$(df / | tail -1 | awk '{print $1}' | sed 's/[0-9]*$//' | sed 's|/dev/||')
    if [[ -f "/sys/block/${root_dev}/queue/rotational" ]]; then
        local rot; rot=$(cat "/sys/block/${root_dev}/queue/rotational")
        [[ "$rot" == "0" ]] && disk_type="SSD / NVMe" || disk_type="HDD 机械硬盘"
    fi
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n" "磁盘类型 Type:" "$disk_type"
    echo ""
    echo -e "  ${BLUE}正在执行顺序写入测试...${PLAIN}"
    local w1 w2 w3
    w1=$(LANG=C dd if=/dev/zero of="${test_file}_1" bs=512K count=256 conv=fdatasync 2>&1 | awk -F, '{io=$NF} END{print io}' | sed 's/^ *//')
    w2=$(LANG=C dd if=/dev/zero of="${test_file}_2" bs=512K count=256 conv=fdatasync 2>&1 | awk -F, '{io=$NF} END{print io}' | sed 's/^ *//')
    w3=$(LANG=C dd if=/dev/zero of="${test_file}_3" bs=512K count=256 conv=fdatasync 2>&1 | awk -F, '{io=$NF} END{print io}' | sed 's/^ *//')
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s  %s  %s${PLAIN}\n" "顺序写入 (3�?:" "$w1" "$w2" "$w3"
    echo -e "  ${BLUE}正在执行顺序读取测试...${PLAIN}"
    sync; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true
    local r1; r1=$(LANG=C dd if="${test_file}_1" of=/dev/null bs=512K 2>&1 | awk -F, '{io=$NF} END{print io}' | sed 's/^ *//')
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n" "顺序读取:" "$r1"
    echo -e "  ${BLUE}正在执行 4K 随机写入测试...${PLAIN}"
    local rw; rw=$(LANG=C dd if=/dev/urandom of="${test_file}_r" bs=4K count=4096 conv=fdatasync 2>&1 | awk -F, '{io=$NF} END{print io}' | sed 's/^ *//')
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n" "4K 随机写入:" "$rw"
    rm -f "${test_file}_1" "${test_file}_2" "${test_file}_3" "${test_file}_r" 2>/dev/null
    echo ""
}

# =================================================================
# Latency Test
# =================================================================
latency_test() {
    section_header "网络延迟  Latency Test"
    echo ""
    local targets=(
        "Google:www.google.com"
        "Cloudflare DNS:1.1.1.1"
        "Netflix CDN:nflxvideo.net"
        "YouTube CDN:googlevideo.com"
        "OpenAI API:api.openai.com"
        "Gemini AI:gemini.google.com"
        "Disney+ CDN:disney-plus.net"
        "CloudFront:cloudfront.net"
        "Fastly CDN:fastly.net"
        "Akamai CDN:akamai.net"
    )
    for item in "${targets[@]}"; do
        local name="${item%%:*}" host="${item#*:}"
        local padded; padded=$(printf "%-26s" "$name")
        local latency; latency=$(curl -o /dev/null -s -w "%{time_connect}" \
            $PROXY_OPTS $USE_INTERFACE \
            --connect-timeout 5 --max-time 8 "https://${host}" 2>/dev/null)
        if [[ -z "$latency" || "$latency" == "0.000000" ]]; then
            recho "  ${WHITE}${padded}${PLAIN}  ${RED}超时 / Timeout${PLAIN}"; continue
        fi
        local ms; ms=$(awk "BEGIN{printf \"%.0f\", ${latency}*1000}" 2>/dev/null)
        [[ -z "$ms" || "$ms" == "0" ]] && { recho "  ${WHITE}${padded}${PLAIN}  ${RED}超时${PLAIN}"; continue; }
        local color
        [[ "$ms" -lt 80 ]] && color="$GREEN" || { [[ "$ms" -lt 200 ]] && color="$YELLOW" || color="$RED"; }
        recho "  ${WHITE}${padded}${PLAIN}  ${color}${ms} ms${PLAIN}"
    done
    echo ""
}

# =================================================================
# IPv6 Check
# =================================================================
check_ipv6() {
    section_header "IPv6 检�? IPv6 Connectivity"
    echo ""
    local ipv6_addr; ipv6_addr=$(curl -6 --max-time 8 -s "https://api6.ipify.org" 2>/dev/null)
    if [[ -z "$ipv6_addr" ]]; then
        recho "  ${RED}�?{PLAIN}  $(printf "%-32s" "IPv6 出口地址")  ${RED}不支�?/ Not Supported${PLAIN}"
        echo ""; return
    fi
    recho "  ${GREEN}�?{PLAIN}  ${WHITE}$(printf "%-32s" "IPv6 出口地址")${PLAIN}  ${GREEN}${ipv6_addr}${PLAIN}"
    local v6_netflix; v6_netflix=$(curl -6 --max-time 8 -s -o /dev/null -w "%{http_code}" \
        "https://www.netflix.com/title/70143836" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ "$v6_netflix" == "200" ]] && \
        recho "  ${GREEN}�?{PLAIN}  ${WHITE}$(printf "%-32s" "Netflix (IPv6)")${PLAIN}  ${GREEN}已解�?{PLAIN}" || \
        recho "  ${RED}�?{PLAIN}  ${DIM}$(printf "%-32s" "Netflix (IPv6)")${PLAIN}  ${RED}已屏�?(${v6_netflix})${PLAIN}"
    local v6_yt; v6_yt=$(curl -6 --max-time 8 -s -o /dev/null -w "%{http_code}" \
        "https://www.youtube.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ "$v6_yt" == "200" ]] && \
        recho "  ${GREEN}�?{PLAIN}  ${WHITE}$(printf "%-32s" "YouTube (IPv6)")${PLAIN}  ${GREEN}可访�?{PLAIN}" || \
        recho "  ${RED}�?{PLAIN}  ${DIM}$(printf "%-32s" "YouTube (IPv6)")${PLAIN}  ${RED}不可�?(${v6_yt})${PLAIN}"
    local v6_openai; v6_openai=$(curl -6 --max-time 8 -s -o /dev/null -w "%{http_code}" \
        "https://chat.openai.com/" -H "User-Agent: ${UA_BROWSER}" 2>/dev/null)
    [[ "$v6_openai" == "200" || "$v6_openai" == "307" ]] && \
        recho "  ${GREEN}�?{PLAIN}  ${WHITE}$(printf "%-32s" "ChatGPT (IPv6)")${PLAIN}  ${GREEN}可访�?{PLAIN}" || \
        recho "  ${RED}�?{PLAIN}  ${DIM}$(printf "%-32s" "ChatGPT (IPv6)")${PLAIN}  ${RED}不可�?(${v6_openai})${PLAIN}"
    echo ""
}

# =================================================================
# Back-route (routing) check
# =================================================================
_quick_trace_one() {
    local target_ip="$1" isp_code="$2"
    local hops=""
    if command_exists traceroute; then
        hops=$(traceroute -n -q 1 -w 3 -m 20 "$target_ip" 2>/dev/null | tail -n +2)
    elif command_exists tracepath; then
        hops=$(tracepath -n "$target_ip" 2>/dev/null)
    fi
    local summary="无路由工�?(请安�?traceroute)"
    if [[ -n "$hops" ]]; then
        local last_ip; last_ip=$(echo "$hops" | grep -oP '(\d{1,3}\.){3}\d{1,3}' | tail -1)
        if [[ -n "$last_ip" ]]; then
            local geo; geo=$(curl --max-time 5 -s "http://ip-api.com/json/${last_ip}?fields=country,countryCode,isp" 2>/dev/null)
            local cc isp
            cc=$(echo "$geo"  | grep -oP '"countryCode"\s*:\s*"\K[^"]+')
            isp=$(echo "$geo" | grep -oP '"isp"\s*:\s*"\K[^"]+')
            summary="${cc:-?}  ${isp:-Unknown ISP}"
        else
            summary="无法追踪 (ICMP 可能被过�?"
        fi
    fi
    ROUTE_SUMMARY[$isp_code]="$summary"
}

run_quick_routing() {
    echo -e " ${BLUE}正在检测回程路�?..${PLAIN}  ${DIM}(电信/联�?移动/教育�?广电)${PLAIN}"
    _quick_trace_one "202.96.128.86"    "CT"  &
    local pid_ct=$!
    _quick_trace_one "210.22.97.1"      "CU"  &
    local pid_cu=$!
    _quick_trace_one "211.136.112.200"  "CM"  &
    local pid_cm=$!
    _quick_trace_one "202.112.0.36"     "EDU" &
    local pid_edu=$!
    _quick_trace_one "39.134.68.1"      "CBN" &
    local pid_cbn=$!
    wait "$pid_ct" "$pid_cu" "$pid_cm" "$pid_edu" "$pid_cbn" 2>/dev/null
}

check_china_routing() {
    section_header "回程路由检�? China Back-Route"
    echo ""
    run_quick_routing
    local isp_labels=("CT:电信 China Telecom" "CU:联�?China Unicom" "CM:移动 China Mobile" "EDU:教育�?CERNET" "CBN:广电 CABLETV")
    for item in "${isp_labels[@]}"; do
        local code="${item%%:*}" label="${item#*:}"
        local padded; padded=$(printf "%-28s" "$label")
        recho "  ${WHITE}${padded}${PLAIN}  ${GREEN}${ROUTE_SUMMARY[$code]:-未检测}${PLAIN}"
    done
    echo ""
}

# =================================================================
# Dependencies auto-install
# =================================================================
check_deps() {
    local missing=()
    for cmd in curl grep awk sed; do
        command_exists "$cmd" || missing+=("$cmd")
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        echo -e " ${YELLOW}缺少依赖: ${missing[*]}，正在尝试自动安�?..${PLAIN}"
        if   command_exists apt-get; then apt-get install -y -q "${missing[@]}" >/dev/null 2>&1
        elif command_exists yum;     then yum install -y -q "${missing[@]}" >/dev/null 2>&1
        elif command_exists dnf;     then dnf install -y -q "${missing[@]}" >/dev/null 2>&1
        elif command_exists apk;     then apk add --quiet "${missing[@]}" >/dev/null 2>&1
        else echo -e " ${RED}无法自动安装，请手动安装: ${missing[*]}${PLAIN}"; fi
    fi
}

# =================================================================
# IP Analysis Panel
# =================================================================
show_ip_analysis() {
    echo ""
    print_double_line
    echo -e " ${BOLD}${CYAN}🌐 节点信息  Node Information${PLAIN}"
    print_line
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s${PLAIN}\n"         "IP 地址:"       "${LOCAL_IP_MASKED}"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s, %s${PLAIN}\n"     "地理位置 Geo:"   "${LOCAL_CITY:-未知}" "${LOCAL_COUNTRY:-未知}"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}AS%-6s  %s${PLAIN}\n" "ASN / 机构:"     "${LOCAL_ASN:-?}" "${LOCAL_ORG:-未知}"
    printf "  ${WHITE}%-22s${PLAIN} ${GREEN}%s  %s${PLAIN}\n"     "IP 类型:"        "${IP_TYPE_ICON:-🔹}" "${IP_TYPE:-未知}"
    echo ""
    printf "  ${WHITE}%-22s${PLAIN} " "风险评分 Risk:"
    draw_bar "${IP_RISK_SCORE:-0}"
    printf "  ${WHITE}%-22s${PLAIN} ${WHITE}%s${PLAIN}\n" "黑名单状�?"    "${IP_BLACKLIST_STATUS:-未检测}"
    printf "  ${WHITE}%-22s${PLAIN} ${WHITE}%s${PLAIN}\n" "欺诈评分 Scam:" "${SCAM_SCORE:-0}"
    echo ""
    local any_route=0
    for code in CT CU CM EDU CBN; do
        [[ -n "${ROUTE_SUMMARY[$code]}" ]] && any_route=1 && break
    done
    if [[ "$any_route" -eq 1 ]]; then
        printf "  ${WHITE}%-22s${PLAIN}\n" "回程路由 Routes:"
        for item in "CT:电信" "CU:联�? "CM:移动" "EDU:教育�? "CBN:广电"; do
            local code="${item%%:*}" label="${item#*:}"
            printf "    ${DIM}%-10s${PLAIN}  ${GREEN}%s${PLAIN}\n" "$label" "${ROUTE_SUMMARY[$code]:-检测中}"
        done
        echo ""
    fi
    print_double_line
    echo ""
}

# =================================================================
# Summary + Affiliate Sponsor Block
# =================================================================
show_summary() {
    calc_stream_score
    save_history
    echo ""
    print_double_line
    echo -e " ${BOLD}${CYAN}📊 检测汇�? Detection Summary${PLAIN}"
    print_line
    printf "  ${WHITE}%-26s${PLAIN} ${GREEN}%d${PLAIN}\n"  "�?已解�?/ Unlocked:"  "$UNLOCKED_COUNT"
    printf "  ${WHITE}%-26s${PLAIN} ${RED}%d${PLAIN}\n"    "�?已屏�?/ Blocked:"   "$BLOCKED_COUNT"
    printf "  ${WHITE}%-26s${PLAIN} ${YELLOW}%d${PLAIN}\n" "�?检测失�?/ Failed:"  "$FAILED_COUNT"
    printf "  ${WHITE}%-26s${PLAIN} ${WHITE}%d${PLAIN}\n"  "🔢 总计 / Total:"        "$TOTAL_CHECKS"
    echo ""
    printf "  ${WHITE}%-26s${PLAIN} " "流媒体友好度 Score:"
    draw_score_bar "$IP_STREAM_SCORE"
    show_history_diff
    print_double_line
    echo ""
    echo -e " ${DIM}觉得好用？给�?�?Star 支持一下！${PLAIN}"
    echo -e " ${CYAN}https://github.com/ryantryor/vpscheckr${PLAIN}"
    echo ""
    echo -e " ${BOLD}${YELLOW}💰 精选推�? Recommended Services${PLAIN}"
    print_thin_line
    echo -e "  ${GREEN}🖥  RackNerd${PLAIN}           ${DIM}高性价�?VPS / Budget KVM VPS${PLAIN}"
    echo -e "      ${CYAN}https://my.racknerd.com/aff.php?aff=18441${PLAIN}"
    echo ""
    echo -e "  ${GREEN}🚀 RunPod${PLAIN}             ${DIM}GPU 云服务器 / GPU Cloud Platform${PLAIN}"
    echo -e "      ${CYAN}https://runpod.io?ref=ut0jez4s${PLAIN}"
    echo ""
    echo -e "  ${GREEN}🏎  搬瓦�?BandwagonHost${PLAIN}  ${DIM}CN2 GIA 精品直连线路${PLAIN}"
    echo -e "      ${CYAN}https://bandwagonhost.com/aff.php?aff=80854${PLAIN}"
    echo ""
    echo -e "  ${GREEN}🎨 哩布哩布AI${PLAIN}         ${DIM}AI 绘画创作平台 / AI Image Generation${PLAIN}"
    echo -e "      ${CYAN}https://www.liblib.art/viphome?referralCode=sW2nzHV5${PLAIN}"
    echo ""
    echo -e "  ${GREEN}☁️  阿里�?{PLAIN}             ${DIM}新用户专�?9 折优�?/ 10% OFF for new users${PLAIN}"
    echo -e "      ${CYAN}https://www.aliyun.com/minisite/goods?userCode=tdk43jyw${PLAIN}"
    echo ""
    echo -e "  ${GREEN}🐧 腾讯�?{PLAIN}             ${DIM}企业级云服务�?/ Tencent Cloud Server${PLAIN}"
    echo -e "      ${CYAN}https://curl.qcloud.com/7EQPRMGF${PLAIN}"
    print_thin_line
    echo ""
}

# =================================================================
# Interactive Menu
# =================================================================
show_menu() {
    while true; do
        show_header
        show_ip_analysis
        print_double_line
        echo -e " ${BOLD}${CYAN}📋 检测菜�? Detection Menu${PLAIN}"
        print_line
        echo -e "  ${GREEN} 1${PLAIN}. 全部检�? All Checks ${DIM}(推荐 / Recommended)${PLAIN}"
        echo -e "  ${GREEN} 2${PLAIN}. 全球流媒�? Netflix / Disney+ / HBO / Hulu / Prime..."
        echo -e "  ${GREEN} 3${PLAIN}. 亚太流媒�? HotStar / 動畫�?/ AbemaTV / NicoNico..."
        echo -e "  ${GREEN} 4${PLAIN}. 音乐 & 短视�? Spotify / YouTube Premium / TikTok"
        echo -e "  ${GREEN} 5${PLAIN}. AI 服务  ChatGPT / Gemini / Claude / Grok / DeepSeek..."
        echo -e "  ${GREEN} 6${PLAIN}. 体育 & 英国  DAZN / F1 TV / BBC iPlayer"
        echo -e "  ${GREEN} 7${PLAIN}. 工具�? Steam 货币�?
        echo -e "  ${GREEN} 8${PLAIN}. 延迟测试  各大 CDN & AI 平台延迟"
        echo -e "  ${GREEN} 9${PLAIN}. IPv6 检�? IPv6 可用�?& 流媒�?
        print_thin_line
        echo -e "  ${CYAN}10${PLAIN}. 系统信息  CPU / 内存 / 磁盘 / 虚拟�?
        echo -e "  ${CYAN}11${PLAIN}. 磁盘 I/O  顺序读写 + 4K 随机�?
        echo -e "  ${CYAN}12${PLAIN}. 回程路由  中国三网 / 教育�?/ 广电"
        print_thin_line
        echo -e "  ${YELLOW} s${PLAIN}. 推荐服务�? VPS / GPU �?/ AI 平台精�?
        echo -e "  ${YELLOW} u${PLAIN}. 仅显示已解锁  Show Unlocked Only"
        echo -e "  ${RED} 0${PLAIN}. 退�? Exit"
        print_double_line
        echo -ne " ${BOLD}请选择 / Select (0-12/s/u): ${PLAIN}"
        read -r choice
        TOTAL_CHECKS=0; UNLOCKED_COUNT=0; FAILED_COUNT=0; BLOCKED_COUNT=0
        show_header
        show_ip_analysis
        case "$choice" in
            1)  run_all ;;
            2)  run_global_streaming ;;
            3)  run_asia_pacific ;;
            4)  run_music_video ;;
            5)  run_ai_services ;;
            6)  run_sports_uk ;;
            7)  run_tools ;;
            8)  latency_test ;;
            9)  check_ipv6 ;;
            10) show_system_info ;;
            11) disk_io_test ;;
            12) check_china_routing ;;
            s|S) show_sponsor; continue ;;
            u|U) SHOW_ONLY_UNLOCKED=1; run_all ;;
            0)  echo -e "\n ${CYAN}感谢使用 VPScheckr！再�?/ Goodbye!${PLAIN}\n"; exit 0 ;;
            *)  echo -e " ${RED}无效选择，请重试 / Invalid choice${PLAIN}"; sleep 1; continue ;;
        esac
        show_summary
        echo -ne " ${DIM}�?Enter 返回菜单 / Press Enter to go back...${PLAIN}"
        read -r
    done
}

# =================================================================
# Usage / Help
# =================================================================
usage() {
    cat <<EOF

${BOLD}用法 / Usage:${PLAIN} $0 [Options]

  ${GREEN}-I <iface>${PLAIN}   指定出口网卡 (e.g. -I eth0)
  ${GREEN}-P <proxy>${PLAIN}   使用代理 (e.g. -P socks5://127.0.0.1:1080)
  ${GREEN}-r <num>${PLAIN}     直接运行指定检�?
               1=全部  2=全球流媒�? 3=亚太  4=音乐短视�?               5=AI服务  6=体育英国  7=工具
               8=延迟  9=IPv6  10=系统信息  11=磁盘IO  12=回程路由
  ${GREEN}-u${PLAIN}          仅显示已解锁服务 / show unlocked only
  ${GREEN}-o <file>${PLAIN}    保存纯文本报�?(e.g. -o /tmp/report.txt)
  ${GREEN}-h${PLAIN}          显示帮助 / show help

${BOLD}一键运�?/ One-liner:${PLAIN}
  bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh)

${BOLD}示例 / Examples:${PLAIN}
  $0                              # 交互式菜�?  $0 -r 1                         # 全部检�?  $0 -r 5 -u                      # 仅看可用 AI 服务
  $0 -r 1 -o /tmp/vps_report.txt  # 全检并保存报�?
EOF
}

parse_args() {
    local direct_run=""
    while getopts "I:P:r:uo:h" opt; do
        case $opt in
            I) USE_INTERFACE="--interface $OPTARG" ;;
            P) PROXY_OPTS="-x $OPTARG" ;;
            r) direct_run="$OPTARG" ;;
            u) SHOW_ONLY_UNLOCKED=1 ;;
            o) SAVE_REPORT=1; REPORT_FILE="$OPTARG" ;;
            h) usage; exit 0 ;;
            *) usage; exit 1 ;;
        esac
    done
    echo "$direct_run"
}

# =================================================================
# Main Entry Point
# =================================================================
main() {
    check_deps
    local direct_run
    direct_run=$(parse_args "$@")

    show_header
    show_sponsor

    echo -e " ${BLUE}正在分析节点信息，请稍�?.. / Analyzing node info...${PLAIN}"
    load_history
    get_ip_info
    detect_ip_type
    assess_ip_risk
    run_quick_routing

    if [[ -n "$direct_run" ]]; then
        show_header
        show_ip_analysis
        case "$direct_run" in
            1)  run_all ;;
            2)  run_global_streaming ;;
            3)  run_asia_pacific ;;
            4)  run_music_video ;;
            5)  run_ai_services ;;
            6)  run_sports_uk ;;
            7)  run_tools ;;
            8)  latency_test ;;
            9)  check_ipv6 ;;
            10) show_system_info ;;
            11) disk_io_test ;;
            12) check_china_routing ;;
            *)  echo -e "${RED}无效�?-r 参数，范�? 1-12${PLAIN}"; exit 1 ;;
        esac
        show_summary
        if [[ "$SAVE_REPORT" -eq 1 && -n "$REPORT_FILE" ]]; then
            printf '%b' "$REPORT_BUFFER" | sed 's/\x1b\[[0-9;]*m//g' > "$REPORT_FILE"
            echo -e " ${GREEN}�?报告已保�?/ Report saved: ${REPORT_FILE}${PLAIN}"
        fi
    else
        show_menu
    fi
}

main "$@"
