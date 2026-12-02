using System.Text;
using System.Text.RegularExpressions;

namespace QuickTranslateOverlay.Services;

// These are lightweight output checks, not a substitute for semantic translation review.
internal sealed class TranslationPolicy
{
    private static readonly Regex EnglishWord = new("^[A-Za-z]+(?:['’\\-][A-Za-z]+)*$", RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);
    private static readonly Regex CodeIdentifier = new(@"^(?:[A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+|[A-Za-z_]\w*\(\)|[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+)$", RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);
    private static readonly Regex Email = new(@"^[^\s@]+@[^\s@]+\.[^\s@]+$", RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);
    private static readonly Regex Pronunciation = new(@"/([^/\r\n]{1,100})/|\[([^\]\r\n]{1,100})\]", RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);

    public string SelectedText { get; }
    public bool PreserveLiteral { get; }
    public bool IsSingleEnglishWord { get; }
    public bool TranslateToEnglish { get; }

    public TranslationPolicy(string selectedText)
    {
        SelectedText = selectedText.Trim();
        PreserveLiteral = IsLiteral(SelectedText);
        var word = SelectedText.Trim('"', '\'', '“', '”', '‘', '’', '(', ')', '[', ']', ',', '，', '.', '。', '!', '！', '?', '？', ';', '；', ':', '：').Trim();
        IsSingleEnglishWord = !PreserveLiteral && EnglishWord.IsMatch(word);
        TranslateToEnglish = ContainsHan(SelectedText) && !ContainsKanaOrHangul(SelectedText);
    }

    public string Instructions => IsSingleEnglishWord
        ? "The selection is a single English word. Return its spelling and standard IPA in /slashes/, followed by the part of speech and a concise Simplified Chinese definition. Both the IPA and a Chinese meaning are mandatory. An ordinary word such as nectar must be defined, never treated as an untranslated identifier. If it is an abbreviation or a name, explain that in Chinese; do not invent a pronunciation if none is known."
        : TranslateToEnglish
            ? "Translate the selected Chinese text into natural English. Return only the English translation. Translate surrounding prose even when it contains English names or identifiers."
            : "Translate the selected non-Chinese text into Simplified Chinese. The result must contain Chinese translation, not an English paraphrase or a repetition of the source. Return only the translation.";

    public string? Validate(string translation)
    {
        if (string.IsNullOrWhiteSpace(translation))
            return "The response was empty.";
        if (PreserveLiteral)
            return null;
        if (NormalizeForComparison(SelectedText) == NormalizeForComparison(translation))
            return "The response repeated the selected text instead of translating it.";
        if (!TranslateToEnglish && !ContainsHan(translation))
            return "The response did not contain the required Chinese translation or definition.";
        if (TranslateToEnglish && !translation.Any(c => c is >= 'A' and <= 'Z' or >= 'a' and <= 'z'))
            return "The response did not contain the required English translation.";
        if (IsSingleEnglishWord && !HasPronunciation(translation))
            return "The English word response omitted the required IPA pronunciation in /slashes/.";
        return null;
    }

    private static bool IsLiteral(string text)
    {
        if (text.Length == 0) return false;
        if (!text.EnumerateRunes().Any(Rune.IsLetter)) return true;
        if (!text.Any(char.IsWhiteSpace) && Uri.TryCreate(text, UriKind.Absolute, out var uri) &&
            uri.Scheme is "https" or "http" or "ftp") return true;
        return CodeIdentifier.IsMatch(text) || Email.IsMatch(text);
    }

    internal static bool ContainsHan(string text) => text.EnumerateRunes().Any(r =>
        r.Value is >= 0x3400 and <= 0x9FFF or >= 0xF900 and <= 0xFAFF or >= 0x20000 and <= 0x323AF);

    private static bool ContainsKanaOrHangul(string text) => text.EnumerateRunes().Any(r =>
        r.Value is >= 0x3040 and <= 0x30FF or >= 0xFF66 and <= 0xFF9F or >= 0xAC00 and <= 0xD7AF or >= 0x1100 and <= 0x11FF);

    private static string NormalizeForComparison(string text)
    {
        var result = new StringBuilder(text.Length);
        foreach (var rune in text.Normalize(NormalizationForm.FormKC).EnumerateRunes())
            if (Rune.IsLetterOrDigit(rune)) result.Append(Rune.ToLowerInvariant(rune));
        return result.ToString();
    }

    private static bool HasPronunciation(string text)
    {
        foreach (Match match in Pronunciation.Matches(text))
        {
            var value = match.Groups[1].Success ? match.Groups[1].Value : match.Groups[2].Value;
            if (value.Any(c => c is >= 'a' and <= 'z' or >= '\u0250' and <= '\u02FF' or 'æ' or 'ð' or 'θ' or 'ŋ'))
                return true;
        }
        return false;
    }
}
