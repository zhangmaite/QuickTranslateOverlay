using System.Drawing;
using System.Threading;
using System.Windows;
using System.Windows.Forms;
using QuickTranslateOverlay.Services;

namespace QuickTranslateOverlay;

internal static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        if (ContextReader.TryRunHelper(args))
            return;

        new TranslateApplication().Run();
    }
}

internal sealed class TranslateApplication : System.Windows.Application
{
    private Mutex? _singleInstanceMutex;
    private NotifyIcon? _trayIcon;
    private OverlayWindow? _overlay;
    private HotkeyManager? _hotkey;
    private SelectionCaptureService? _selectionCapture;
    private ContextReader? _contextReader;
    private DeepSeekTranslationService? _translator;
    private CancellationTokenSource? _activeRequest;

    protected override void OnStartup(StartupEventArgs e)
    {
        _singleInstanceMutex = new Mutex(true, "QuickTranslateOverlay.SingleInstance", out var firstInstance);
        if (!firstInstance) { Shutdown(); return; }
        base.OnStartup(e);
        ShutdownMode = ShutdownMode.OnExplicitShutdown;

        var settings = AppSettings.Load();
        _overlay = new OverlayWindow();
        _overlay.Dismissed += (_, _) => _activeRequest?.Cancel();
        _selectionCapture = new SelectionCaptureService();
        _contextReader = new ContextReader(settings.MaxNearbyCharacters);
        _translator = new DeepSeekTranslationService(settings);
        _trayIcon = new NotifyIcon
        {
            Icon = SystemIcons.Application,
            Text = "Quick Translate Overlay",
            Visible = true,
            ContextMenuStrip = BuildTrayMenu()
        };

        _hotkey = new HotkeyManager();
        _hotkey.HotkeyPressed += (_, _) => _ = TranslateSelectionAsync();
        try { _hotkey.Register(); }
        catch (Exception ex)
        {
            System.Windows.MessageBox.Show(ex.Message, "Quick Translate Overlay", MessageBoxButton.OK, MessageBoxImage.Error);
            Shutdown();
        }
    }

    private ContextMenuStrip BuildTrayMenu()
    {
        var menu = new ContextMenuStrip();
        menu.Items.Add("打开配置文件夹", null, (_, _) => AppSettings.OpenConfigFolder());
        menu.Items.Add("隐藏翻译窗口", null, (_, _) => _overlay?.Hide());
        menu.Items.Add("退出", null, (_, _) => Shutdown());
        return menu;
    }

    private async Task TranslateSelectionAsync()
    {
        if (_overlay is null || _selectionCapture is null || _contextReader is null || _translator is null) return;

        var request = new CancellationTokenSource();
        var previousRequest = _activeRequest;
        _activeRequest = request;
        previousRequest?.Cancel();
        var token = request.Token;
        try
        {
            var sourceWindow = ContextReader.GetForegroundWindowHandle();
            var contextTask = _contextReader.ReadAsync(sourceWindow, token);
            var selectedText = await _selectionCapture.GetSelectedTextAsync(token);
            if (string.IsNullOrWhiteSpace(selectedText))
            {
                request.Cancel();
                try { await contextTask; } catch (OperationCanceledException) { }
                if (ReferenceEquals(_activeRequest, request))
                    _overlay.ShowMessage("未读取到选中的文字。请重新选中文本后按 Ctrl+Alt+Q。");
                return;
            }

            token.ThrowIfCancellationRequested();
            _overlay.ShowLoading();
            var context = await contextTask;
            var result = await _translator.TranslateAsync(selectedText.Trim(), context, token);
            if (ReferenceEquals(_activeRequest, request))
                _overlay.ShowTranslation(result);
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested)
        {
            if (ReferenceEquals(_activeRequest, request)) _overlay.Hide();
        }
        catch (Exception ex)
        {
            AppLogger.Write(ex);
            if (ReferenceEquals(_activeRequest, request)) _overlay.ShowMessage(ex.Message);
        }
        finally
        {
            if (ReferenceEquals(_activeRequest, request)) _activeRequest = null;
            request.Dispose();
        }
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _activeRequest?.Cancel();
        _hotkey?.Dispose();
        if (_trayIcon is not null) { _trayIcon.Visible = false; _trayIcon.Dispose(); }
        _overlay?.CloseForExit();
        _singleInstanceMutex?.Dispose();
        base.OnExit(e);
    }
}
