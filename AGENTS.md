# AI 协作规则 — IceBrief（冰块简报）

## 动手前必读
1. [docs/DESIGN.md](./docs/DESIGN.md)：完整产品定位、6 维冰度算法、账号/订阅架构、合规红线与 `/app/v1/*` 接口契约。
2. [docs/DESIGN_SYSTEM.md](./docs/DESIGN_SYSTEM.md)：V5 纯白券商终端 × 光学冰晶视觉规范（全站 `#FFFFFF` 纯白画布、无卡片直铺、全屏推入个股 K 线/成交量/目标价叠加、常态展开 5 Tab + 右上角浮动 Liquid Glass 搜索）。
3. [docs/ROADMAP.md](./docs/ROADMAP.md)：`M0 → M3` 阶梯开发进度表与各阶段验收标准；每完成一个子阶段及时勾选更新。
4. 后端分工：本仓为纯 iOS 26 SwiftUI 客户端（公开仓）；Cloudflare Workers 聚合接口 `/app/v1/*`、D1 用户表与图库白名单维护在配套后端仓库 `ima-research-options`。

## 工程与 CI 规范
- 本项目使用 [ios-ci-workflows](https://github.com/wenjinliuu/ios-ci-workflows) 在云端 macOS（Xcode 27.2）编译、校验 `.icon`、跑测试与发 TestFlight；本地 VPS 不跑 Xcode，改完代码 `git push` 后读 CI 报告再修。
- 新功能必须带测试；能用纯逻辑单测覆盖的不写成 UI 测试；UI 测试严格使用 `waitForExistence(timeout:)`，禁止 `sleep`。
- 严禁把任何私用研报 PDF、内部链接、未授权付费原文、私钥或个人隐私写入本公开仓库；所有市场与期权展示严守客观统计口径，禁止输出个性化买卖建议。
- `Tests/IceBriefTests/ReleaseHygieneTests.swift` 必须常驻绿灯：禁止向 Release 构建泄露 Demo/Mock 开关或违规措辞。
- 面向海外 App Store（不含中国大陆区）；主语言 `en`，同步维护 `zh-Hans` / `zh-Hant` 本地化。
