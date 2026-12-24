using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text.Json;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace Vega.StarlitChristmasTree;

internal static class Program
{
    [STAThread]
    static void Main()
    {
        ApplicationConfiguration.Initialize();
        Application.Run(new MainWindow());
    }
}

internal sealed class MainWindow : Form
{
    private const string Origin = "https://starlit.local";
    private const string GalleryUri = Origin + "/gallery.html";
    private const string PlayerUri = Origin + "/index.html";
    private static readonly string AppDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Vega", "StarlitChristmasTree");
    private static readonly string PreferencesFile = Path.Combine(AppDir, "preferences.json");
    private readonly WebView2 web = new() { Dock = DockStyle.Fill, DefaultBackgroundColor = Color.FromArgb(7, 12, 24) };
    private readonly CancellationTokenSource lifetime = new();
    private Rectangle galleryBounds;
    private FormWindowState galleryState;
    private string? documentScriptId;
    private JsonElement? preferences;
    private int selectedIndex;
    private long navigationEpoch;
    private bool playerOpen;
    private bool transitioning;
    private bool replayPending;
    private bool snapshotPending;

    public MainWindow()
    {
        Text = "星雪之树 · Designed by Vega";
        ClientSize = new Size(1120, 760);
        MinimumSize = new Size(720, 460);
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.FromArgb(7, 12, 24);
        KeyPreview = true;
        Icon = System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Controls.Add(web);
        LoadPreferences();
        Shown += async (_, _) => await InitializeAsync();
        Activated += (_, _) => { if (playerOpen) TopMost = true; };
        Deactivate += (_, _) => { if (playerOpen) TopMost = false; };
        KeyDown += (_, args) =>
        {
            if (playerOpen && args.KeyCode == Keys.Escape)
            {
                args.SuppressKeyPress = true;
                ReturnToGallery();
            }
        };
    }

