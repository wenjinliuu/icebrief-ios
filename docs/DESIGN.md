# 冰块简报 · IceBrief — 产品、视觉与架构设计全案（v2.1）

> **定位**：面向海外中文/双语美股与 AI 产业链投资者的轻量化市场聚合雷达 iOS 26 App（**不含中国大陆 App Store**）。
> **核心理念**：「给躁动的市场加一块冰（*Cool Clarity for Noisy Markets*）」——用清透冷静的 iOS 26 Liquid Glass 与纯白开放刊物美学，将跨资产宏观脉搏、个人自选雷达、6 维冰度温标、盘前焦点、期权异动统计、外资公开评级、AI 8 层产业链、原创/合规编译专栏与 2× 高清分享海报聚合成轻盈顺手的一体体验。

---

## 1. 品牌与视觉体系

### 1.1 Liquid Glass 水晶冰块图标

![App Icon 视觉概念](./mockups/app-icon-concept.png)

- **三层矢量 `.icon` 结构**（源码位于 `DesignAssets/AppIcon/`，通过 `Scripts/sync-app-icon.sh` 同步至 `IceBrief/Resources/AppIcon.icon/`）：
  1. `IceOuterCube.svg`：3/4 轴测圆角水晶冰块外壳（天青 `#1696F0`）
  2. `IceInnerCore.svg`：内嵌冰薄荷折射核心（`#0EC0B4`）
  3. `IceBriefSteps.svg`：冰芯悬浮的极简阶梯玻璃切面（隐喻被冻结沉淀的行情折线与简报条理，零文字）
- **色彩系统（雾彩 14 色，代码见 `IceBrief/DesignSystem/IcePalette.swift`）**：
  - 主色：天青 `#1696F0`、冰薄荷 `#0EC0B4`
  - 语义色：松绿 `#19996D`、雾琥珀 `#CC7A18`、雾珊瑚 `#DC4A4A`、雾靛蓝 `#2E62D4`
  - 画布：首页/探索/个股使用极淡冰霜渐变 `#F6FAFF → #EEF5FC` 承载液态玻璃卡片；「冰析」文章阅读页切换为纯白开放刊物 `#FFFFFF`；所有数值启用等宽数字（`.monospacedDigit()` / `tabular-nums`）。

---

## 2. 核心视觉界面参考（6 屏全景）

### 2.1 首页聚合雷达（Today v2）× 6 维冰度全景（Ice Lab）

![首页聚合雷达与冰度全景](./mockups/03-radar-and-ice-lab.png)

### 2.2 首页明细（盘前 / 期权 / 评级）× 探索页（AI 8 层产业链 + 宏观脉冲）

![今日首页明细与 AI 8 层探索页](./mockups/01-today-and-explore.png)

### 2.3 个股中心（Stock Hub + BYOK K 线）× 冰析（Digest 纯白刊物 + 2× 长图）

![个股中心与冰析阅读页](./mockups/02-stock-and-digest.png)

---

## 3. 信息架构：底部 4-Tab + 搜索球 + 2 个全局二级页

