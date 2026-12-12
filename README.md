# 冰块简报 · IceBrief (iOS)

> Cool Clarity for Noisy Markets — 面向海外美股与 AI 产业链投资者的轻量化市场聚合雷达 iOS 26 App（不含中国大陆区）。

## 核心特性（规划）
- **今日冰度 · Ice Index（6 维合成 + 冰裂背离监测）**：融合期权、AI 8 层产业链、盘前、公开评级、跨资产与宏观赔率。
- **聚合雷达首页**：跨资产脉搏（黄金 / WTI 原油 / 美债 10Y / VIX）+ 个性化自选雷达与推送。
- **探索**：8 层 × 26 环节 AI 产业链全景与宏观脉冲。
- **冰析**：纯白开放刊物阅读体验 + 矢量逻辑架构图 + 2× 高清分享海报导出。
- **个股中心**：一键跳转 Apple 股市，支持可选 BYOK 个人行情 API 端侧直连 Swift Charts 原生 K 线。
- **零门槛浏览 + 可选云同步**：支持免登录浏览，可选 Apple / Google 登录与 StoreKit 2 订阅。

## 文档与阶梯计划
- 产品、视觉与底层架构全案：[docs/DESIGN.md](./docs/DESIGN.md)（含 [docs/mockups/](./docs/mockups/) 全部 6 屏 UI 预览与图标概念）
- 分阶段开发路线图（M0–M3）：[docs/ROADMAP.md](./docs/ROADMAP.md)
- AI 维护协作规范：[AGENTS.md](./AGENTS.md)

## 工程与 CI
- 使用 XcodeGen（`project.yml`）+ Apple Liquid Glass `.icon` + [`wenjinliuu/ios-ci-workflows`](https://github.com/wenjinliuu/ios-ci-workflows) 自动构建、图标校验与 TestFlight 发版。
