import AppKit
import WebKit
import CoreGraphics
import UniformTypeIdentifiers

final class SceneWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    let qa = CommandLine.arguments.contains("--self-test") || CommandLine.arguments.contains("--studio-test")
    let studioQA = CommandLine.arguments.contains("--studio-test")
    var window: SceneWindow!
    var web: WKWebView!
    var galleryWindow: NSWindow?
    var galleryWeb: WKWebView?
    var galleryReady = false
    var studioPrefs: [String:Any] = [:]
    var studioState: [String:Any] = [:]
    var launchToWallpaper = CommandLine.arguments.contains("--wallpaper")
    var fullScreenPlayer = false
    var status: NSStatusItem!
    var interactive = false
    var paused = false
    var showText = true
    var loaded = false
    var keyMonitor: Any?
    var wallpaperModeItem: NSMenuItem!
    var playModeItem: NSMenuItem!
    var pauseItem: NSMenuItem!
    var titleItem: NSMenuItem!
    var sleepPaused = false
    var userPausedBeforeSleep = false
    let desktopIconLevel = Int(CGWindowLevelForKey(.desktopIconWindow))
    var screen: NSScreen? { NSScreen.main ?? NSScreen.screens.first }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let p = UserDefaults.standard.dictionary(forKey:"StudioPrefs") { studioPrefs = p }
        if let s = UserDefaults.standard.dictionary(forKey:"StudioGalleryState") { studioState = s }
        if let icon = Bundle.main.image(forResource:"AppIcon") { NSApp.applicationIconImage = icon }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.userContentController.add(self, name: "wallpaperSave")
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.setValue(false, forKey: "drawsBackground")
        let full = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = qa ? NSRect(x: full.minX + 80, y: full.minY + 80, width: min(full.width-160, 1200), height: min(full.height-160, 760)) : full
        window = SceneWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.backgroundColor = NSColor(calibratedRed: 0.025, green: 0.035, blue: 0.07, alpha: 1)
        window.isOpaque = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isMovableByWindowBackground = false
        window.contentView = web
        window.level = NSWindow.Level(rawValue: desktopIconLevel - 1)
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        if !qa { installMenu() }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 && self?.interactive == true { if self?.fullScreenPlayer == true { self?.returnToGallery() } else { self?.wallpaperMode() }; return nil }
            return event
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html") else { NSApp.terminate(nil); return }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }
    static func treeMenuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { _ in
            NSColor.black.setFill()
            let star = NSBezierPath()
            for i in 0..<10 {
                let angle = Double(i) * .pi / 5 + .pi / 2
                let radius = i.isMultiple(of: 2) ? 2.8 : 1.2
                let pt = NSPoint(x: 9.5 + cos(angle) * radius, y: 15.1 + sin(angle) * radius)
                if i == 0 { star.move(to: pt) } else { star.line(to: pt) }
            }
            star.close(); star.fill()
            let tree = NSBezierPath()
            let vertices: [NSPoint] = [
                .init(x:9.5,y:12.1),.init(x:14.0,y:7.8),.init(x:12.1,y:7.8),
                .init(x:16.1,y:4.7),.init(x:13.8,y:4.7),.init(x:17.1,y:1.8),
                .init(x:1.9,y:1.8),.init(x:5.2,y:4.7),.init(x:2.9,y:4.7),
                .init(x:6.9,y:7.8),.init(x:5.0,y:7.8)
            ]
            tree.move(to: vertices[0])
            for point in vertices.dropFirst() { tree.line(to: point) }
            tree.close(); tree.fill()
            NSBezierPath(roundedRect: NSRect(x:8.4,y:0,width:2.2,height:2.5), xRadius:0.6,yRadius:0.6).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
    func installMenu() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = Self.treeMenuIcon()
        status.button?.setAccessibilityLabel("星雪之树 · Vega")
        status.button?.toolTip = "星雪之树 · Vega"
        let menu = NSMenu()
        let name = NSMenuItem(title: "星雪之树 · Designed by Vega", action: nil, keyEquivalent: "")
        menu.addItem(name); menu.addItem(.separator())
        menu.addItem(makeItem("打开星雪收藏馆", #selector(openGallery)))
        wallpaperModeItem = makeItem("桌面壁纸模式", #selector(wallpaperMode)); wallpaperModeItem.state = .on; menu.addItem(wallpaperModeItem)
        playModeItem = makeItem("互动游玩模式（Esc 返回）", #selector(playMode)); menu.addItem(playModeItem)
        pauseItem = makeItem("暂停动画", #selector(togglePause)); menu.addItem(pauseItem)
        titleItem = makeItem("显示生日题词", #selector(toggleText)); titleItem.state = .on; menu.addItem(titleItem)
        menu.addItem(.separator())
        menu.addItem(makeItem("上一棵", #selector(previousTree)))
        menu.addItem(makeItem("下一棵", #selector(nextTree)))
        menu.addItem(makeItem("重播开场电影", #selector(replayIntro)))
        menu.addItem(makeItem("保存当前画面…", #selector(saveCurrent)))
        menu.addItem(.separator())
        menu.addItem(makeItem("关于与使用许可", #selector(about)))
        menu.addItem(makeItem("退出星雪之树", #selector(quit)))
        status.menu = menu
    }
    func makeItem(_ title:String, _ action:Selector) -> NSMenuItem {
        let item = NSMenuItem(title:title, action:action, keyEquivalent:"")
        item.target = self
        return item
    }
    func json(_ value: Any) -> String {
        guard JSONSerialization.isValidJSONObject(value), let data = try? JSONSerialization.data(withJSONObject:value), let str = String(data:data,encoding:.utf8) else { return "{}" }
        return str
    }
    @objc func openGallery() {
        if fullScreenPlayer { returnToGallery(); return }
        if let w = galleryWindow { NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps:true); w.makeKeyAndOrderFront(nil); return }
        guard let url = Bundle.main.url(forResource:"gallery",withExtension:"html") else { return }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.userContentController.add(self,name:"galleryAction")
        let script = "window.starlitPlatform='mac';window.starlitCapabilities={dynamicWallpaper:true,staticWallpaper:false};window.starlitPrefs=\(json(studioPrefs));window.starlitGalleryState=\(json(studioState));"
        config.userContentController.addUserScript(WKUserScript(source:script,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        let view=WKWebView(frame:.zero,configuration:config);view.navigationDelegate=self;galleryWeb=view
        let f=screen?.visibleFrame ?? NSRect(x:0,y:0,width:1280,height:800)
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:min(1220,f.width-60),height:min(840,f.height-50)),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        w.title="星雪收藏馆 · Vega";w.center();w.minSize=NSSize(width:760,height:550);w.contentView=view;w.delegate=self;w.isReleasedWhenClosed=false;galleryWindow=w
        NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true);w.makeKeyAndOrderFront(nil)
        view.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
    }
    func persistPrefs(_ raw:[String:Any]) {
        // JSON-backed data so optional null is represented by omission in UserDefaults.
        studioPrefs=raw.filter { !($0.value is NSNull) }
        if !qa { UserDefaults.standard.set(studioPrefs,forKey:"StudioPrefs") }
        js("window.wallpaper.applyPrefs(\(json(studioPrefs)))")
    }
    func selectRealm(_ n:Int) { js("window.wallpaper.select(\(min(23,max(0,n))))") }
    func openPlayer(index:Int, replay:Bool=false) {
        galleryWindow?.orderOut(nil);fullScreenPlayer=true
        playMode()
        // A separate normal app fullscreen-like window, above other apps while playing.
        window.level = .normal;window.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle]
        NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)
        if paused { togglePause() }
        if replay { js("window.wallpaper.replay()") } else { selectRealm(index) }
    }
    func returnToGallery() { fullScreenPlayer=false;wallpaperMode();openGallery() }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool { openGallery();return false }
    func windowWillClose(_ notification:Notification) {
        if let w=notification.object as? NSWindow,w===galleryWindow {
            galleryWeb?.configuration.userContentController.removeScriptMessageHandler(forName:"galleryAction")
            galleryWindow=nil;galleryWeb=nil;galleryReady=false;NSApp.setActivationPolicy(.accessory)
        }
    }
    func js(_ text: String, completion: ((Any?, Error?) -> Void)? = nil) {
        guard loaded else { completion?(nil, NSError(domain:"VegaWallpaper",code:1,userInfo:nil)); return }
        web.evaluateJavaScript(text, completionHandler:completion)
    }
    @objc func wallpaperMode() {
        interactive = false
        fullScreenPlayer = false
        window.ignoresMouseEvents = true
        window.level = NSWindow.Level(rawValue: desktopIconLevel - 1)
        window.resignKey()
        window.orderFrontRegardless()
        wallpaperModeItem?.state = .on
        playModeItem?.state = .off
        js("window.wallpaper.mode(true)")
        NSApp.deactivate()
    }
    @objc func playMode() {
        interactive = true
        window.ignoresMouseEvents = false
        // Below ordinary app windows, above desktop icons. Only this reversible mode intercepts desktop clicks.
        window.level = NSWindow.Level(rawValue: desktopIconLevel + 1)
        window.orderFrontRegardless()
        if !qa { NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil) }
        wallpaperModeItem?.state = .off
        playModeItem?.state = .on
        js("window.wallpaper.mode(false)")
    }
    @objc func togglePause() {
        paused.toggle(); pauseItem?.title = paused ? "继续动画" : "暂停动画"
        js("window.wallpaper.pause(\(paused))")
    }
    @objc func toggleText() { showText.toggle(); titleItem?.state = showText ? .on : .off; js("window.wallpaper.text(\(showText))") }
    @objc func previousTree() { js("window.wallpaper.previous()") }
    @objc func nextTree() { js("window.wallpaper.next()") }
    @objc func replayIntro() { playMode(); if paused { togglePause() }; js("window.wallpaper.replay()") }
    @objc func saveCurrent() { js("window.wallpaper.save()") }
    @objc func screensChanged() { if !qa, let frame = screen?.frame { window.setFrame(frame, display: true) } }
    @objc func didSleep() { userPausedBeforeSleep = paused; sleepPaused = true; if !paused { js("window.wallpaper.pause(true)") } }
    @objc func didWake() { if sleepPaused && !userPausedBeforeSleep && !paused { js("window.wallpaper.pause(false)") }; sleepPaused = false }
    @objc func about() {
        let alert = NSAlert()
        alert.messageText = "星雪之树 · Starlit Christmas"
        alert.informativeText = "设计与创意：Vega\n24 棵交互式粒子圣诞树 · 120 种礼物魔法\n个人非商用使用须保留作者署名；商用须另行取得书面授权。\n\n桌面模式不拦截鼠标；选择互动游玩模式探索礼物，Esc 返回。\n退出应用立即恢复原来的桌面壁纸。"
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true); alert.runModal()
    }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        web.configuration.userContentController.removeScriptMessageHandler(forName: "wallpaperSave")
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if webView === galleryWeb { galleryReady=true; return }
        loaded = true
        wallpaperMode()
        if !studioPrefs.isEmpty { js("window.wallpaper.applyPrefs(\(json(studioPrefs)))") }
        if studioQA { runStudioTest() } else if qa { runSelfTest() }
        else if !launchToWallpaper { openGallery() }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { if qa { print("LOAD ERROR: \(error)"); NSApp.terminate(nil) } }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "galleryAction", let d=message.body as? [String:Any], let action=d["action"] as? String {
            let index=d["index"] as? Int ?? 0
            switch action {
            case "galleryState":
                if let favorites=d["favorites"] as? [Int] { studioState["favorites"]=favorites.filter{ (0..<24).contains($0) } }
                studioState["selected"]=min(23,max(0,d["selected"] as? Int ?? index));if !qa { UserDefaults.standard.set(studioState,forKey:"StudioGalleryState") }
            case "prefs": if let prefs=d["prefs"] as? [String:Any] { persistPrefs(prefs) }
            case "play": if let prefs=d["prefs"] as? [String:Any] { persistPrefs(prefs) };openPlayer(index:index)
            case "wallpaper": if let prefs=d["prefs"] as? [String:Any] { persistPrefs(prefs) };selectRealm(index);galleryWindow?.orderOut(nil);NSApp.setActivationPolicy(.accessory);wallpaperMode()
            case "replay": if let prefs=d["prefs"] as? [String:Any] { persistPrefs(prefs) };openPlayer(index:index,replay:true)
            case "close": galleryWindow?.close()
            default: break
            }
            return
        }
        guard message.name == "wallpaperSave", let d = message.body as? [String:Any],
              let name = d["name"] as? String, let data = d["png"] as? String,
              data.hasPrefix("data:image/png;base64,"), data.count < 60_000_000,
              let png = Data(base64Encoded: String(data.dropFirst("data:image/png;base64,".count))) else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (name as NSString).lastPathComponent
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            do { try png.write(to: url, options: .atomic) } catch { NSAlert(error: error).runModal() }
        }
    }
    func runStudioTest() {
        openGallery()
        DispatchQueue.main.asyncAfter(deadline:.now()+1.4) { [weak self] in
            guard let self,let g=self.galleryWeb else { return }
            g.evaluateJavaScript("JSON.stringify({cards:document.querySelectorAll('.card').length,hero:document.getElementById('heroTitle').textContent,credit:document.body.innerText.includes('Designed by Vega'),imgs:[...document.querySelectorAll('.thumb')].filter(x=>x.complete&&x.naturalWidth>0).length})") { obj,error in
                print("GALLERY \(String(describing:obj)) ERROR \(String(describing:error))")
                let config=WKSnapshotConfiguration();config.snapshotWidth=NSNumber(value:1220)
                g.takeSnapshot(with:config) { image,err in
                    if let tiff=image?.tiffRepresentation,let im=NSBitmapImageRep(data:tiff),let png=im.representation(using:.png,properties:[:]) {try? png.write(to:URL(fileURLWithPath:"/tmp/starlit-gallery-test.png"))}
                    print("GALLERY SNAPSHOT \(String(describing:err))")
                    self.js("window.wallpaper.applyPrefs({lines:['Merry Christmas','Vega 自己的祝福','May Dreams Come True'],textColor:'#f9d8a6',textScale:1.1,showText:true,rotate:false,lowPower:true});JSON.stringify(window.wallpaper.inspect())") { obj,e in
                        print("CUSTOM \(String(describing:obj)) ERROR \(String(describing:e))");fflush(stdout);NSApp.terminate(nil)
                    }
                }
            }
        }
    }
    func runSelfTest() {
        DispatchQueue.main.asyncAfter(deadline:.now()+0.9) { [weak self] in
            guard let self else{return}
            self.js("JSON.stringify(window.wallpaper.inspect())") { obj,e in
                print("IDLE \(String(describing:obj)) ERROR \(String(describing:e)) LEVEL \(self.window.level.rawValue) CLICKTHROUGH \(self.window.ignoresMouseEvents)")
                self.playMode()
                print("PLAY LEVEL \(self.window.level.rawValue) CLICKTHROUGH \(self.window.ignoresMouseEvents)")
                // QA-only visible preview: WebKit suppresses animation for windows fully occluded by other apps.
                self.window.level = .normal
                self.window.orderFrontRegardless()
                self.js("window.wallpaper.select(4); window.wallpaper.inspect()") { _,_ in
                    DispatchQueue.main.asyncAfter(deadline:.now()+5.0) {
                        let config = WKSnapshotConfiguration()
                        config.snapshotWidth = NSNumber(value: 1200)
                        self.web.takeSnapshot(with: config) { image,error in
                            if let image, let tiff = image.tiffRepresentation, let img = NSBitmapImageRep(data:tiff),
                               let png = img.representation(using:.png,properties:[:]) {
                                try? png.write(to:URL(fileURLWithPath:"/tmp/vega-wallpaper-preview.png"))
                            }
                            self.js("JSON.stringify(window.wallpaper.inspect())") { obj,e in
                                print("PLAY \(String(describing:obj)) ERROR \(String(describing:e)) SNAPSHOT \(String(describing:error))")
                                self.wallpaperMode()
                                self.js("JSON.stringify(window.wallpaper.inspect())") { obj,e in
                                    print("RETURN \(String(describing:obj)) ERROR \(String(describing:e)) LEVEL \(self.window.level.rawValue) CLICKTHROUGH \(self.window.ignoresMouseEvents)")
                                    fflush(stdout); NSApp.terminate(nil)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
