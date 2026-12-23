# 冰块简报 · IceBrief — 阶梯开发路线图（ROADMAP）

> 用于跨对话阶梯式推进开发。每完成一个阶段请勾选对应验收项，确保 `Build & Test` 与 `ReleaseHygieneTests` 保持全绿。
> 完整产品与视觉规范见 [DESIGN.md](./DESIGN.md)。

---

## M0：账号配置、工程骨架与 CI 打通（已完成 ✅）

- [x] Apple Developer Portal 注册 `com.wenjinliu.icebrief`（已开启 `APPLE_ID_AUTH` / `ICLOUD` / `IN_APP_PURCHASE` / `PUSH_NOTIFICATIONS`）与 `iCloud.com.wenjinliu.icebrief`
- [x] App Store Connect 创建 `IceBrief`（`sku=icebrief-ios-01`，`appleId=6846419127`，`locale=en-US`，排除中国大陆区）
- [x] GitHub Actions Secrets 就绪（`APPLE_TEAM_ID`、`APP_STORE_CONNECT_*`）
- [x] Google Cloud Console 创建 iOS OAuth Client ID 并写入 `project.yml` 与 `AppConfig.swift`
- [x] 落地 XcodeGen 工程骨架、3 层纯矢量 Liquid Glass `.icon`、6 维 `IceIndex` 模型、`ReleaseHygieneTests` 与 `ios-ci-workflows`
- [x] `TestFlight (lookup_only=true)` 与 `App Icon` 首次跑绿

---

## M1：后端只读 BFF、6 维冰度引擎与 D1 用户层（已完成 ✅）

> **目标仓库**：后端 Cloudflare Workers 网关仓库（与本 iOS 仓按 `docs/DESIGN.md §6` 契约对接，已落仓 `ima-research-options` `3db0960`）。

- [x] `gallery` 元数据新增 `app_public: boolean`（默认 `false`）与 `content_kind` / `sources`，确保存量私有图库零泄露
- [x] `gateway` 上线 `/app/v1/today`、`/app/v1/ice-lab`、`/app/v1/explore`、`/app/v1/stock/:symbol`、`/app/v1/digests` 只读聚合与合规清洗器
- [x] 实现 6 维 `IceIndex` 合成器、30 日冰温快照存储与 `IceCracks` 温差背离检测
- [x] 接入零月费跨资产宏观公开参考源（US10Y / 黄金 / WTI 原油 / VIX）
- [x] 接入 Cloudflare D1 三张极简表（`users` / `user_state` / `entitlements`）及 `/app/v1/auth/session`（Apple + Google JWKS 验签）、`/app/v1/user/state`、`DELETE /app/v1/account`
- [x] 接入 StoreKit 2 `X-Apple-Transaction-JWS` Web Crypto 验签
- [x] 补齐后端 `ComplianceFilterTests`（验证私有研报 PDF、IMA 内链、`app_public != true` 条目 100% 拦截）

---

## M2：iOS 核心功能阶梯实现（拆为 5 个独立可测子阶段）

### M2-A：网络层 + 首页聚合雷达 + 冰度全景（Ice Lab）（已完成 ✅）
- [x] 建立 `IceBrief/Services/APIClient.swift`（缓存、ETag、离线降级与错误态）
- [x] 实现升级版「今日」首页（对照 `docs/mockups/03-radar-and-ice-lab.png` & `01-today-and-explore.png`）：跨资产条、6 维冰度卡、我的自选雷达、盘前焦点、期权异动雷达、外资公开评级速览
- [x] 实现「冰度全景 · Ice Lab」页面：六面冰块雷达图（SwiftUI `Canvas` / `Charts`）、冰裂背离卡片、30 日冰层剖面走势、8 格可点击冰块矩阵
- [x] 今日及冰度全景接入七档冰块循环与静帧降级，指标说明支持逐档预览，覆盖温区边界和打包资源测试
- [x] 接入新版七态 3D 冰块、V3 温变速率、冰层厚度和冰裂指数模型，支持指标说明内独立预览和静态降级
- [x] 七态首页与全景共用 30 日走势和四项收盘读数，六维雷达切换对照，首页置顶下直接展示快讯。
- [x] 补齐对应单测与 UI 流程测试

### M2-B：探索页（AI 8 层产业链 + 宏观脉冲 + 行业专题）（已完成 ✅）
- [x] 实现分段切换 `AI 产业链 | 宏观脉冲 | 行业板块`（对照 `docs/mockups/01-today-and-explore.png`）
- [x] 实现 8 层全景冰温带与 26 环节下钻页（支持 `core / edge / cross` 过滤）
- [x] 实现 Polymarket 宏观赔率卡片与跨行业投资专题详情页

- [x] AI 热度支持权重矩形、层级双环和独立医疗健康观察层，缺失读数与零度区分。

### M2-C：个股中心（Stock Hub）+ BYOK Swift Charts K 线（已完成 ✅）
- [x] 实现全局搜索球（支持双上市代码与中文简称映射）与个股全息页（对照 `docs/mockups/02-stock-and-digest.png`）
- [x] 默认零月费态：AI 环节胶囊、一键跳转 Apple 股市、外资公开目标价区间刻度条、14/30 日期权异动柱图、关联冰析与同链对比
- [x] 可选 BYOK 模式：本机 Keychain 存储个人行情 Key（Massive / Finnhub / Twelve Data），端侧直连拉取 OHLCV 并用 Swift Charts 绘制原生 K 线，叠加期权异动与目标价调整事件打点

