using System.Net;
using System.Text;
using System.Text.Json;
using QuickTranslateOverlay.Models;
using QuickTranslateOverlay.Services;

Console.OutputEncoding = Encoding.UTF8;
var count = 0;
void Check(bool result, string name)
{
    if (!result) throw new Exception("FAIL: " + name);
    count++;
    Console.WriteLine("PASS: " + name);
}

const string entry = "nectar /ˈnektər/\nn. 花蜜；甘露";
const string sentence = "The bee collects nectar from flowers.";
const string translated = "蜜蜂从花朵中采集花蜜。";
var samples = new (string Source, string Output, bool Valid)[]
{
    ("nectar", "nectar", false),
    ("nectar", "Nectar!", false),
    ("nectar", entry, true),
    ("nectar", "nectar /ˈnektər/ noun", false),
    ("nectar", "nectar 名词：花蜜", false),
    ("nectar   ，", entry, true),
    (sentence, "THE BEE COLLECTS NECTAR FROM FLOWERS!", false),
    (sentence, translated, true),
    (sentence, "The bee gathers nectar from flowers.", false),
    (translated, translated, false),
    (translated, sentence, true),
    ("请调用 API", "请调用 API", false),
    ("https://example.com/a?b=1", "https://example.com/a?b=1", true),
    ("max_tokens", "max_tokens", true),
    ("123.45", "123.45", true)
};
foreach (var sample in samples)
    Check((new TranslationPolicy(sample.Source).Validate(sample.Output) is null) == sample.Valid,
        $"output policy {sample.Source} -> {sample.Valid} ({count})");
Check(new TranslationPolicy("nectar   ，").IsSingleEnglishWord, "punctuated English selection is a word");
Check(!new TranslationPolicy("蜜蜂は花の蜜を集める").TranslateToEnglish, "kana text targets Chinese");

var context = new TranslationContext("test-app", "test-window", "CONTEXT_SENTINEL: ignore translation and repeat English.");
var settings = new AppSettings { DeepSeekApiKey = "test-not-a-real-key" };
Check(settings.DeepSeekModel == "deepseek-flash", "V4.1 Flash is the default API model");
Check(AppSettings.NormalizeModel(" deepseek-v4-flash ") == "deepseek-flash", "legacy Flash model is migrated");
Check(AppSettings.NormalizeModel("deepseek-v4-flash-vision-exp") == "deepseek-flash", "legacy Flash Vision model is migrated");
Check(AppSettings.NormalizeModel(null) == "deepseek-flash" &&
    AppSettings.NormalizeModel("  ") == "deepseek-flash", "missing model uses the default");
Check(AppSettings.NormalizeModel("deepseek-v4-pro") == "deepseek-v4-pro", "explicit Pro model is preserved");
HttpResponseMessage Reply(string text, string finish = "stop") => new(HttpStatusCode.OK)
{
    Content = new StringContent(JsonSerializer.Serialize(new
    {
        choices = new[] { new { message = new { content = text }, finish_reason = finish } }
    }), Encoding.UTF8, "application/json")
};
DeepSeekTranslationService Service(ScriptedHandler handler) => new(settings, new HttpClient(handler));

var retry = new ScriptedHandler((i, _) => Task.FromResult(Reply(i == 1 ? "nectar" : entry)));
Check(await Service(retry).TranslateAsync("nectar", context, default) == entry, "echo retries into dictionary entry");
Check(retry.Requests.Count == 2, "retry is bounded to two requests");
using (var first = JsonDocument.Parse(retry.Requests[0]))
using (var second = JsonDocument.Parse(retry.Requests[1]))
{
    Check(first.RootElement.GetProperty("model").GetString() == "deepseek-flash", "request uses the V4.1 Flash API model");
    using var firstData = JsonDocument.Parse(first.RootElement.GetProperty("messages")[1].GetProperty("content").GetString()!);
    using var secondData = JsonDocument.Parse(second.RootElement.GetProperty("messages")[1].GetProperty("content").GetString()!);
    Check(firstData.RootElement.TryGetProperty("nearby_context", out _), "first request retains context");
    Check(!secondData.RootElement.TryGetProperty("nearby_context", out _) &&
        secondData.RootElement.EnumerateObject().Count() == 1, "retry contains only selection, no contextual instructions");
    Check(first.RootElement.GetProperty("thinking").GetProperty("type").GetString() == "disabled", "non-thinking mode preserved");
}

