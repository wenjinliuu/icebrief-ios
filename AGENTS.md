# AI 协作规则 — IceBrief（冰块简报）

- 本项目用 [ios-ci-workflows](https://github.com/wenjinliuu/ios-ci-workflows) 编译、验证图标、跑测试与发 TestFlight；本地 VPS 不跑 Xcode，改完代码 `git push` 后读 CI 测试报告再修。
- 新功能必须带测试；能用纯逻辑单测覆盖的不写成 UI 测试；UI 测试严格使用 `waitForExistence(timeout:)`，禁止 `sleep`。
- 严禁把任何私用研报 PDF、IMA 内链、未授权付费原文或密钥写入本仓库；所有市场统计与期权文案保持客观统计口径，禁止输出个性化买卖建议。
- `Tests/IceBriefTests/ReleaseHygieneTests.swift` 必须常驻绿灯：禁止向 Release 构建泄露 Demo/Mock 开关或违规措辞。
- 面向海外 App Store（不含中国大陆区）；主语言 `en`，同步维护 `zh-Hans` / `zh-Hant` 本地化。