| 导航入口 | 页面名称 | 核心内容与交互 |
| :--- | :--- | :--- |
| **Tab 1** | **今日（Today · 聚合雷达）** | 1. **跨资产宏观条**：现货黄金、WTI 原油、10Y 美债、VIX（公开参考快照）<br>2. **今日冰度卡**：6 维合成冰温 + 冰裂背离计数（点击展开 **冰度全景**）<br>3. **我的自选雷达**：置顶展示用户自选股触发的盘前异动、期权放量、外资目标价变更与关联新发冰析，右上铃铛配置推送规则<br>4. **全市场热点流**：盘前焦点摘要 → 期权异动雷达 Top N → 外资公开评级速览 |
| **Tab 2** | **探索（Explore）** | 顶部分段切换 3 大视角：<br>• **AI 产业链**：8 层 × 26 细分环节（芯片、网络与光、服务器与数据中心、算力租赁、模型与云、能源、应用与端侧、原材料 + 医疗 AI），按 `core / edge / cross` 分层统计避免巨头成交量淹没细分环节<br>• **宏观脉冲**：预测市场宏观赔率（降息 / 关税 / 监管）+ 大宗与利率动态<br>• **行业板块 & 投资专题**：跨板块主题聚合页 |
| **Tab 3** | **冰析（Digest）** | 分类胶囊：`全部 / 原创观点 / 海外编译 / 产业链 / 宏观`。<br>一级列表页保持底部 4-Tab 栏；点进单篇进入**纯白开放刊物阅读页**（原生排版 + 纯矢量逻辑架构图 + 关联标的胶囊），底部浮岛切换为 **「保存 2× 高清海报长图 / 分享 / 收藏」**。 |
| **Tab 4** | **自选（Watchlist）** | 自选股管理、收藏的冰析文章/海报、推送开关与免打扰时段、可选 **BYOK 个人行情 API Key（本机 Keychain）**、Apple / Google 账号登录与一键删号、StoreKit 2 订阅管理与合规免责声明。 |
| **悬浮球 🔍** | **全局秒搜** | 支持美股代码、多地上市映射代码（如搜 `2330` / `台积电` 自动归一至 `TSM`）、AI 产业链环节名与冰析标题。 |
| **二级页 A** | **个股中心（Stock Hub）** | 任意位置点击标的推入。<br>• **默认零月费态**：所属 AI 环节胶囊、盘前/收盘快照、一键跳转 **Apple 股市**（`stocks.apple.com/symbol/<TICKER>`）、外资公开目标价分布刻度条、14/30 日期权异动柱图、关联冰析与同链核心对比。<br>• **BYOK 进阶态**：填入个人免费行情 Key 后，手机端直连拉取 OHLCV 数据并渲染 **Swift Charts 原生 K 线**，自动叠加**期权强异动日**与**公开目标价调整日**交互打点。 |
| **二级页 B** | **冰度全景（Ice Lab）** | 点击首页冰度卡展开：六面冰块雷达（叠 30 日常态虚线）+ 冰裂背离监测（Ice Cracks）+ 30 日冰层剖面走势（含财报/宏观锚点）+ 8 格跨资产与 AI 核心链冰块矩阵。 |

---

## 4. V3 6 维「今日冰度 · Market Risk Regime Index（-50° ～ +50°）」、独立「宏观冰床」与「具名冰裂背离」规范

代码实现见 `IceBrief/Models/IceIndex.swift`（单测见 `Tests/IceBriefTests/IceIndexTests.swift`）与后端 `gateway/src/app/ice-index.js`。全部日线 ETF 统一取全收益复权价 `adjclose`（杜绝债券除息漂移与第三方版权风险），采用**「物理绝对锚点 + 3 年/1 年多周期混合历史分位」**映射至 `-50° ～ +50°`（`0°` 为长期结构中枢，不带 `C`），合成后再乘以 `1.25x` 离散补偿：

| 维度 | 权重 | 公认客观市场输入源（全收益 `adjclose`） | 含义（统一方向：负=避险承压，正=风险偏好扩张） |
| :--- | :---: | :--- | :--- |
| **趋势动量（Momentum）** | 15% | 标普 500（`SPY`）相对 125 日 / 50 日均线偏离度 | 价格趋势是否显著超买或深度回撤 |
| **市场广度（Breadth）** | 20% | 标普 11 大一级行业 ETF 站上 50 日均线比例 + 等权 `RSP` 趋势 + `RSP/SPY` 相对强弱 | 精准区分健康普涨与少数权重股抱团 |
| **波动结构（Volatility）** | 20% | CBOE `VIX` 对数中枢（17.5）+ `VIX / VIX3M` 期限结构（1.00 倒挂硬锚点） | 现货倒挂或高波提示期权避险恐慌 |
| **信用偏好（Credit）** | 15% | 高收益债 vs 久期匹配 3–7Y 美债全收益（`HYG / IEI`）20 日强弱 + 125 日均线偏离 | 消除票息漂移与久期错配的信用 Risk-On/Off |
| **周期轮动（Cyclical）** | 15% | 可选/必需消费（`XLY / XLP`）+ 小盘/大盘（`IWM / SPY`）20/60 日强弱 | 免疫高通胀期股债双杀干扰的真金白银周期偏好 |
| **投机拥挤（Speculation）** | 15% | 高 Beta vs 低波（`SPHB / SPLV`）+ CBOE `^SKEW` 10 日偏度均值 | 专门补齐顶部追高拥挤与低波自满探测短板 |

