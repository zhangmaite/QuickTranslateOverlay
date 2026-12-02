using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace QuickTranslateOverlay.Services;

internal sealed class HotkeyManager : NativeWindow, IDisposable
{
    private const int HotkeyId = 0x5174;
    private const int WmHotkey = 0x0312;
    private const uint ModAlt = 0x0001;
    private const uint ModControl = 0x0002;
    private const uint ModNoRepeat = 0x4000;
    private bool _registered;

    public event EventHandler? HotkeyPressed;
    public HotkeyManager() => CreateHandle(new CreateParams());

    public void Register()
    {
        if (!RegisterHotKey(Handle, HotkeyId, ModControl | ModAlt | ModNoRepeat, (uint)Keys.Q))
            throw new InvalidOperationException("无法注册 Ctrl+Alt+Q。该快捷键可能正被其他程序占用。");
        _registered = true;
    }

    protected override void WndProc(ref Message message)
    {
        if (message.Msg == WmHotkey && message.WParam.ToInt32() == HotkeyId)
            HotkeyPressed?.Invoke(this, EventArgs.Empty);
        base.WndProc(ref message);
    }

    public void Dispose()
    {
        if (_registered) UnregisterHotKey(Handle, HotkeyId);
        DestroyHandle();
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint modifiers, uint virtualKey);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnregisterHotKey(IntPtr hWnd, int id);
}
