using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Automation;
using QuickTranslateOverlay.Models;

namespace QuickTranslateOverlay.Services;

internal sealed class ContextReader
{
    private const string HelperArgument = "--context-helper";
    private const int ContextTimeoutMilliseconds = 900;
    private readonly int _maxCharacters;

    public ContextReader(int maxCharacters) => _maxCharacters = Math.Clamp(maxCharacters, 0, 5000);

    public static IntPtr GetForegroundWindowHandle() => GetForegroundWindow();

    public async Task<TranslationContext> ReadAsync(IntPtr handle, CancellationToken cancellationToken)
    {
        var title = GetWindowTitle(handle);
        var processName = GetProcessName(handle);
        var nearby = await ReadNearbyTextInHelperAsync(handle, cancellationToken);
        return new TranslationContext(processName, title, nearby);
    }

    private async Task<string> ReadNearbyTextInHelperAsync(IntPtr handle, CancellationToken cancellationToken)
    {
        if (handle == IntPtr.Zero || _maxCharacters == 0 || string.IsNullOrWhiteSpace(Environment.ProcessPath))
            return string.Empty;

        Directory.CreateDirectory(AppSettings.ConfigDirectory);
        var outputPath = Path.Combine(AppSettings.ConfigDirectory, $"context-{Guid.NewGuid():N}.tmp");
        using var process = new Process
        {
            StartInfo = new ProcessStartInfo
            {
                FileName = Environment.ProcessPath,
                UseShellExecute = false,
                CreateNoWindow = true,
                WindowStyle = ProcessWindowStyle.Hidden
            }
        };
        process.StartInfo.ArgumentList.Add(HelperArgument);
        process.StartInfo.ArgumentList.Add(handle.ToInt64().ToString(CultureInfo.InvariantCulture));
        process.StartInfo.ArgumentList.Add(_maxCharacters.ToString(CultureInfo.InvariantCulture));
        process.StartInfo.ArgumentList.Add(outputPath);

        try
        {
            if (!process.Start())
                return string.Empty;

            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            timeout.CancelAfter(ContextTimeoutMilliseconds);
            try
            {
                await process.WaitForExitAsync(timeout.Token);
            }
            catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
            {
                KillHelper(process);
                return string.Empty;
            }

            cancellationToken.ThrowIfCancellationRequested();
            if (process.ExitCode != 0 || !File.Exists(outputPath))
                return string.Empty;

            var text = await File.ReadAllTextAsync(outputPath, cancellationToken);
            return text.Length <= _maxCharacters ? text : text[.._maxCharacters];
        }
        finally
        {
            KillHelper(process);
            TryDelete(outputPath);
        }
    }

    public static bool TryRunHelper(string[] args)
    {
        if (args.Length == 0 || !string.Equals(args[0], HelperArgument, StringComparison.Ordinal))
            return false;

        if (args.Length != 4 ||
            !long.TryParse(args[1], NumberStyles.Integer, CultureInfo.InvariantCulture, out var rawHandle) ||
            !int.TryParse(args[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out var requestedCharacters))
        {
            Environment.ExitCode = 2;
            return true;
        }

        var outputPath = Path.GetFullPath(args[3]);
        var allowedRoot = Path.GetFullPath(AppSettings.ConfigDirectory)
            .TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
        if (!outputPath.StartsWith(allowedRoot, StringComparison.OrdinalIgnoreCase))
        {
            Environment.ExitCode = 3;
            return true;
        }

        try
        {
            var text = ReadFocusedElementText(new IntPtr(rawHandle), Math.Clamp(requestedCharacters, 0, 5000));
            Directory.CreateDirectory(AppSettings.ConfigDirectory);
            File.WriteAllText(outputPath, text, new UTF8Encoding(false));
            Environment.ExitCode = 0;
        }
        catch
        {
            Environment.ExitCode = 1;
        }

        return true;
    }

    private static string ReadFocusedElementText(IntPtr handle, int maxCharacters)
    {
        if (handle == IntPtr.Zero || maxCharacters == 0)
            return string.Empty;

        var root = AutomationElement.FromHandle(handle);
        if (root is null)
            return string.Empty;

        AutomationElement element = root;
        try
        {
            var focused = AutomationElement.FocusedElement;
            if (focused is not null && focused.Current.ProcessId == root.Current.ProcessId)
                element = focused;
        }
        catch
        {
            // Use the window root if focus information cannot be read.
        }

        var text = TryReadTextPattern(element, maxCharacters);
        if (string.IsNullOrWhiteSpace(text)) text = TryReadValuePattern(element);
        if (string.IsNullOrWhiteSpace(text)) text = TryReadElementName(element);
        return string.IsNullOrWhiteSpace(text) ? string.Empty : text.Trim();
    }

    private static string TryReadTextPattern(AutomationElement element, int maxCharacters)
    {
        try
        {
            return element.TryGetCurrentPattern(TextPattern.Pattern, out var pattern)
                ? ((TextPattern)pattern).DocumentRange.GetText(maxCharacters)
                : string.Empty;
        }
        catch { return string.Empty; }
    }

    private static string TryReadValuePattern(AutomationElement element)
    {
        try
        {
            return element.TryGetCurrentPattern(ValuePattern.Pattern, out var pattern)
                ? ((ValuePattern)pattern).Current.Value
                : string.Empty;
        }
        catch { return string.Empty; }
    }

    private static string TryReadElementName(AutomationElement element)
    {
        try { return element.Current.Name ?? string.Empty; }
        catch { return string.Empty; }
    }

    private static void KillHelper(Process process)
    {
        try
        {
            if (!process.HasExited)
                process.Kill(entireProcessTree: true);
        }
        catch { }
    }

    private static void TryDelete(string path)
    {
        try { if (File.Exists(path)) File.Delete(path); }
        catch { }
    }

    private static string GetWindowTitle(IntPtr handle)
    {
        var length = GetWindowTextLength(handle);
        if (length <= 0) return string.Empty;
        var buffer = new StringBuilder(length + 1);
        GetWindowText(handle, buffer, buffer.Capacity);
        return buffer.ToString();
    }

    private static string GetProcessName(IntPtr handle)
    {
        try
        {
            GetWindowThreadProcessId(handle, out var processId);
            return Process.GetProcessById((int)processId).ProcessName;
        }
        catch { return string.Empty; }
    }

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
    [DllImport("user32.dll")]
    private static extern int GetWindowTextLength(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
}
