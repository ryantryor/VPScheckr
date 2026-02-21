# VPScheckr 🛡️

> **VPS 全能检测脚本 · VPS All-in-One Detection Script**
>
> 一条命令，全面了解你的 VPS 节点质量 · One command to fully understand your VPS node quality

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Bash](https://img.shields.io/badge/Shell-Bash%204%2B-blue.svg)](https://www.gnu.org/software/bash/)
[![GitHub Stars](https://img.shields.io/github/stars/ryantryor/vpscheckr?style=social)](https://github.com/ryantryor/vpscheckr)

---

## 🚀 一键运行 · Quick Start

```bash
bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh)
```

或者指定检测项目直接运行 / Or run a specific check directly:

```bash
# 全部检测 / Run all checks
bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh) -r 1

# 仅检测 AI 服务 / AI services only
bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh) -r 5

# 通过代理运行 / Run via proxy
bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh) -P socks5://127.0.0.1:1080 -r 1

# 保存报告 / Save report
bash <(curl -sL https://raw.githubusercontent.com/ryantryor/vpscheckr/main/vpscheckr.sh) -r 1 -o /tmp/vps_report.txt
```

---

## ✨ 功能特性 · Features

| 类别 / Category | 内容 / Details |
|---|---|
| 🎬 **全球流媒体** | Netflix · Disney+ · HBO Max · Hulu · Amazon Prime · Apple TV+ · Paramount+ · Peacock |
| 🌏 **亚太流媒体** | HotStar · 巴哈姆特動畫瘋 · AbemaTV · NicoNico · TVBAnywhere+ |
| 🎵 **音乐 & 短视频** | Spotify · YouTube Premium · YouTube CDN · TikTok |
| 🤖 **AI 服务** | ChatGPT · OpenAI API · Gemini · Claude · Microsoft Copilot · Grok · Perplexity · Mistral · Character.AI · Poe · Sora · DeepSeek · Kimi |
| ⚽ **体育 & 英国** | DAZN · F1 TV · BBC iPlayer |
| 🎮 **工具类** | Steam 货币区 |
| 🌐 **网络质量** | 延迟测试 (10 CDN 节点) · IPv6 可用性 + 流媒体 · 回程路由 (五网) |
| 🖥️ **系统信息** | CPU / 内存 / 磁盘 / 虚拟化 / 负载 / TCP 优化 |
| 💾 **磁盘 I/O** | 顺序读写 (3次) · 4K 随机写入 |
| 📊 **辅助功能** | IP 风险评分 · AbuseIPDB + Scamalytics · 历史对比 · 报告导出 |

---

## 📋 菜单选项 · Menu Options

```
 1. 全部检测 All Checks (推荐)
 2. 全球流媒体
 3. 亚太流媒体
 4. 音乐 & 短视频
 5. AI 服务
 6. 体育 & 英国
 7. 工具类
 8. 延迟测试
 9. IPv6 检测
10. 系统信息
11. 磁盘 I/O 测试
12. 回程路由检测
 s. 推荐服务商
 u. 仅显示已解锁
 0. 退出
```

---

## ⚙️ 命令行参数 · CLI Options

```
-I <网卡>    指定出口网卡 (e.g. -I eth0)
-P <代理>    使用代理 (e.g. -P socks5://127.0.0.1:1080)
-r <编号>    直接运行指定检测 (1-12)
-u          仅显示已解锁服务
-o <文件>    保存纯文本报告
-h          显示帮助
```

---

## 🖥️ 兼容性 · Compatibility

| 发行版 | 状态 |
|---|---|
| Ubuntu 18.04+ | ✅ |
| Debian 9+ | ✅ |
| CentOS 7+ / Rocky / Alma | ✅ |
| Alpine Linux | ✅ |
| Arch Linux | ✅ |

**依赖 / Dependencies:** `bash 4.0+` `curl` `grep` `awk` `sed`（缺少时自动安装 / auto-installed if missing）

---

## 💰 精选推荐 · Recommended Services

如果这个脚本帮助了你，欢迎通过以下推荐链接注册，感谢你的支持！

If this script helped you, registering through the links below supports this project. Thank you!

| 服务 / Service | 说明 / Description | 链接 / Link |
|---|---|---|
| 🖥️ **RackNerd** | 高性价比 KVM VPS / Budget VPS | [立即注册](https://my.racknerd.com/aff.php?aff=18441) |
| 🚀 **RunPod** | GPU 云服务器 / GPU Cloud | [立即注册](https://runpod.io?ref=ut0jez4s) |
| 🏎️ **搬瓦工 BandwagonHost** | CN2 GIA 精品线路 | [立即注册](https://bandwagonhost.com/aff.php?aff=80854) |
| 🎨 **哩布哩布AI** | AI 绘画创作平台 | [立即注册](https://www.liblib.art/viphome?referralCode=sW2nzHV5) |
| ☁️ **阿里云** | 新用户专属 9 折优惠 | [立即领取](https://www.aliyun.com/minisite/goods?userCode=tdk43jyw) |
| 🐧 **腾讯云** | 企业级云服务器 | [立即注册](https://curl.qcloud.com/7EQPRMGF) |

---

## 📸 截图预览 · Screenshots

> 运行后终端显示节点 IP 信息、风险评分、16 类检测结果及汇总信息，支持历史对比。
>
> After running, the terminal displays node IP info, risk score, 16 detection categories, summary, and history comparison.

---

## 🙏 致谢 · Credits

本项目基于 [adsorgcn/vpscheck](https://github.com/adsorgcn/vpscheck) 进行深度定制与扩展。

This project is deeply customized and extended from [adsorgcn/vpscheck](https://github.com/adsorgcn/vpscheck).

---

## 📄 License

MIT License © 2025 [RyanTryor](https://github.com/ryantryor)