### M2-D：冰析（Digest）纯白刊物阅读 + 2× 高清长图导出（已完成 ✅）
- [x] 实现「冰析」分类列表与纯白开放刊物阅读页（对照 `docs/mockups/02-stock-and-digest.png`）
- [x] 支持结构化正文、原生矢量逻辑架构图渲染、可点击关联标的胶囊与来源外链（`SFSafariViewController`）
- [x] 实现悬浮操作条「保存 2× 高清海报长图到相册 / 系统分享 / 收藏」

### M2-E：自选（Watchlist）+ 双登录 + iCloud + StoreKit 2（已完成 ✅）
- [x] 落地 `SwiftData + CloudKit` 本地与 iCloud 自选/收藏持久化
- [x] 接入 **Sign in with Apple**（`AuthenticationServices`）与 **Google Sign-In**（`GoogleSignIn-iOS` SPM），实现游客免登 + 登录后自动合并云端自选 + 设置页一键「删除账号」
- [x] 接入 StoreKit 2 订阅购买页、7 天试用展示、恢复购买与 JWS 同步

---

## M3：自选雷达推送、合规终检与海外上架（进行中 ▶）

- [ ] Apple Developer 创建 APNs `.p8` 密钥并配置到 Cloudflare Worker（`APNS_KEY_ID` / `APNS_TEAM_ID` / `APNS_PRIVATE_KEY`），代码侧已就绪 `PUT /app/v1/push/device` 与 `gateway/src/app/apns.js`
- [ ] 在 GitHub Pages 开启 `main /docs` 发布公开静态页（`docs/privacy.html`、`terms.html`、`support.html` 已入仓），并在 Google Auth Platform 填完品牌网域切换至「发布应用（In Production）」
- [x] 扩充 `ReleaseHygieneTests`（全量扫描 Release Target 零 Mock/Demo 残留、违规措辞清零、合规声明完整、外链白名单）
- [x] 产品级全量 UI 视觉审计与 V5.1 升级（首页 `7日/30日/90日/1年` 冰度曲线 + 零度对称刻度 + 四维可展开趋势/背离抽屉；6 大跨资产全屏 K 线详情页；自选雷达与自选列表证券级价格/涨跌幅胶囊；指标说明 7 档冰块直出与 3D 冰厚/冰裂资源渲染修复；个股可折叠简介 + K 线上方热点轮播 + `MA/EMA/BOLL` & `VOL/MACD/RSI/KDJ` 专业指标 + 右侧投行目标价悬浮理由窗；BYOK 3 步免绑卡免费申请教程与连通验证；CI 58/58 全绿 + 22 屏 6.9" 视觉复核零告警）
- [x] V6 导航与视觉升级，统一首页、全景、行业热力图、图表、阅读器、自选和设置。个股报价下方直铺可展开估值，增加参考 PE 数据边界和导航回归测试。
- [x] V6.1 七档弧形冰度温标、趋势和热力图色阶、分段选中态、日报频道与自选涨跌分布。补充温标角度、对比度、缺失报价和双环切换回归。
- [x] V7 Crystalline Mist 全量视觉与交互重构：彻底移除 3D 冰块背后圆形彩虹温度条，确立淡冰瓷底 + 纯白精描边卡片层次、清透冰蓝主色与雾彩 12 色同色深浅渐变/135° 同色雾光面体系、浮白物理弹簧分段器、丝绒热力色阶与纵向同色渐变图表。
- [x] V8 纯白无卡片墙直铺与券商级 K 线重构：保留 V7 清透冰蓝与雾彩同色渐变色系，彻底消除首页及各概览页的外层卡片墙与嵌套框（回归 `#FFFFFF` 纯白大呼吸感画布 + 极细分隔与 1～2 处同色浅雾聚焦面）；个股与跨资产 K 线升级为顶部直选 `日K / 周K / 月K / 年K`（客户端无损聚合多年日线、取消底部 `1M/3M/6M/1Y`）、双指捏合缩放与横向平移/历史微轨、以及 `VOL / MACD / RSI / KDJ` 自由多选叠展副图栈；全面修复长锚点折行、Tab 下划线延迟、横向列表裁切与冰析底栏遮挡。
- [x] V9 Luminous Crystal Bento 全站视觉、3D 光学水晶建模与图表升级：Blender 5.2.4 Cycles + AgX 重建 7 档 384×384 高透折射水晶冰核（可手指轻拨弹性 3D 倾转 + 划动 184pt 加宽冰度曲线实时联温）；新增重点催化自动/手势 3D 视差轮动卡组、不对称海报雾彩 Bento 积木阵、一键「今日冰签」2× 光学分享卡；Polymarket 全面升级为数据自适应光学图表（互斥多段光谱带+半圆仪 / 阶梯阈值衰减曲线 / 二元对撞条），同步补齐期权多空天平、目标价位移芯片、冰裂对撞条与跨资产微曲线。
- [x] 跑通 `TestFlight` 正式签名上传。
- [ ] 按 `docs/APP_STORE_REVIEW.md` 提交海外区审核
