# 星雪之树 · Starlit Christmas Tree

**Designed by Vega — AI-assisted interactive artwork**

为二十四岁生日创作的 24 棵粒子圣诞树，120 种礼物魔法。Mac 壁纸版完全离线运行，保留网页中的旋转、礼盒、秘境、雪夜电影和祝福。

## 使用

1. 双击 `星雪之树.app`，菜单栏出现 ✧ 图标。
2. 桌面壁纸模式：动画位于桌面图标下方，鼠标穿透，原壁纸设置不变。
3. 在 ✧ 菜单选择「互动游玩模式」：桌面可拖动旋转、点击礼盒、选择圣诞树。普通应用窗口保持在上层；桌面图标在此模式暂时不可点击。
4. Esc 或菜单「桌面壁纸模式」返回。菜单可暂停、切换树、隐藏可选生日题词（署名保留）、重播开场、保存画面、退出。
5. 退出时原桌面壁纸自动显示。App 不监听全局按键，不请求辅助功能或录屏权限，不安装登录项。

## Build

macOS 12+（当前仅在 Apple Silicon 本机系统实测）；在安装 Xcode Command Line Tools 后运行：

```sh
./build.sh
```

输出 `dist/星雪之树.app`。本地构建使用 ad-hoc 签名，未经 Apple Developer ID 签名及公证，不应向公众分发为已受信任的 Mac 安装包。

## Attribution and license

Creative direction and design: **Vega**. AI-assisted software development.

个人非商用署名许可草案见 [LICENSE-DRAFT.md](LICENSE-DRAFT.md)。当前尚未批准公开许可。商业授权应通过最终官方仓库指定渠道联系 Vega。

Embedded Great Vibes font: Copyright 2015 The Great Vibes Pro Project Authors; licensed under SIL Open Font License 1.1. The original license notice is embedded in Resources/index.html. This separate font license is not restricted by the project's draft license.
