using System.Diagnostics;
using System.IO;
using System.Text.Json;

namespace QuickTranslateOverlay.Services;

internal sealed class AppSettings
{
    internal const string DefaultDeepSeekModel = "deepseek-flash";

    public string DeepSeekEndpoint { get; set; } = "https://api.deepseek.com/chat/completions";
    public string DeepSeekModel { get; set; } = DefaultDeepSeekModel;
    public string? DeepSeekApiKey { get; set; }
    public string Hotkey { get; set; } = "Ctrl+Alt+Q";
    public int MaxNearbyCharacters { get; set; } = 5000;

    public static string ConfigDirectory => @"D:\QuickTranslateOverlay\config";
    public static string ConfigPath => Path.Combine(ConfigDirectory, "settings.json");

    public static AppSettings Load()
    {
        Directory.CreateDirectory(ConfigDirectory);
        var settings = new AppSettings();
        if (File.Exists(ConfigPath))
        {
            try
            {
                settings = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(ConfigPath), JsonOptions) ?? settings;
            }
            catch (Exception ex) { AppLogger.Write(ex); }
        }

        if (string.IsNullOrWhiteSpace(settings.DeepSeekEndpoint))
            settings.DeepSeekEndpoint = "https://api.deepseek.com/chat/completions";
        settings.DeepSeekModel = NormalizeModel(settings.DeepSeekModel);
        if (settings.MaxNearbyCharacters is < 0 or > 20000)
            settings.MaxNearbyCharacters = 5000;

        File.WriteAllText(ConfigPath, JsonSerializer.Serialize(settings, JsonOptions));
        return settings;
    }

    internal static string NormalizeModel(string? model)
    {
        var name = model?.Trim();
        return string.IsNullOrEmpty(name) ||
            string.Equals(name, "deepseek-v4-flash", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(name, "deepseek-v4-flash-vision-exp", StringComparison.OrdinalIgnoreCase)
            ? DefaultDeepSeekModel
            : name;
    }

    public string ResolveApiKey()
    {
        var key = Environment.GetEnvironmentVariable("DEEPSEEK_API_KEY");
        if (!string.IsNullOrWhiteSpace(key)) return key.Trim();
        if (!string.IsNullOrWhiteSpace(DeepSeekApiKey)) return DeepSeekApiKey.Trim();
        throw new InvalidOperationException("未找到 DeepSeek API key。请设置用户环境变量 DEEPSEEK_API_KEY，或在配置文件中填写 deepSeekApiKey。");
    }

    public static void OpenConfigFolder()
    {
        Directory.CreateDirectory(ConfigDirectory);
        Process.Start(new ProcessStartInfo(ConfigDirectory) { UseShellExecute = true });
    }

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        WriteIndented = true
    };
}

internal static class AppLogger
{
    public static string LogPath => Path.Combine(AppSettings.ConfigDirectory, "error.log");

    public static void Write(Exception exception)
    {
        try
        {
            Directory.CreateDirectory(AppSettings.ConfigDirectory);
            File.AppendAllText(LogPath, $"[{DateTime.Now:yyyy-MM-dd HH:mm:ss}] {exception}\r\n\r\n");
        }
        catch { }
    }
}
