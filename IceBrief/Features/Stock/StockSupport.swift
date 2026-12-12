import Foundation

/// 离线兜底的双上市与中文简称快速归一器（在线时以 /app/v1/search 与 /app/v1/stock/:symbol 为准）
public enum LocalSymbolResolver {
    private static let aliasMap: [String: String] = [
        "2330": "TSM", "2330.TW": "TSM", "台积电": "TSM", "TSMC": "TSM",
        "000660": "SKHY", "000660.KS": "SKHY", "海力士": "SKHY", "SK海力士": "SKHY",
        "9988": "BABA", "9988.HK": "BABA", "阿里": "BABA", "阿里巴巴": "BABA",
        "9888": "BIDU", "9888.HK": "BIDU", "百度": "BIDU",
        "3711": "ASX", "3711.TW": "ASX", "日月光": "ASX",
        "2303": "UMC", "2303.TW": "UMC", "联电": "UMC",
        "9698": "GDS", "9698.HK": "GDS", "万国数据": "GDS",
        "英伟达": "NVDA", "辉达": "NVDA", "NVIDIA": "NVDA",
        "博通": "AVGO", "BROADCOM": "AVGO",
        "戴尔": "DELL", "美光": "MU", "超微": "SMCI", "超微电脑": "SMCI",
        "阿斯麦": "ASML", "苹果": "AAPL", "微软": "MSFT", "谷歌": "GOOGL", "GOOG": "GOOGL",
        "亚马逊": "AMZN", "特斯拉": "TSLA", "英特尔": "INTC", "甲骨文": "ORCL",
    ]

    public static func resolve(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let upper = trimmed.uppercased().replacingOccurrences(of: "$", with: "")
        if let hit = aliasMap[upper] { return hit }
        if let hit = aliasMap[trimmed] { return hit }
        let validTicker = upper.range(of: "^[A-Z0-9][A-Z0-9.-]{0,11}$", options: .regularExpression) != nil
        return validTicker ? upper : nil
    }
}

public enum TargetPriceGeometry {
    /// 计算数值在 [low, high] 区间上的 [0, 1] 相对位置
    public static func normalizedPosition(value: Double, low: Double, high: Double) -> Double {
        guard high > low else { return 0.5 }
        return min(max((value - low) / (high - low), 0.0), 1.0)
    }
}
