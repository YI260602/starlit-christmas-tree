# 星雪之树 · Windows 预览版 / Windows preview

**Designed by Vega** · 个人非商用、必须署名。完整条款见本目录随包附带的 `LICENSE.md`，第三方许可见 `THIRD-PARTY-NOTICES.md`。

此预览针对 Windows 10 1809+ / Windows 11 x64，使用 WinForms + Microsoft Edge WebView2，采用本地资源。自包含 .NET 8 运行时，不需要另装 .NET 或开发工具。普通安装包提供开始菜单与可选桌面快捷方式，不需要管理员权限，不自动加入开机启动；便携版本可解压到任意文件夹后打开 `StarlitChristmasTree.exe`。

- 收藏馆、24 棵树互动、全屏播放、保存图片及自定义祝福，按 Esc 回收藏馆。
- Windows 的「设置壁纸」明确为**静态**：在你确认后生成实际渲染图（约 8 秒），保留作者署名，通过 Windows 提供的桌面壁纸 API 应用。实时动态桌面壁纸/在桌面图标之间互动暂未支持；可在软件内部全屏互动。设置静态壁纸会更换当前系统壁纸，可在 Windows 设置 → 个性化 → 背景选择其他壁纸。
- 喜好和文字设置只存在本机 WebView2/local data 目录，不会上传。软件本体不连接网络；若缺少共享的 WebView2 Runtime，安装包会先征求同意再调用已验证微软签名的官方安装程序（需联网下载该组件）。便携版如缺组件，可从 https://developer.microsoft.com/microsoft-edge/webview2/ 获取免费 Evergreen Runtime。
- 这是**未签名的测试构建**，不是已通过 Windows 真机验收的正式发行版。Windows 可能出现 SmartScreen 提醒或阻止；不要为安装关闭系统安全措施。可信正式发布需另行签名/商店流程。
- Windows 真机验证仍需完成安装/卸载、收藏馆/播放/返回、自定义文字持久化、静态壁纸应用、多显示器及兼容性测试。卸载不删除个人保存的壁纸和 WebView2 本地偏好（原有桌面壁纸可能仍引用图片）。如不需要，可先从系统设置换壁纸，再手动清理 `%LOCALAPPDATA%\Vega\StarlitChristmasTree`。

## 开发构建 / Build

在 Windows 电脑中安装 .NET 8 SDK，运行：

```powershell
./Windows/build.ps1
```

如已安装 Inno Setup 6（https://jrsoftware.org/isinfo.php），可运行：

```powershell
./Windows/build.ps1 -Installer
```

安装器使用英文系统向导，关键许可及 WebView2 安装提示均包含中文。结果在 `dist/windows/`。GitHub Actions `Windows preview build` 也可生成便携 zip 与 Inno 安装器，供真机验收，不会自动上传到 Releases。该项目固定了 Microsoft.Web.WebView2 NuGet 版本，Windows 运行时由微软 Evergreen 更新机制提供。

Microsoft WebView2 SDK/Runtime 各自适用微软的独立授权，.NET 自包含运行时适用其开源许可及随包许可。Vega 的个人非商用许可不覆盖第三方软件的独立授权。