- **7 档对称冰度区间（`-50° ～ +50°`）**：`<-30° 极寒·冰封` ｜ `-30°~-15° 严寒·结冰` ｜ `-15°~-5° 微寒·凝霜` ｜ `-5°~+5° 冰点·均衡` ｜ `+5°~+15° 初融·回暖` ｜ `+15°~+30° 偏暖·走强` ｜ `>+30° 高热·沸腾`。
- **独立「宏观冰床（Macro Ice Bed）」**：将周频慢变量（芝加哥联储官方 `NFCI` + 美联储净流动性 4 周变化 `WALCL-WTREGEN-ON RRP` + 10Y 实际利率 `DFII10` 绝对水位）剥离日频 6 维加权，作为独立底层水文地基展示，专辨「情绪/估值重定价」与「系统性流动性危机」。
- **冰象遥测（Cryo Telemetry）**：
  - **温变速率**：1 日与 5 日累计温度变化斜率（基于 5 年实测日波动 `σ≈6.8°` 标定 `±2.5° / ±8.0°` 档位）；
  - **冰层厚度（0–100）**：市场结构稳固度，融合 VIX 非线性与倒挂惩罚、跨维撕裂、**高热/窄幅/高 SKEW 热融变薄惩罚**与宏观冰床收紧扣分；
  - **AI 焦点占比**：对期权异动池强弱加权并经经验贝叶斯平滑校准，消除小样本 0%/100% 跳变。
- **AI 8 层全链自下而上热度引擎（`ai-heat.js`）**：以 `shared/ai-chain.js` 为单一真源（8 层 / 27 个美股环节，含独立「网络安全」环节与 `ANT/SPCX/CBRS/BE/CRWV` 等全量 108 只美股），彻底剔除期权 `cpDev` 与单日盘前污染，改用纯复权日线 + 现货成交额的三级自下而上聚合（单股 IPO 自适应窗口 `45% 相对 SPY 超额 + 35% 均线趋势 + 20% 成交额量能` → 环节 `70% core / 30% edge` 对数流动性加权 → 8 层显式配比：`芯片 24% / 模型与云 18% / 网络与光 14% / 服务器与数据中心 12% / 应用与端侧 12% / 能源 10% / 算力租赁 7% / 原材料 3%`），同步输出全链扩散广度与周期定性；通过 D1 滚动分批预热零月费稳定供数。
- **具名冰裂背离（Named Ice Cracks）**：优先识别 5 类高价值跨市场结构背离——**抱团空心裂**、**股暖债冷裂**、**价涨波升裂**、**海面与宏观冰床裂**、**投机错位裂**及**AI 主线同标尺温差裂**，冷端须实质转弱避免全员普涨误报；大盘冰裂指数仅度量美股与宏观结构分歧，不被 AI 链内单日轮动污染。

---

## 5. 账号体系、订阅、推送与合规架构

### 5.1 游客免登 + 可选 Apple / Google 双登录（Cloudflare D1 极简用户层）
- **遵守 App Store 三条底线**：
  1. **Guideline 5.1.1**：游客不登录即可浏览公开首页、探索与精选冰析，不设强制登录墙。
  2. **Guideline 4.8**：接入 Google 登录时同级提供 **Sign in with Apple**（Bundle ID 已开启 `APPLE_ID_AUTH`，`project.yml` 已配置 `GIDClientID` 与反向 `CFBundleURLSchemes`）。
  3. **Guideline 5.1.1(v)**：设置页内置一键「删除账号」流程，调用 `DELETE /app/v1/account` 清除云端用户记录并吊销令牌。
