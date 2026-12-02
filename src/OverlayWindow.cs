using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using WpfButton = System.Windows.Controls.Button;
using WpfBrushes = System.Windows.Media.Brushes;
using WpfColor = System.Windows.Media.Color;

namespace QuickTranslateOverlay;

internal sealed class OverlayWindow : Window
{
    private readonly TextBlock _resultText;
    private readonly WpfButton _copyButton;
    private bool _closingForExit;
    public event EventHandler? Dismissed;

    public OverlayWindow()
    {
        Title = "Quick Translate Overlay";
        Width = 480;
        MinHeight = 120;
        MaxHeight = 560;
        SizeToContent = SizeToContent.Height;
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        Topmost = true;
        Background = WpfBrushes.Transparent;
        AllowsTransparency = true;
        Deactivated += (_, _) => Dismiss();
        PreviewKeyDown += (_, e) => { if (e.Key == Key.Escape) Dismiss(); };
        Closing += (_, e) => { if (!_closingForExit) { e.Cancel = true; Hide(); } };

        _resultText = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap,
            FontSize = 16,
            Foreground = new SolidColorBrush(WpfColor.FromRgb(32, 36, 43)),
            LineHeight = 25,
            Margin = new Thickness(0, 4, 0, 10)
        };

        _copyButton = MakeButton("复制");
        _copyButton.Click += (_, _) =>
        {
            if (!string.IsNullOrWhiteSpace(_resultText.Text)) System.Windows.Clipboard.SetText(_resultText.Text);
        };
        var closeButton = MakeButton("关闭");
        closeButton.Click += (_, _) => Dismiss();

        var buttons = new StackPanel
        {
            Orientation = System.Windows.Controls.Orientation.Horizontal,
            HorizontalAlignment = System.Windows.HorizontalAlignment.Right
        };
        buttons.Children.Add(_copyButton);
        buttons.Children.Add(closeButton);
        var content = new StackPanel();
        content.Children.Add(new ScrollViewer
        {
            MaxHeight = 440,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            Content = _resultText
        });
        content.Children.Add(buttons);

        Content = new Border
        {
            Padding = new Thickness(20, 14, 16, 14),
            CornerRadius = new CornerRadius(12),
            Background = new SolidColorBrush(WpfColor.FromRgb(250, 251, 253)),
            BorderBrush = new SolidColorBrush(WpfColor.FromRgb(210, 215, 224)),
            BorderThickness = new Thickness(1),
            Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 20, ShadowDepth = 4, Opacity = 0.24 },
            Child = content
        };
    }

    public void ShowLoading() => ShowContent("正在翻译…", false);
    public void ShowTranslation(string text) => ShowContent(text, true);
    public void ShowMessage(string text) => ShowContent(text, false);

    private void ShowContent(string text, bool canCopy)
    {
        _resultText.Text = text;
        _copyButton.IsEnabled = canCopy;
        Show();
        UpdateLayout();
        var area = SystemParameters.WorkArea;
        Left = area.Right - ActualWidth - 20;
        Top = area.Top + 20;
        Activate();
    }

    public void CloseForExit() { _closingForExit = true; Close(); }

    private void Dismiss()
    {
        Hide();
        Dismissed?.Invoke(this, EventArgs.Empty);
    }

    private static WpfButton MakeButton(string text) => new()
    {
        Content = text,
        MinWidth = 64,
        Height = 30,
        Margin = new Thickness(8, 0, 0, 0),
        Padding = new Thickness(12, 2, 12, 2)
    };
}
