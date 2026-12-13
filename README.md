# 响水影城订票技能

把江苏响水四家影院（润生、陈家港蓝海、爱琴海巨幕、大地 4D）的实时排片、选座、下单能力，装进你自己的智能体。

数据直接来自影院售票系统，不是网络搜索的结果。

## 一键安装

```bash
curl -fsSL https://xs1.qingjucloud.com/skill/piaohaha/install.sh | bash -s -- agt_你的令牌
```

令牌在「票哈哈」小程序里生成：我的 → AI 订票助手 → 生成接入配置。

## 安装脚本做了什么

1. 把技能装进本机已有的智能体技能目录：OpenClaw、Claude Code、Codex
2. 给支持 MCP 的客户端写配置：Claude Code、LM Studio、Cursor
3. 用令牌调一次接口，验证是否有效

已有配置文件会先备份为 `.bak-时间戳`。

## 支持的能力

| 工具 | 作用 |
| --- | --- |
| cinema_list | 查影院门店与地址 |
| movie_list | 查某影院在售影片 |
| showtime_dates | 查某片有排期的日期 |
| showtime_list | 查某天场次与价格 |
| seat_map | 查座位图与推荐连坐 |
| hold_seats | 锁座（约 10 分钟，不扣款） |
| create_order | 锁座转待支付订单 |
| order_status | 查支付状态与取票码 |
| pay_link | 取支付链接与小程序码 |

## 它做不到什么

- 读不到会员卡密码
- 不能扣款、不能转账
- 不能退款、改签、转赠
- 支付必须由用户本人在微信里完成

## MCP 接入

```
POST https://xs1.qingjucloud.com/api/mcp
Authorization: Bearer agt_xxx
```

协议：MCP Streamable HTTP（JSON-RPC 2.0），无状态。

## 卸载

```bash
rm -rf ~/.openclaw/skills/piaohaha ~/.claude/skills/piaohaha ~/.codex/skills/piaohaha
```

并把 `~/.lmstudio/mcp.json`、`~/.cursor/mcp.json` 里的 `piaohaha` 条目删掉。

## 网络说明

GitHub 只用于查看源码和提问题。安装脚本从 `xs1.qingjucloud.com` 下载，国内访问稳定。

## 安全

令牌等同于你的会员身份，等同于能查你自己的订单。请勿提交到仓库、转发给他人。技能目录里的 `token.txt` 权限为 600。

怀疑泄露时，在小程序里点「重新生成」，旧令牌立即失效，再重跑一次安装命令。
