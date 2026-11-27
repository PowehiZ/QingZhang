import Foundation

/// 按关键词把账单文本归到已有分类，供 CSV 导入使用。
enum CategoryMatcher {
    struct Rule {
        let categoryName: String
        let keywords: [String]
    }

    /// 顺序即优先级：先匹配更具体的分类。
    static let expenseRules: [Rule] = [
        Rule(categoryName: "居住", keywords: ["房租", "租金", "物业", "水费", "电费", "水电", "燃气", "宽带", "暖气", "房贷"]),
        Rule(categoryName: "交通", keywords: ["地铁", "公交", "打车", "滴滴", "出租车", "高铁", "火车", "机票", "航空", "加油", "停车", "单车", "哈啰", "青桔", "充电桩", "车费"]),
        Rule(categoryName: "医疗", keywords: ["医院", "诊所", "体检", "挂号", "牙科", "门诊", "药房", "药店"]),
        Rule(categoryName: "餐饮", keywords: ["餐", "饭", "面", "粉", "火锅", "烧烤", "奶茶", "咖啡", "星巴克", "麦当劳", "肯德基", "外卖", "饿了么", "美团", "食堂", "小吃", "早餐", "午餐", "晚餐", "便利店", "水果", "零食"]),
        Rule(categoryName: "购物", keywords: ["淘宝", "天猫", "京东", "拼多多", "超市", "商场", "优衣库", "服装", "鞋", "数码", "耳机", "手机", "家电", "日用品", "盒马", "山姆"]),
        Rule(categoryName: "娱乐", keywords: ["电影", "游戏", "演出", "门票", "ktv", "会员", "视频", "音乐", "健身", "剧本杀"]),
        Rule(categoryName: "学习", keywords: ["书", "课程", "培训", "教育", "文具", "考试", "学费", "订阅"]),
        Rule(categoryName: "人情", keywords: ["红包", "礼", "请客", "随礼", "份子", "转账给"])
    ]

    static let incomeRules: [Rule] = [
        Rule(categoryName: "工资", keywords: ["工资", "薪资", "薪", "月薪", "劳务"]),
        Rule(categoryName: "奖金", keywords: ["奖金", "年终", "绩效", "提成", "补贴"]),
        Rule(categoryName: "理财", keywords: ["利息", "分红", "基金", "股票", "理财", "收益", "退款", "报销"])
    ]

    static func rules(for kind: EntryKind) -> [Rule] {
        switch kind {
        case .expense: return expenseRules
        case .income: return incomeRules
        case .transfer: return []
        }
    }

    static func match(text: String, kind: EntryKind, categories: [LedgerCategory]) -> LedgerCategory? {
        guard kind != .transfer else { return nil }
        let lowered = text.lowercased()
        guard !lowered.isEmpty else { return nil }

        for rule in rules(for: kind) {
            guard let category = categories.first(where: { $0.kind == kind && $0.name == rule.categoryName }) else {
                continue
            }
            if rule.keywords.contains(where: { lowered.contains($0.lowercased()) }) {
                return category
            }
        }
        return nil
    }
}
