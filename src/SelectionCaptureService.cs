using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace QuickTranslateOverlay.Services;

internal sealed class SelectionCaptureService
{
    public async Task<string?> GetSelectedTextAsync(CancellationToken cancellationToken)
    {
        if (!await WaitForHotkeyReleaseAsync(cancellationToken))
            throw new InvalidOperationException("请松开 Ctrl+Alt+Q 后再试一次。");

        for (var copyAttempt = 0; copyAttempt < 3; copyAttempt++)
        {
            var sequenceBeforeCopy = GetClipboardSequenceNumber();
            if (!TrySendCopy())
            {
                await Task.Delay(80, cancellationToken);
                continue;
            }

            for (var poll = 0; poll < 14; poll++)
            {
                await Task.Delay(40, cancellationToken);
                if (GetClipboardSequenceNumber() == sequenceBeforeCopy) continue;

                var text = TryGetClipboardText();
                if (!string.IsNullOrWhiteSpace(text)) return text;
            }

            await Task.Delay(60, cancellationToken);
        }

        return null;
    }

    private static async Task<bool> WaitForHotkeyReleaseAsync(CancellationToken cancellationToken)
    {
        for (var i = 0; i < 120; i++)
        {
            if (!IsKeyDown(0x11) && !IsKeyDown(0x12) && !IsKeyDown(0x51))
            {
                await Task.Delay(35, cancellationToken);
                return true;
            }
            await Task.Delay(25, cancellationToken);
        }

        return false;
    }

    private static bool IsKeyDown(int key) => (GetAsyncKeyState(key) & 0x8000) != 0;
    private static string? TryGetClipboardText() { try { return System.Windows.Clipboard.ContainsText() ? System.Windows.Clipboard.GetText() : null; } catch { return null; } }
    private static bool TrySendCopy() { try { SendKeys.SendWait("^c"); return true; } catch { return false; } }

    [DllImport("user32.dll")]
    private static extern short GetAsyncKeyState(int virtualKey);
    [DllImport("user32.dll")]
    private static extern uint GetClipboardSequenceNumber();
}
