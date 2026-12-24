# 星雪之树 · Starlit Christmas Tree

**Designed by Vega** · AI-assisted interactive art

把二十四岁，种成二十四棵会发光的圣诞树。

24 棵各不相同的粒子圣诞树、120 个礼物魔法与 24 个秘境。一片雪花穿过冬夜小镇，抵达星雪世界；跟随星光轮播，也可以自由探索。

## Live / 在线体验

[在浏览器打开星雪之树（Vega 专属域名）](https://dl.aling.love/starlit-christmas-tree/20261225/index.html) · [备用访问地址](https://vega-starlit-christmas-tree.vegashadeling.chatgpt.site)

- 电影式开场、24 棵树的独立运镜与粒子变换、生日双语祝福结尾。
- 拖动旋转、点击礼盒可触发主题专属效果，多个礼物效果可同时播放。
- 浏览器版源码位于 [web/index.html](web/index.html)，是离线可运行的单文件。

![Mac native wallpaper preview](media/mac-preview.png)

## 星雪收藏馆 / Desktop studio

24 棵树的收藏馆、搜索、收藏、全屏游玩，自定义最多六行粒子题词、字号与颜色，以及轮播和省电偏好。原作署名独立保留。

![星雪收藏馆实际运行界面](media/studio-gallery.png)

![中英文自定义粒子题词](media/custom-particle-wishes.png)

[2.0 体验版下载 · Vega 专属域名](https://dl.aling.love/starlit-christmas-tree/download.html) · [GitHub Releases](https://github.com/YI260602/starlit-christmas-tree/releases/tag/v2.0.0-preview.1)

## macOS 交互壁纸 / Interactive desktop

不只是播放器：原生 AppKit + WebKit 桌面层，使用本地页面，无需联网。

- 运行 `星雪之树.app` 打开收藏馆，菜单栏出现戴星冠的小圣诞树图标。可在菜单打开收藏馆。
- **桌面壁纸模式**：树在桌面图标下方安静旋转，鼠标穿透、正常使用 Finder，不改变系统的原壁纸。
- **互动游玩模式**：桌面可拖动、拆礼物、切换秘境；普通应用仍在上层，桌面图标暂时不接收点击。Esc 或菜单切回壁纸模式。
- 可隐藏生日题词（仍保留 Designed by Vega）、暂停、切换树、重播开场、保存画面。
- 不需要辅助功能、屏幕录制权限，不在后台联网，不会自动设置开机启动。退出应用恢复原壁纸。

### Build from source / 从源码构建

macOS 12+，需 Xcode Command Line Tools（原生 Apple Silicon 本机已验证，Intel 与旧版系统尚未实测）。

```sh
./build.sh
```

打开 `dist/星雪之树.app`。构建采用本地 ad-hoc 签名；目前没有 Apple Developer ID 签名或公证。预览发行包仅用于体验，不是经 Apple 公证的正式安装包。无需降低系统安全设置；如安装包被系统拦截，可自行从本仓库源码构建。

## Windows 体验版 / Windows preview

Windows 10/11 x64：相同收藏馆、全屏互动与自定义题词，使用 WebView2 本地运行。当前桌面壁纸功能为静态星树画面；Windows 实时动态桌面层尚未验证，不能视为与 Mac 的动态壁纸功能相同。请参阅 [Windows 构建说明](Windows/README.md)。

## Project structure / 源码结构

- `web/index.html` — standalone browser edition.
- `web/download.html` — official lightweight download page.
- `Resources/index.html` — offline shared rendering and interactive experience.
- `Resources/gallery.html` — shared desktop gallery, favorites and customizable particle text.
- `Windows/` — native WebView2 Windows host and build instructions.
- `Sources/main.swift` — native desktop shell, status menu and save dialog.
- `build.sh` — local build script.
- `LICENSE.md` — bilingual personal noncommercial attribution license.
- `THIRD-PARTY-NOTICES.md` — separately licensed embedded typeface.

## Attribution & commercial licensing / 署名与商用授权

**星雪之树 · Designed by Vega**. © 2026 Vega, as applicable.

个人非商用使用免费，但必须保留署名。禁止未经授权商用或二次发布改版。商业用途须先联系 Vega，取得书面授权并按约支付授权费。
本项目是公开源码、限制商用（source-available），不是 OSI 认可的开放源码许可。详见 [LICENSE.md](LICENSE.md)。

For commercial licensing enquiries, open an issue titled **Commercial licensing enquiry** in this repository. Do not post confidential information in a public issue; detailed terms and fees will be agreed separately in writing.

如需商用，可在本仓库的 Issues 创建「商业授权咨询」；请勿在公开 issue 留下隐私信息，具体授权范围与费用另行书面协商。

Embedded Great Vibes font is licensed independently under OFL 1.1; see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
