import Foundation

@main
struct Tests {
    static func main() async throws {
        var checks = 0
        func check(_ result: Bool, line: Int = #line) {
            precondition(result, "Failed at \(line)")
            checks += 1
        }
        check((try? Selection("  ")) == nil)
        check((try? Selection(String(repeating: "文", count: 6001))) == nil)
        let sample = try Selection(" nectar  ", context: String(repeating: "x", count: 1800))
        check(sample.text == "nectar" && sample.context.count == 1600)
        check(Policy(sample.text).word)
        check(Policy("nectar，").word)
        check(!Policy("nectar").accepts("花蜜"))
        check(Policy("nectar").accepts("nectar /ˈnektər/ n. 花蜜"))
        check(Policy("花蜜").english)
        check(Policy("花蜜").accepts("nectar"))
        check(!Policy("花蜜").accepts("花蜜！"))
        check(!Policy("これは花です").english)
        check(!Policy("The bee collects nectar.").accepts("The bee collects nectar"))
        check(Policy("The bee collects nectar.").accepts("蜜蜂采蜜。"))
        check(Policy("https://example.org").literal)
        check(Policy("3.14").literal)
        check(Policy("foo_bar").literal)
        var count = 0
        let value = try await Translator.translate(sample, key: "test") { req in
            count += 1
            let obj = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
            check(req.url?.absoluteString == "https://api.deepseek.com/chat/completions")
            check(req.value(forHTTPHeaderField: "Authorization") == "Bearer test")
            check(obj["model"] as? String == "deepseek-flash")
            let fields = (obj["messages"] as! [[String: String]])[1]["content"]!
            check(fields.contains("nearby_context") == (count == 1))
            let response = count == 1 ? "nectar" : "nectar /ˈnektər/ n. 花蜜"
            return (try JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": response]]]]), 200)
        }
        check(count == 2 && value.contains("花蜜"))
        for code in [401, 402, 429, 503] {
            do {
                _ = try await Translator.translate(sample, key: "test") { _ in (Data(), code) }
                fatalError("Accepted error")
            } catch let error as Problem { check(!error.message.isEmpty) }
        }
        var echoes = 0
        do {
            _ = try await Translator.translate(Selection("This is a sentence."), key: "test") { _ in
                echoes += 1
                return (Data(#"{"choices":[{"message":{"content":"This is a sentence."}}]}"#.utf8), 200)
            }
            fatalError("Accepted echo")
        } catch is Problem { check(echoes == 2) }
        let cancelled = Task {
            try await Translator.translate(sample, key: "test") { _ in
                try await Task.sleep(nanoseconds: 5_000_000_000)
                return (Data(), 200)
            }
        }
        cancelled.cancel()
        do { _ = try await cancelled.value; fatalError("Ignored cancellation") }
        catch is CancellationError { check(true) }
        print("\(checks) translation checks passed")
    }
}
