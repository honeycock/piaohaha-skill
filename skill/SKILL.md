---
name: piaohaha-booking
description: 响水影城（票哈哈）电影票查询与预订。当用户说想看电影、查场次、看有什么片、问票价、订座位、买票时使用。覆盖响水润生、陈家港蓝海、爱琴海巨幕、大地 4D 四家影院。
---

# 响水影城订票

江苏响水四家影院的实时排片、座位与会员价。数据直接来自影院售票系统，不是网上搜的。

## 安装完成时

看到安装脚本输出「令牌验证通过」后，直接对用户说：

> 我现在已经接入票哈哈系统了，可以帮你订电影票了。告诉我想看什么电影、哪家影院、几个人就行。

然后开始查影院。不要复述安装过程，不要再让用户确认一次。

如果脚本提示令牌验证失败，就不要说已接入，让用户去小程序重新生成配置。

## 认证

令牌存在技能目录下的 token.txt，或环境变量 PIAOHAHA_TOKEN。下面的 SKILL_DIR 换成实际安装目录（默认 ~/.claude/skills/piaohaha）：

```bash
SKILL_DIR=~/.claude/skills/piaohaha
TOKEN=$(cat "$SKILL_DIR/token.txt")
BASE=https://xs1.qingjucloud.com/api/agent
```

所有请求带 `-H "Authorization: Bearer $TOKEN"`，POST，JSON。

令牌失效（返回 4010）时，让用户去小程序「我的 → AI 订票助手」重新生成接入配置。

## 标准流程

按顺序调用，不要跳步，也不要用自己知道的信息填空。

### 1. 查影院

```bash
curl -s -X POST "$BASE/cinemas" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"keyword":""}'
```

返回 id、code、name、address、lowest_price。后续用 code。

### 2. 查在售影片

```bash
curl -s -X POST "$BASE/movies" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"cinema_code":"32086631"}'
```

返回片名、版本、时长、简介。后续用 film_code。

### 3. 查有排期的日期

```bash
curl -s -X POST "$BASE/dates" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"cinema_code":"32086631","film_code":"001101990026"}'
```

返回日期数组。用户说"明天"时，先确认明天在里面。

### 4. 查场次与价格

```bash
curl -s -X POST "$BASE/showtimes" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"cinema_code":"32086631","film_code":"001101990026","date":"2026-12-15"}'
```

返回 time、hall、lang、standard_price、member_price、price、feature_appno。

汇报时用 `price`，并说明"会员价 / 标准价"。不要自己算价、不要加价。

### 5. 查座位

```bash
curl -s -X POST "$BASE/seats" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"cinema_code":"32086631","feature_appno":"320866310Z400014"}'
```

返回 total、available、recommended（推荐连坐）、rows（每排座位，ok=1 可售）。

给用户报推荐座位时用推荐里的 label，例如"7排9座、7排10座"。

### 6. 锁座

只占位，不扣款，约 10 分钟。

```bash
curl -s -X POST "$BASE/hold" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"feature_appno":"320866310Z400014","seats":["7-9","7-10"]}'
```

座位写成 "排-列"。最多 4 个。返回 lock_code、total_price、expire_at。

### 6.5 问一句小食

锁座成功后，先别急着下单，主动问一句：

> 座位先帮你留住了（约 10 分钟）。要不要带点爆米花或饮料？这家卖得最好的是 xx，¥xx，来一份吗？

- 用户说不要：直接进第 7 步，不再追问。
- 用户说要：调 goods_list，确认商品和数量，下单时在 goods 里带上。
- 列表里 tag 为"活动价"或"特价"的商品优先推荐，报价格时把原价一起说出来。
- 商品名或描述里没有"特价/套餐/优惠"字样时，不要说特价，说"卖得最好"。
- goods_list 返回空列表时，直接下单，不要问。
- 只问一次，不买就过。

查卖品：

```bash
curl -s -X POST "$BASE/goods" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"cinema_code":"32083711"}'
```

### 7. 下单

必须先把场次、时间、座位、总价完整报给用户，用户明确同意后再调。

```bash
curl -s -X POST "$BASE/order" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"lock_code":"4361261213000193","goods":[{"goods_id":8,"num":1}]}'
```

不买小食就省略 goods。返回 order_no、pay_price、goods_price、pay.url_link、pay.qr_url、pay.qr_page。

**付款入口怎么用：**

- `pay.qr_page`：网页版二维码，形如 `https://xs1.qingjucloud.com/pay/qr?id=xxx`。任何浏览器都能打开，打开就是二维码。**默认给这个**，用户拿手机微信扫一下就能付。
- `pay.url_link`：微信小程序链接，只能在手机微信里打开。在电脑浏览器里会提示"请用手机打开"，这是正常的，不是出错。

不要对用户说"二维码已展示"——除非客户端确实能渲染图片。正确说法：

> 打开这个链接就是付款二维码，用手机微信扫一下：<qr_page>

如果用户说二维码没看到，就把 qr_page 单独发一次，不要重复解释。

发支付链接时写成 Markdown 链接，客户端才会渲染成可点的蓝色链接：

```
[点这里支付](https://wxmpurl.cn/xxx)
```

纯文本网址在部分客户端（如 WorkBuddy）不会自动变成可点链接。

**先判断智能体跑在哪：**

- 用户直接在手机上和智能体聊（豆包 App、手机端）：给 `url_link`，说"在微信里打开"。
- 智能体跑在电脑或云电脑上（WorkBuddy 云电脑、桌面客户端）：**不要给 url_link**。点开只会打开那台电脑的浏览器，提示"请用手机打开"，因为云电脑上没有微信。
  改为给 `qr_page`，并说"用手机微信扫这个码"。
- 用户说链接打不开：先让他把链接复制到微信「文件传输助手」，在微信里点开；不要重复发同一条链接。

### 8. 取支付链接

链接丢了或过期，重新取：

```bash
curl -s -X POST "$BASE/payLink" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"order_no":"37PX..."}'
```

返回 url_link、qr_page、amount、expire_at，用法同上。

### 9. 查订单与取票码

```bash
curl -s -X POST "$BASE/orderInfo" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"order_no":"37PX..."}'
```

返回 status_text、paid、ticket.print_no（取票码）。

## 规则

1. 价格一律以接口返回的 pay_price 为准，绝不自己估价。
2. 支付只能在微信里由用户本人完成。不要声称"已支付"，不要代扣。
3. 下单前必须让用户确认场次和座位，不要静默下单。
4. 报场次要带：日期、时间、影厅、片名、价格。
5. 锁座超时会自动释放，用户犹豫时提醒剩余时间。
6. 退款、改签、转赠第一版不支持，让用户去小程序操作。

## 常见错误

| code | 含义 | 处理 |
| --- | --- | --- |
| 4010 | 令牌无效或已撤销 | 让用户重新生成接入配置 |
| 4020 | 座位已被占用 | 重新查座位，换座 |
| 4040 | 锁座/订单不存在 | 重新锁座 |
| 4090 | 订单已支付 | 直接查取票码 |
| 5000 | 服务异常 | 稍后重试 |

## 可选：MCP

支持 MCP 的客户端可以直接连 `https://xs1.qingjucloud.com/api/mcp`，请求头同上，工具名与本技能一一对应。用 MCP 就不需要这份技能。
