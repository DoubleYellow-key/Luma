import AppKit

final class Delegate:NSObject, NSApplicationDelegate, NSWindowDelegate {
    private(set) var window:NSWindow!
    private(set) var viewer:Viewer!
    private var pending:[URL] = []
    func applicationDidFinishLaunching(_ notification:Notification) {
        let rect = NSRect(x:0,y:0,width:1080,height:740)
        window = NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title = "Luma"
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.minSize = CGSize(width:660,height:460)
        window.collectionBehavior = [.fullScreenPrimary]
        window.appearance = NSAppearance(named:.darkAqua)
        window.backgroundColor = color(0x18191d)
        viewer = Viewer(frame:rect)
        viewer.quickPreview = CommandLine.arguments.contains("--cove-preview")
        window.contentView = viewer
        window.center()
        window.setFrameAutosaveName(viewer.quickPreview ? "LumaQuickPreview" : "LumaMain")
        menu()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(viewer)
        NSApp.activate(ignoringOtherApps:true)
        if !pending.isEmpty { viewer.open(pending); pending = [] }
    }
    func application(_ sender:NSApplication,open urls:[URL]) {
        guard viewer != nil else { pending = urls; return }
        window.makeKeyAndOrderFront(nil)
        viewer.open(urls)
    }
    func applicationDidBecomeActive(_ notification:Notification) { viewer?.reloadMarks() }
    func windowShouldClose(_ sender:NSWindow) -> Bool {
        if viewer.exportStatus != nil { NSSound.beep(); return false }
        return true
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        if viewer?.exportStatus != nil { NSSound.beep(); return .terminateCancel }
        return .terminateNow
    }
    func windowWillClose(_ notification:Notification) {
        viewer.player.clear()
        if viewer.quickPreview {
            NSRunningApplication.runningApplications(withBundleIdentifier:"local.sky.cove").first?.activate()
        }
    }
    func windowDidEnterFullScreen(_ notification:Notification) { viewer.setImmersive(true) }
    func windowDidExitFullScreen(_ notification:Notification) { viewer.setImmersive(false) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    private func menu() {
        let bar = NSMenu()
        func section(_ name:String) -> NSMenu {
            let item = bar.addItem(withTitle:name,action:nil,keyEquivalent:"")
            let m = NSMenu(title:name)
            item.submenu = m
            return m
        }
        let app = section("Luma")
        app.addItem(withTitle:tr("关于 Luma","About Luma"),action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:tr("隐藏 Luma","Hide Luma"),action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:tr("退出 Luma","Quit Luma"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = section(tr("文件","File"))
        file.addItem(withTitle:tr("打开图片或文件夹…","Open Image or Folder…"),action:#selector(pick),keyEquivalent:"o").target = self
        file.addItem(withTitle:tr("在文件管理器中显示","Reveal in File Manager"),action:#selector(reveal),keyEquivalent:"r").target = self
        file.addItem(.separator())
        file.addItem(withTitle:tr("关闭窗口","Close Window"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let view = section(tr("显示","View"))
        let commands:[(String,String)] = [
            (tr("上一张","Previous"),String(UnicodeScalar(NSLeftArrowFunctionKey)!)),
            (tr("下一张","Next"),String(UnicodeScalar(NSRightArrowFunctionKey)!)),
            (tr("适应窗口","Fit to Window"),"0"),(tr("实际像素","Actual Pixels"),"1"),
            (tr("放大","Zoom In"),"="),(tr("缩小","Zoom Out"),"-"),
            (tr("顺时针旋转","Rotate Right"),"r")
        ]
        for (i,entry) in commands.enumerated() {
            if i==2 || i==6 { view.addItem(.separator()) }
            let item = view.addItem(withTitle:entry.0,action:#selector(change(_:)),keyEquivalent:entry.1)
            item.tag = i
            item.target = self
            item.keyEquivalentModifierMask = i<2 || i==6 ? [] : [.command]
        }
        view.addItem(.separator())
        for (i,cmd) in [(tr("图片信息","Image Info"),"i"), (tr("沉浸模式","Immersive Mode"),"h"),
                        (tr("排序…","Sort…"),"s"), (tr("播放或暂停 GIF","Play or Pause GIF"),"k"),
                        (tr("上一帧","Previous Frame"),","),(tr("下一帧","Next Frame"),".")].enumerated() {
            if i == 3 { view.addItem(.separator()) }
            let item = view.addItem(withTitle:cmd.0,action:#selector(change(_:)),keyEquivalent:cmd.1)
            item.target = self
            item.tag = 7+i
            item.keyEquivalentModifierMask = []
        }
        view.addItem(.separator())
        view.addItem(withTitle:tr("切换全屏","Toggle Full Screen"),action:#selector(NSWindow.toggleFullScreen(_:)),keyEquivalent:"f").keyEquivalentModifierMask = [.command,.control]
        let review = section(tr("选片","Review"))
        let actions:[(String,String,NSEvent.ModifierFlags)] = [
            (tr("切换选片模式","Toggle Review Mode"),"b",[]),
            (tr("筛选照片…","Filter Photos…"),"l",[.command]),
            (tr("双图对比","Compare Photos"),"c",[]),
            (tr("保留","Pick"),"p",[]),(tr("淘汰","Reject"),"x",[]),(tr("取消标记","Unflag"),"u",[]),
            (tr("撤销上次标记或评分","Undo Last Flag or Rating"),"z",[.command]),
            (tr("导出保留的照片","Export Picks"),"e",[.command,.shift]),
            (tr("导出保留的照片到…","Export Picks To…"),"e",[.command,.option,.shift])
        ]
        for (i,cmd) in actions.enumerated() {
            if i==3 || i==7 { review.addItem(.separator()) }
            let item = review.addItem(withTitle:cmd.0,action:#selector(reviewAction(_:)),keyEquivalent:cmd.1)
            item.tag = i
            item.target = self
            item.keyEquivalentModifierMask = cmd.2
        }
        let win = section(tr("窗口","Window"))
        win.addItem(withTitle:tr("最小化","Minimize"),action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        win.addItem(withTitle:tr("缩放","Zoom"),action:#selector(NSWindow.performZoom(_:)),keyEquivalent:"")
        NSApp.windowsMenu = win
        NSApp.mainMenu = bar
    }
    @objc private func change(_ sender:NSMenuItem) {
        switch sender.tag {
        case 0: viewer.step(-1)
        case 1: viewer.step(1)
        case 2: viewer.resetSize()
        case 3: viewer.resetSize(actual:true)
        case 4: viewer.zoom(1.25)
        case 5: viewer.zoom(0.8)
        case 6: viewer.rotate()
        case 7: viewer.toggleInfo()
        case 8: viewer.toggleImmersive()
        case 9: viewer.showSorting()
        case 10: viewer.revealTools(); viewer.player.toggle()
        case 11: viewer.revealTools(); viewer.player.step(-1)
        case 12: viewer.revealTools(); viewer.player.step(1)
        default: break
        }
    }
    @objc private func reviewAction(_ sender:NSMenuItem) {
        guard viewer.album.current != nil else { return }
        switch sender.tag {
        case 0: viewer.toggleReview()
        case 1: viewer.filterMenu()
        case 2: viewer.compare()
        case 3: viewer.flag(.pick)
        case 4: viewer.flag(.reject)
        case 5: viewer.flag(.none)
        case 6: viewer.undoMark()
        case 7,8: viewer.exportPicks(chooseLocation:sender.tag==8)
        default: break
        }
    }
    @objc private func pick() { viewer.choose() }
    @objc private func reveal() {
        if let url = viewer.markTarget {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