    private async Task InitializeAsync()
    {
        try
        {
            string assets = Path.Combine(AppContext.BaseDirectory, "Resources");
            if (!File.Exists(Path.Combine(assets, "gallery.html")) || !File.Exists(Path.Combine(assets, "index.html")))
                throw new FileNotFoundException("安装包缺少收藏馆或互动素材，请重新下载完整压缩包。");
            Directory.CreateDirectory(AppDir);
            var env = await CoreWebView2Environment.CreateAsync(null, Path.Combine(AppDir, "WebView2"));
            await web.EnsureCoreWebView2Async(env);
            if (IsDisposed) return;
            var core = web.CoreWebView2;
            core.SetVirtualHostNameToFolderMapping("starlit.local", assets, CoreWebView2HostResourceAccessKind.Deny);
            core.Settings.AreDevToolsEnabled = false;
            core.Settings.AreDefaultContextMenusEnabled = false;
            core.Settings.AreDefaultScriptDialogsEnabled = false;
            core.Settings.IsStatusBarEnabled = false;
            core.Settings.AreHostObjectsAllowed = false;
            core.Settings.IsWebMessageEnabled = true;
            core.NavigationStarting += (_, args) =>
            {
                if (!IsLocalDocument(args.Uri)) args.Cancel = true;
            };
            core.NewWindowRequested += (_, args) => { args.Handled = true; };
            core.PermissionRequested += (_, args) => { args.State = CoreWebView2PermissionState.Deny; };
            core.AddWebResourceRequestedFilter("*", CoreWebView2WebResourceContext.All);
            core.WebResourceRequested += (_, args) =>
            {
                if (!IsLocalResource(args.Request.Uri))
                    args.Response = env.CreateWebResourceResponse(new MemoryStream(Array.Empty<byte>()), 403, "Offline resources only", "Content-Type: text/plain\r\n");
            };
            // The browser's ordinary blob PNG downloads remain user-initiated; remote pages cannot load.
            core.WebMessageReceived += async (_, args) => await HandleMessageAsync(args);
            core.NavigationCompleted += async (_, args) => await HandleNavigationAsync(args);
            await RefreshDocumentScriptAsync();
            core.Navigate(GalleryUri);
        }
        catch (WebView2RuntimeNotFoundException)
        {
            MessageBox.Show(this, "此电脑尚未安装 Microsoft Edge WebView2 Runtime。请从微软官方网站安装 Evergreen Runtime，再打开星雪之树。\n\nhttps://developer.microsoft.com/microsoft-edge/webview2/", "需要 WebView2 Runtime", MessageBoxButtons.OK, MessageBoxIcon.Information);
            Close();
        }
        catch (Exception ex)
        {
            if (!IsDisposed) MessageBox.Show(this, "星雪之树启动失败：" + ex.Message, "无法启动", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }
    }

    private static bool IsLocalResource(string value)
    {
        if (value.StartsWith("data:", StringComparison.OrdinalIgnoreCase) || value.StartsWith("blob:" + Origin + "/", StringComparison.OrdinalIgnoreCase)) return true;
        return Uri.TryCreate(value, UriKind.Absolute, out var uri) && uri.Scheme == Uri.UriSchemeHttps && uri.Host.Equals("starlit.local", StringComparison.OrdinalIgnoreCase) && uri.IsDefaultPort;
    }

    private static bool IsLocalDocument(string value)
        => Uri.TryCreate(value, UriKind.Absolute, out var uri) && IsLocalResource(value) && (uri.AbsolutePath is "/gallery.html" or "/index.html");

    private async Task RefreshDocumentScriptAsync()
    {
        var core = web.CoreWebView2;
        if (documentScriptId != null) core.RemoveScriptToExecuteOnDocumentCreated(documentScriptId);
        string prefs = preferences.HasValue ? preferences.Value.GetRawText() : "null";
        documentScriptId = await core.AddScriptToExecuteOnDocumentCreatedAsync("""
            window.starlitPlatform = 'windows';
            window.starlitCapabilities = Object.freeze({dynamicWallpaper:false,staticWallpaper:true,startup:false});
            """ + "\nwindow.starlitPrefs = " + prefs + ";\n" + """
            if (location.pathname.endsWith('/index.html')) {
                window.webkit = {messageHandlers:{wallpaperSave:{postMessage(data){
                    window.chrome.webview.postMessage({action:'save', name:data.name, png:data.png});
                }}}};
            }
            window.addEventListener('keydown', e => {
                if (e.key === 'Escape' && location.pathname.endsWith('/index.html')) {
                    e.preventDefault(); e.stopImmediatePropagation();
                    window.chrome.webview.postMessage({action:'back'});
                }
            }, true);
            """);
    }

    private async Task HandleMessageAsync(CoreWebView2WebMessageReceivedEventArgs args)
    {
        if (!IsLocalDocument(args.Source) || !args.Source.StartsWith(Origin + "/", StringComparison.OrdinalIgnoreCase)) return;
        try
        {
            if (args.WebMessageAsJson.Length > 80_000_000) return;
            using var parsed = JsonDocument.Parse(args.WebMessageAsJson);
            var root = parsed.RootElement;
            if (root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("action", out var field) || field.ValueKind != JsonValueKind.String) return;
            string? action = field.GetString();
            if (action == "save" && playerOpen && args.Source == PlayerUri)
            {
                HandleSave(root);
                return;
            }
            if (args.WebMessageAsJson.Length > 16_384) return;
            if (action == "prefs")
            {
                if (root.TryGetProperty("prefs", out var value) && value.ValueKind == JsonValueKind.Object)
                {
                    preferences = CleanPreferences(value);
                    PersistPreferences();
                    await RefreshDocumentScriptAsync();
                    if (playerOpen && !transitioning) await ApplyPreferencesAsync();
                }
                return;
            }
            if (action is "back" or "close")
            {
                if (playerOpen) ReturnToGallery();
                else if (action == "close" && !transitioning) Close();
                return;
            }
            if (transitioning || playerOpen) return;
            if (action is not ("play" or "replay" or "wallpaper")) return;
            int index = 0;
            if (root.TryGetProperty("index", out var ix) && ix.TryGetInt32(out int candidate)) index = candidate;
            if (index < 0 || index >= 24) return;
            bool snapshot = action == "wallpaper";
            if (snapshot)
            {
                var decision = MessageBox.Show(this, "Windows 版目前提供静态壁纸：将选中的圣诞树生成一张带作者署名的图片并设为桌面。实时动态、桌面点击交互仍待 Windows 真机验证。\n\n这会更换当前 Windows 壁纸；生成图片约需 8 秒。之后可在 Windows 设置 → 个性化 → 背景中改回原壁纸。继续吗？", "设置静态桌面壁纸", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
                if (decision != DialogResult.Yes) return;
            }
            if (root.TryGetProperty("prefs", out var effective) && effective.ValueKind == JsonValueKind.Object)
            {
                preferences = CleanPreferences(effective);
                PersistPreferences();
                await RefreshDocumentScriptAsync();
                if (transitioning || playerOpen || IsDisposed) return;
            }
            EnterPlayer(index, action == "replay", snapshot);
        }
        catch (Exception ex)
        {
            if (!IsDisposed) MessageBox.Show(this, "操作未完成：" + ex.Message, "星雪之树", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
    }

    private void EnterPlayer(int index, bool replay, bool snapshot)
    {
        if (playerOpen || transitioning || web.CoreWebView2 == null) return;
        var screen = Screen.FromControl(this);
        galleryState = WindowState;
        galleryBounds = WindowState == FormWindowState.Normal ? Bounds : RestoreBounds;
        selectedIndex = index;
        replayPending = replay;
        snapshotPending = snapshot;
        playerOpen = true;
        transitioning = true;
        ++navigationEpoch;
        WindowState = FormWindowState.Normal;
        MinimumSize = Size.Empty;
        FormBorderStyle = FormBorderStyle.None;
        Bounds = screen.Bounds;
        TopMost = true;
        web.CoreWebView2.Navigate(PlayerUri);
    }

    private void ReturnToGallery()
    {
        if (!playerOpen || IsDisposed) return;
        ++navigationEpoch;
        playerOpen = false;
        transitioning = true;
        replayPending = snapshotPending = false;
        TopMost = false;
        FormBorderStyle = FormBorderStyle.Sizable;
        MinimumSize = new Size(720, 460);
        WindowState = FormWindowState.Normal;
        Bounds = galleryBounds;
        WindowState = galleryState == FormWindowState.Maximized ? FormWindowState.Maximized : FormWindowState.Normal;
        web.CoreWebView2?.Navigate(GalleryUri);
    }

    private async Task HandleNavigationAsync(CoreWebView2NavigationCompletedEventArgs args)
    {
        long epoch = navigationEpoch;
        try
        {
            if (IsDisposed) return;
            if (!args.IsSuccess)
            {
                // Ignore superseded navigation (e.g. Esc while the scene is loading).
                if (args.WebErrorStatus == CoreWebView2WebErrorStatus.OperationCanceled) return;
                throw new InvalidOperationException($"本地页面加载失败：{args.WebErrorStatus}");
            }
            if (!playerOpen || web.CoreWebView2.Source != PlayerUri)
            {
                transitioning = false;
                return;
            }
            string script = "window.wallpaper.select(" + selectedIndex + ");window.wallpaper.mode(false);";
            if (replayPending) script += "window.wallpaper.replay();";
            var result = await web.CoreWebView2.ExecuteScriptAsync("(() => {" + script + " return !!window.wallpaper;})()");
            if (result != "true") throw new InvalidOperationException("互动页面未正确加载。");
            await ApplyPreferencesAsync();
            if (epoch != navigationEpoch || IsDisposed) return;
            transitioning = false;
            web.Focus();
            if (snapshotPending)
            {
                snapshotPending = false;
                // Do not let pointer gestures modify the requested frame during capture.
                await web.CoreWebView2.ExecuteScriptAsync("window.wallpaper.mode(true);document.querySelector('canvas.scene').style.pointerEvents='none';");
                await CaptureAndSetWallpaperAsync(epoch);
            }
        }
        catch (OperationCanceledException) { }
        catch (Exception ex)
        {
            if (epoch != navigationEpoch || IsDisposed) return;
            transitioning = false;
            MessageBox.Show(this, "操作未完成：" + ex.Message, "星雪之树", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            if (playerOpen) ReturnToGallery();
        }
    }

    private async Task ApplyPreferencesAsync()
    {
        if (!preferences.HasValue) return;
        string data = preferences.Value.GetRawText();
        await web.CoreWebView2.ExecuteScriptAsync("window.wallpaper?.applyPrefs?.(" + data + ");");
    }

    private async Task CaptureAndSetWallpaperAsync(long epoch)
    {
        // Give the selected realm time to settle after a transition, then capture the real canvas.
        await Task.Delay(7600, lifetime.Token);
        if (!playerOpen || epoch != navigationEpoch || IsDisposed) return;
        // Use the shared export API: this captures the actual selected tree and preserves Designed by Vega.
        var result = await web.CoreWebView2.ExecuteScriptAsync("(() => {const w=window.wallpaper;return w?.inspect?.().realm===" + selectedIndex + "?w.snapshot():null;})()");
        if (epoch != navigationEpoch || !playerOpen || IsDisposed) return;
        string? encoded = JsonSerializer.Deserialize<string>(result);
        const string prefix = "data:image/png;base64,";
        if (encoded == null || !encoded.StartsWith(prefix, StringComparison.Ordinal) || encoded.Length > 80_000_000) throw new InvalidOperationException("无法生成壁纸图片。");
        byte[] bytes = Convert.FromBase64String(encoded[prefix.Length..]);
        string directory = Path.Combine(AppDir, "Wallpapers");
        Directory.CreateDirectory(directory);
        // BMP is accepted by the published SystemParametersInfo API across supported Windows versions.
        // Retain previous captures so an existing wallpaper does not disappear if a later application fails.
        string file = Path.Combine(directory, "Vega-Tree-" + (selectedIndex + 1).ToString("00") + "-" + DateTime.UtcNow.ToString("yyyyMMddHHmmssfff") + ".bmp");
        using (var data = new MemoryStream(bytes))
        using (var loaded = Image.FromStream(data))
        using (var bitmap = new Bitmap(loaded))
            bitmap.Save(file, ImageFormat.Bmp);
        if (!SystemParametersInfoW(0x0014, 0, file, 0x0001 | 0x0002))
            throw new InvalidOperationException("Windows 未能设置该静态壁纸，可能受系统策略限制。图片已保存在本机，可手动选择。\n" + file);
        ReturnToGallery();
        MessageBox.Show(this, "已更换为静态桌面壁纸。你仍可以在 Windows 个性化设置中随时恢复其他壁纸。", "星雪之树 · Designed by Vega", MessageBoxButtons.OK, MessageBoxIcon.Information);
    }

    private void HandleSave(JsonElement root)
    {
        if (!root.TryGetProperty("png", out var data) || data.ValueKind != JsonValueKind.String) return;
        const string prefix = "data:image/png;base64,";
        string? encoded = data.GetString();
        if (encoded == null || !encoded.StartsWith(prefix, StringComparison.Ordinal) || encoded.Length > 79_000_000) return;
        byte[] bytes = Convert.FromBase64String(encoded[prefix.Length..]);
        if (bytes.Length < 8 || !bytes.AsSpan(0,8).SequenceEqual(new byte[]{137,80,78,71,13,10,26,10})) return;
        string name = "Vega-星雪之树.png";
        if (root.TryGetProperty("name", out var fileName) && fileName.ValueKind == JsonValueKind.String)
        {
            string proposed = Path.GetFileName(fileName.GetString() ?? "");
            if (proposed.Length < 128 && proposed.EndsWith(".png", StringComparison.OrdinalIgnoreCase) && !proposed.Any(c => Path.GetInvalidFileNameChars().Contains(c))) name = proposed;
        }
        using var dialog = new SaveFileDialog { Filter = "PNG 图片 (*.png)|*.png", DefaultExt = "png", AddExtension = true, FileName = name, OverwritePrompt = true };
        if (dialog.ShowDialog(this) == DialogResult.OK) File.WriteAllBytes(dialog.FileName, bytes);
    }

    private static JsonElement CleanPreferences(JsonElement source)
    {
        var clean = new Dictionary<string, object?>();
        if (source.TryGetProperty("lines", out var lines))
        {
            if (lines.ValueKind == JsonValueKind.Null) clean["lines"] = null;
            else if (lines.ValueKind == JsonValueKind.Array)
                clean["lines"] = lines.EnumerateArray().Where(x => x.ValueKind == JsonValueKind.String).Take(6).Select(x => { string s = x.GetString() ?? ""; return s.Length <= 80 ? s : s[..80]; }).ToArray();
        }
        if (source.TryGetProperty("textColor", out var color) && color.ValueKind == JsonValueKind.String)
        {
            string? s = color.GetString();
            if (s == "" || (s?.Length == 7 && s[0] == '#' && s[1..].All(Uri.IsHexDigit))) clean["textColor"] = s;
        }
        if (source.TryGetProperty("textScale", out var scale) && scale.ValueKind == JsonValueKind.Number && scale.TryGetDouble(out double n) && double.IsFinite(n))
            clean["textScale"] = Math.Clamp(n, 0.7, 1.35);
        foreach (string key in new[] { "showText", "rotate", "lowPower" })
            if (source.TryGetProperty(key, out var v) && v.ValueKind is JsonValueKind.True or JsonValueKind.False) clean[key] = v.GetBoolean();
        return JsonSerializer.SerializeToElement(clean);
    }

    private void LoadPreferences()
    {
        try
        {
            if (!File.Exists(PreferencesFile)) return;
            using var document = JsonDocument.Parse(File.ReadAllText(PreferencesFile));
            if (document.RootElement.ValueKind == JsonValueKind.Object) preferences = CleanPreferences(document.RootElement);
        }
        catch (IOException) { }
        catch (JsonException) { }
        catch (UnauthorizedAccessException) { }
    }

    private void PersistPreferences()
    {
        if (!preferences.HasValue) return;
        Directory.CreateDirectory(AppDir);
        string temp = PreferencesFile + ".tmp";
        File.WriteAllText(temp, preferences.Value.GetRawText());
        File.Move(temp, PreferencesFile, true);
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        lifetime.Cancel();
        lifetime.Dispose();
        base.OnFormClosed(e);
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SystemParametersInfoW(uint uiAction, uint uiParam, string pvParam, uint fWinIni);
}