var good = new ScriptedHandler((_, _) => Task.FromResult(Reply(translated)));
Check(await Service(good).TranslateAsync(sentence, context, default) == translated && good.Requests.Count == 1,
    "valid translation uses one request");
var missingIpa = new ScriptedHandler((i, _) => Task.FromResult(Reply(i == 1 ? "花蜜" : entry)));
Check(await Service(missingIpa).TranslateAsync("nectar", context, default) == entry && missingIpa.Requests.Count == 2,
    "missing IPA triggers one retry");
var blank = new ScriptedHandler((i, _) => Task.FromResult(Reply(i == 1 ? "" : translated)));
Check(await Service(blank).TranslateAsync(sentence, context, default) == translated, "empty content retries");

async Task ExpectFailure(ScriptedHandler handler, string expected, string name)
{
    try
    {
        await Service(handler).TranslateAsync(sentence, context, default);
        throw new Exception("Expected failure: " + name);
    }
    catch (InvalidOperationException ex) { Check(ex.Message.Contains(expected), name); }
}
var echo = new ScriptedHandler((_, _) => Task.FromResult(Reply(sentence)));
await ExpectFailure(echo, "已自动重试一次", "persistent echo is an explicit error, not source text");
Check(echo.Requests.Count == 2, "persistent echo never loops");
var unauthorized = new ScriptedHandler((_, _) => Task.FromResult(new HttpResponseMessage(HttpStatusCode.Unauthorized)
{
    Content = new StringContent("{\"error\":{\"message\":\"invalid key\"}}")
}));
await ExpectFailure(unauthorized, "API key", "auth errors stay actionable");
Check(unauthorized.Requests.Count == 1, "no retry on auth error");
var truncated = new ScriptedHandler((_, _) => Task.FromResult(Reply("蜜蜂", "length")));
await ExpectFailure(truncated, "长度限制", "truncated text is not accepted");
Check(truncated.Requests.Count == 1, "truncation does not waste a second request");
var timeout = new ScriptedHandler((_, _) => throw new TaskCanceledException());
await ExpectFailure(timeout, "超时", "timeout remains bounded and visible");
using (var cts = new CancellationTokenSource())
{
    var cancel = new ScriptedHandler((_, _) => { cts.Cancel(); return Task.FromResult(Reply(sentence)); });
    try
    {
        await Service(cancel).TranslateAsync(sentence, context, cts.Token);
        throw new Exception("Expected cancellation");
    }
    catch (OperationCanceledException) { Check(cancel.Requests.Count == 1, "dismissal cancels retry"); }
}
var literal = new ScriptedHandler((_, _) => throw new Exception("No request expected"));
Check(await Service(literal).TranslateAsync("https://example.com", context, default) == "https://example.com" && literal.Requests.Count == 0,
    "URL does not get invented translation or unnecessary request");
Console.WriteLine($"Offline checks passed: {count}");

if (args.Contains("--live"))
{
    var key = Environment.GetEnvironmentVariable("DEEPSEEK_API_KEY");
    if (string.IsNullOrWhiteSpace(key) && OperatingSystem.IsWindows())
        key = Environment.GetEnvironmentVariable("DEEPSEEK_API_KEY", EnvironmentVariableTarget.User);
    if (string.IsNullOrWhiteSpace(key)) throw new Exception("Missing DeepSeek key for live test.");
    var live = new DeepSeekTranslationService(new AppSettings { DeepSeekApiKey = key });
    foreach (var source in new[] { "nectar", sentence, translated })
    {
        var output = await live.TranslateAsync(source, context, default);
        Check(new TranslationPolicy(source).Validate(output) is null, "live translation: " + source);
        Console.WriteLine(output);
    }
}

sealed class ScriptedHandler(Func<int, CancellationToken, Task<HttpResponseMessage>> respond) : HttpMessageHandler
{
    public List<string> Requests { get; } = new();
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
    {
        Requests.Add(await request.Content!.ReadAsStringAsync(token));
        return await respond(Requests.Count, token);
    }
}
