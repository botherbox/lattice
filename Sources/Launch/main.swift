import AppKit
import Engine

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}
let panelLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
@MainActor final class Launcher: NSObject, NSApplicationDelegate {
  let hotKey = HotKey()
  #if CHECK || PROFILE
    let store = Store(
      URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
        ".build/check/test-layout"))
  #else
    let store = Store(URL.applicationSupportDirectory.appendingPathComponent("Lattice"))
  #endif
  var layout = Layout(), entries = [String: Entry](), panel: Panel?, watcher: Watcher?
  var wallpaperCache: (url: URL, image: CGImage)?
  var snapshots = Snapshots()
  var generation = 0, scanning = false, pending = false
  var launchedAt: CFTimeInterval = 0
  weak var lastExternalApp: NSRunningApplication?
  var grid: Grid? { panel?.contentView as? Grid }
  func applicationDidFinishLaunching(_ notification: Notification) {
    launchedAt = CACurrentMediaTime()
    ProcessInfo.processInfo.disableAutomaticTermination("Keep Lattice hotkey active")
    do { layout = try store.load() } catch {
      NSAlert(error: error).runModal()
      NSApp.terminate(nil)
      return
    }
    snapshots = store.loadSnapshots()
    hotKey.start()
    watcher = Watcher()
    for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(refresh), name: name, object: nil)
    }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(appActivated(_:)),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    refresh()
    show()
  }
  @objc func appActivated(_ notification: Notification) {
    guard
      let active = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
        as? NSRunningApplication,
      active.processIdentifier != ProcessInfo.processInfo.processIdentifier
    else { return }
    lastExternalApp = active
    guard panel?.isVisible == true, !closing, panel?.attachedSheet == nil else { return }
    close(restorePrevious: false)
  }
  func updatePresentation(folderOpen: Bool) {
    #if !CHECK && !PROFILE
      guard panel?.isVisible == true, !closing else {
        NSApp.presentationOptions = []
        return
      }
      NSApp.presentationOptions = folderOpen ? [.autoHideMenuBar, .hideDock] : [.autoHideMenuBar]
    #endif
  }
  @objc func refresh() {
    if scanning {
      pending = true
      return
    }
    scanning = true
    Task {
      let apps = await Task.detached(priority: .userInitiated) { Entry.scan() }.value
      let nextEntries = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
      let ids = apps.map(\.id)
      let changed = nextEntries != entries || layout.applying(.discover(ids)) != layout
      scanning = false
      if changed || entries.isEmpty {
        entries = nextEntries
        grid?.icons.cache.removeAllObjects()
        commit(.discover(ids))
      }
      if pending {
        pending = false
        refresh()
      }
    }
  }
  func commit(_ change: Change) {
    let next = layout.applying(change)
    if layout != next {
      do {
        try store.save(next)
        layout = next
      } catch { presentError(error) }
    }
    grid?.keys.removeAll()
    grid?.reload()
  }
  func stamp(_ prefix: String) -> String {
    "\(prefix) · \(Date().formatted(.dateTime.month(.twoDigits).day(.twoDigits).hour().minute()))"
  }
  func saveSnapshots() {
    do { try store.saveSnapshots(snapshots) } catch { presentError(error) }
  }
  func record(_ prefix: String) {
    snapshots = snapshots.adding(.init(title: stamp(prefix), layout: layout))
    saveSnapshots()
  }
  func deleteRecord(_ id: UUID) {
    snapshots = snapshots.removing(id)
    saveSnapshots()
  }
  // The first grouping keeps the arrangement it started from as the original.
  func applyOrganization(_ categories: [String: String]) {
    snapshots = snapshots.capturingOriginal(layout)
    commit(.organizeSystem(categories))
    record("系统归类")
  }
  func adopt(_ snapshot: Layout) {
    grid?.folder = nil
    grid?.page = 0
    commit(.adopt(snapshot))
  }
  func flattenFolders() {
    grid?.folder = nil
    grid?.page = 0
    commit(.flatten)
  }
  func presentError(_ error: Error) {
    if let grid, panel?.isVisible == true {
      grid.presentAlert(NSAlert(error: error))
    } else {
      NSApp.activate()
      NSAlert(error: error).runModal()
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    guard CACurrentMediaTime() - launchedAt > 0.35 else { return false }
    toggle()
    return false
  }
  var closing = false
  @objc func toggle() { if panel?.isVisible == true && !closing { close() } else { show() } }
  func show() {
    guard
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    if let front = NSWorkspace.shared.frontmostApplication,
      front.processIdentifier != ProcessInfo.processInfo.processIdentifier
    {
      lastExternalApp = front
    }
    generation += 1
    closing = false
    if panel?.frame != screen.frame {
      panel?.orderOut(nil)
      let p = Panel(
        contentRect: screen.frame, styleMask: [.borderless],
        backing: .buffered, defer: false, screen: screen)
      p.isOpaque = false
      p.backgroundColor = .clear
      p.hasShadow = false
      p.level = panelLevel
      p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
      p.hidesOnDeactivate = false
      p.isReleasedWhenClosed = false
      p.setFrame(screen.frame, display: false)
      panel = p
      p.contentView = Grid(owner: self, screen: screen)
    } else {
      grid?.updateSafeBounds(for: screen)
    }
    grid?.resetDrag()
    grid?.clearSelection()
    grid?.closingFolder = false
    grid?.search.stringValue = ""
    grid?.folder = nil
    grid?.folderOriginRect = nil
    grid?.page = 0
    grid?.reload()
    panel?.ignoresMouseEvents = false
    if panel?.isVisible != true {
      panel?.alphaValue = 0
      grid?.prepareAppear()
      panel?.layoutIfNeeded()
      panel?.displayIfNeeded()
      CATransaction.flush()
    }
    #if !CHECK && !PROFILE
      NSApp.activate()
    #endif
    panel?.makeKeyAndOrderFront(nil)
    updatePresentation(folderOpen: false)
    grid?.appear(true)
    panel?.makeFirstResponder(grid?.search)
    refresh()
  }
  func close(restorePrevious: Bool = true) {
    guard !closing else { return }
    grid?.clearSelection()
    grid?.preferences?.close()
    if let sheet = panel?.attachedSheet { panel?.endSheet(sheet) }
    closing = true
    grid?.closingFolder = false
    #if !CHECK && !PROFILE
      NSApp.presentationOptions = []
    #endif
    panel?.ignoresMouseEvents = true
    generation += 1
    let token = generation
    grid?.appear(false) { [weak self] in
      guard let self, self.generation == token else { return }
      self.panel?.orderOut(nil)
      self.grid?.resetAppearance()
      self.closing = false
      #if !CHECK && !PROFILE
        if restorePrevious { self.lastExternalApp?.activate() }
      #endif
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
      if self?.generation == token {
        self?.panel?.contentView = nil
        self?.panel = nil
      }
    }
  }
  func launch(_ id: String) {
    guard let entry = entries[id] else { return }
    close(restorePrevious: false)
    NSWorkspace.shared.openApplication(at: entry.url, configuration: .init()) { _, error in
      if let error { Task { @MainActor in self.presentError(error) } }
    }
  }
}
let app = NSApplication.shared
let launcher = Launcher()
#if PROFILE
  func measure(_ label: String) {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / 4)
    let result = withUnsafeMutablePointer(to: &info) { p in
      p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    precondition(result == KERN_SUCCESS)
    print(label, Double(info.phys_footprint) / 1_048_576, "MiB")
  }
  app.setActivationPolicy(.accessory)
  app.finishLaunching()
  launcher.hotKey.start()
  print("Hotkey", launcher.hotKey.current?.display ?? "nil")
  launcher.watcher = Watcher()
  autoreleasepool {
    let apps = Entry.scan()
    launcher.entries = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
    launcher.layout = Layout().applying(.discover(apps.map(\.id)))
    let screen = NSScreen.main!
    let p = Panel(
      contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    p.alphaValue = 0
    p.ignoresMouseEvents = true
    launcher.panel = p
    p.contentView = Grid(owner: launcher, screen: screen)
    launcher.grid?.alphabetic = false
    launcher.grid?.reload()
    p.orderBack(nil)
    p.display()
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
    measure("Open")
    launcher.grid?.go(1)
    launcher.panel?.display()
    if let grid = launcher.grid, grid.motion.enabled, grid.count > 1 {
      precondition(grid.page == 1 && grid.offset > 0)
    }
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
    precondition(launcher.grid?.offset == 0)
    launcher.grid?.go(2)
    launcher.panel?.display()
    launcher.grid?.search.stringValue = "a"
    launcher.grid?.reload()
    launcher.panel?.display()
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
    measure("Search")
    launcher.grid?.search.stringValue = ""
    launcher.grid?.alphabetic = true
    launcher.grid?.reload()
    launcher.panel?.display()
    launcher.grid?.scroll(to: 1400)
    launcher.panel?.display()
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
    measure("Letters")
    launcher.close()
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
    precondition(launcher.panel == nil)
    measure("Closed")
    exit(0)
  }
  app.run()
#elseif CHECK
  try verifyNativeGrid(launcher)
#else
  app.delegate = launcher
  app.setActivationPolicy(.regular)
  app.run()
#endif
