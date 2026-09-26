/// Deterministic Japanese memo text with varying numbers, as long as a measurement needs.
enum MemoText {
    static func make(sentences n: Int) -> String {
        let subjects = ["週報のまとめ", "来月のシフト", "顧客からの問い合わせ", "車両の点検", "研修の出欠", "請求書の確認", "オフィスの備品", "新規の相談"]
        let verbs = ["を見直しました", "について共有します", "を更新しました", "に変更があります", "を確認してください", "の締切が近づいています"]
        var out = ""
        for i in 0..<n {
            out += "\(i + 1). \(subjects[i % subjects.count])(第\(i * 7 % 31 + 1)号)\(verbs[i % verbs.count])。担当は\(i % 5 + 1)班で、期限は\(i % 12 + 1)月\(i % 28 + 1)日です。\n"
        }
        return out
    }
}