- **零密码鉴权**：iOS 客户端通过 Apple / Google SDK 取得官方签名 `id_token` → `POST /app/v1/auth/session` 由 Cloudflare Worker 用 Web Crypto 验证官方 JWKS 公钥 → 签发短期 JWT + Refresh Token 存本机 Keychain。
- **Cloudflare D1 三张极简表**：
  - `users`（`user_id`, `provider`, `provider_sub`, `email`, `nickname`, `created_at`）
  - `user_state`（自选股 JSON、收藏列表、推送规则、更新时间；游客登录时自动合并本机/iCloud 数据）
  - `entitlements`（StoreKit 2 `originalTransactionId` ↔ `user_id` 绑定，兼容未来跨端与赠卡）

### 5.2 StoreKit 2 订阅与零月费行情策略
- **订阅商品**（订阅组 `IceBrief Pro`）：`com.wenjinliu.icebrief.pro.monthly` / `com.wenjinliu.icebrief.pro.yearly`；客户端提交 Apple 签名 `Transaction.jwsRepresentation`（`X-Apple-Transaction-JWS`）由服务端直验。
- **零行情月费**：
  - 默认模式不代理第三方付费实时 K 线，仅呈现盘前/收盘公开摘要 + 授权期权统计 + 公开评级 + 一键跳转 Apple 股市。
  - BYOK 模式由用户在设置里填入个人免费行情 Key（如 Massive / Finnhub / Twelve Data），仅存本机 Keychain，**由 iPhone 直接请求行情商并本地缓存，绝不经由我方服务器转发**。
  - 跨资产条采用公开宏观参考口径（如 US Treasury / FRED 与公开延迟参考快照），界面明确标注非实时报价。

### 5.3 内容版权与审核红线
- **一源双端公开白名单**：后端仅放行显式标记 `app_public: true` 的公开图库与原创/合规编译专栏；严禁接口吐出任何私有研报原文 PDF、未授权付费全文或原图截图。
- **海外专栏合规转述四原则**：独立中文框架重构不逐段直译、数据回归公开财报/供应链口径、图表 100% 用矢量逻辑图重绘、文末注明出处并支持 `SFSafariViewController` 跳原站。
- **文案与发布守卫**：期权维度统一采用 `异动强度 / CP 偏向 / 远期活跃` 等客观统计词；`ReleaseHygieneTests` 强制常驻 CI 拦截违规词与调试开关泄露。

---

## 6. 后端 BFF 只读接口契约（`/app/v1/*`）

> 后端部署在 Cloudflare Workers 网关层（私有后端仓库），本 App 仅消费以下标准化 JSON 与公开静态资源：

| 端点 | 方法 | 鉴权 | 职责 |
| :--- | :---: | :---: | :--- |
| `/app/v1/today` | `GET` | 可选 Bearer / JWS | 跨资产条、6 维 `ice_index` 摘要、盘前焦点、期权 Top N、公开评级速览；支持 `?watch=` 返回个性化 `watchlist_radar` |
| `/app/v1/ice-lab` | `GET` | 可选 Bearer / JWS | 6 维分值与 30 日基线、90 日分位、`ice_cracks[]`、30 日冰温曲线与锚点、8 格冰块矩阵 |
| `/app/v1/explore` | `GET` | 可选 Bearer / JWS | 8 层 26 环节 AI 产业链冰温、Polymarket 宏观脉冲、行业与投资专题索引 |
| `/app/v1/stock/:symbol` | `GET` | 限免体验 / Pro | 自动归一双上市代码，返回 AI 环节归属、公开目标价区间与变更历史、30 日期权异动序列、关联 `app_public` 冰析与同链标的 |
| `/app/v1/digests` & `/:slug` | `GET` | 免费精选 / Pro | 仅放行 `app_public: true` 公开文章结构化 JSON（原生渲染 + 矢量图数据）与 2× 高清 PNG 下载地址 |
| `/app/v1/auth/session` | `POST` | Apple/Google `id_token` | 验证官方 JWKS 公钥，创建/读取 D1 用户并签发会话 JWT |
| `/app/v1/user/state` | `GET/PUT` | Bearer JWT | 同步自选股、收藏与推送偏好 |
| `/app/v1/account` | `DELETE` | Bearer JWT | 一键删除云端账号与状态记录（满足 Guideline 5.1.1(v)） |
| `/app/v1/push/device` | `PUT` | 可选 Bearer | 注册 APNs device token 与自选雷达推送规则（支持匿名与登录态） |
