#if CHECK
  import AppKit
  import Carbon
  import Engine
  import SwiftUI

  @MainActor func verifyNativeGrid(_ launcher: Launcher) throws {
    // Regression: an in-progress App Store placeholder must not poison later scans.
    let staging = FileManager.default.temporaryDirectory.appendingPathComponent(
      "lattice-stage-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: staging) }
    let stagedApp = staging.appendingPathComponent("Staging.app")
    let stagedContents = stagedApp.appendingPathComponent("Contents")
    let stagedMacOS = stagedContents.appendingPathComponent("MacOS")
    try FileManager.default.createDirectory(at: stagedContents, withIntermediateDirectories: true)
    precondition(
      Entry.scan(roots: [staging.path]).isEmpty, "incomplete placeholder must be skipped")
    try FileManager.default.createDirectory(at: stagedMacOS, withIntermediateDirectories: true)
    let stagedPlist: [String: Any] = [
      "CFBundleIdentifier": "com.test.staging",
      "CFBundleExecutable": "RealBinary",
      "CFBundleName": "Staging",
    ]
    try PropertyListSerialization.data(fromPropertyList: stagedPlist, format: .xml, options: 0)
      .write(to: stagedContents.appendingPathComponent("Info.plist"))
    let binaryURL = stagedMacOS.appendingPathComponent("RealBinary")
    try Data("#!/bin/sh\n".utf8).write(to: binaryURL)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binaryURL.path)
    let rescanned = Entry.scan(roots: [staging.path])
    precondition(
      rescanned.count == 1 && rescanned[0].id == "com.test.staging",
      "completed App Store bundle must be discovered after earlier placeholder scan")

    let apps = Entry.scan()
    launcher.entries = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
    let inventory = Layout().applying(.discover(apps.map(\.id)))
    launcher.layout = inventory
    let grid = Grid(owner: launcher, screen: NSScreen.main!)
    let host = Panel(
      contentRect: grid.bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    host.alphaValue = 0
    host.ignoresMouseEvents = true
    host.level = panelLevel
    host.contentView = grid
    precondition(
      host.level.rawValue < Int(CGWindowLevelForKey(.dockWindow))
        && host.level.rawValue > NSWindow.Level.floating.rawValue,
      "panel must sit above normal/floating apps and below Dock")
    precondition(grid.search.frame.minY >= grid.safeBounds.minY)
    precondition(grid.area.maxY <= grid.safeBounds.maxY)
    launcher.panel = host
    grid.alphabetic = false
    grid.reload()
    host.orderBack(nil)
    host.display()
    // Verify centered scaling does not drift toward any corner regardless of anchorPoint.
    grid.applyCenteredScale(1.06)
    CATransaction.flush()
    host.display()
    let tl = grid.scrollView.layer!.convert(CGPoint(x: 0, y: 0), to: grid.layer!)
    let br = grid.scrollView.layer!.convert(
      CGPoint(x: grid.area.width, y: grid.area.height), to: grid.layer!)
    let mid = grid.scrollView.layer!.convert(
      CGPoint(x: grid.area.width / 2, y: grid.area.height / 2), to: grid.layer!)
    precondition(
      abs(mid.x - grid.area.midX) < 0.6 && abs(mid.y - grid.area.midY) < 0.6,
      "scale drifted: mid \(mid) vs \(grid.area)")
    precondition(
      abs((br.x - tl.x) - grid.area.width * 1.06) < 1.5
        && abs((br.y - tl.y) - grid.area.height * 1.06) < 1.5,
      "scaled span: tl=\(tl) br=\(br) area=\(grid.area) m11=\(grid.stage.layer!.transform.m11)"
    )
    grid.resetAppearance()
    CATransaction.flush()
    precondition(abs(grid.stage.layer!.transform.m11 - 1) < 0.0001)
    func update() {
      grid.layoutSubtreeIfNeeded()
      grid.collection.layoutSubtreeIfNeeded()
      host.display()
      CATransaction.flush()
    }
    func capture(_ name: String) throws {
      update()
      let c = CGContext(
        data: nil, width: Int(grid.bounds.width), height: Int(grid.bounds.height),
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      c.translateBy(x: 0, y: grid.bounds.height)
      c.scaleBy(x: 1, y: -1)
      grid.layer!.render(in: c)
      try NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: ".build/check/\(name).png"))
    }
    func validateCells() {
      update()
      let visible = grid.collection.visibleItems().compactMap { $0 as? AppCell }
      precondition(!visible.isEmpty, "No visible cells")
      for cell in visible {
        let i = grid.collection.indexPath(for: cell)!.item
        guard let model = grid.displayItems[i] else { continue }
        precondition(cell.identity == model.id && cell.caption.stringValue == grid.title(model))
        precondition(cell.images.first?.image != nil)
        let real = grid.convert(cell.view.bounds, from: cell.view)
        let expected = grid.cell(i)
        precondition(
          abs(real.midX - expected.midX) < 1.1 && abs(real.midY - expected.midY) < 1.1,
          "\(real) vs \(expected)")
        let center = NSPoint(x: real.midX, y: real.midY)
        if grid.area.contains(center) {
          precondition(grid.hit(center) == i)
          let target = grid.hitTest(grid.convert(center, to: nil))
          precondition(
            target === grid.collection,
            "wrong target \(String(describing:target)) for \(cell.identity) at \(center), area \(grid.area), clip \(grid.scrollView.contentView.bounds), frame \(grid.collection.frame), vertical \(grid.vertical) page \(grid.page)"
          )
        }
      }
    }
    try capture("native")
    validateCells()
    precondition(
      grid.settingsButton.title.isEmpty && grid.settingsButton.image != nil
        && grid.settingsButton.frame.minX > grid.search.frame.maxX
        && abs(grid.settingsButton.frame.midY - grid.search.frame.midY) < 2)
    print(apps.count, "apps", grid.collection.visibleItems().count, "visible", grid.count, "pages")
    let first = grid.list[0]
    let second = grid.list[1]
    for page in 0..<grid.count {
      grid.go(page, animated: false)
      validateCells()
      let clip = grid.scrollView.contentView.bounds
      let visible = grid.collection.visibleItems().compactMap { item -> String? in
        guard let cell = item as? AppCell,
          cell.view.frame.insetBy(dx: 0.5, dy: 0.5).intersects(clip)
        else { return nil }
        return cell.identity
      }
      let expected = Set(grid.list.dropFirst(page * grid.capacity).prefix(grid.capacity).map(\.id))
      precondition(
        Set(visible) == expected,
        "page \(page): visible=\(visible.count) expected=\(expected.count) extra=\(Set(visible).subtracting(expected)) missing=\(expected.subtracting(Set(visible))) clip=\(grid.scrollView.contentView.bounds)"
      )
      if page == 1 { try capture("page2") }
    }
    grid.go(0, animated: false)
    validateCells()
    grid.dragged = first
    grid.updateDrag(NSPoint(x: grid.box(1).midX, y: grid.box(1).midY))
    precondition(grid.drop == .create(1))
    grid.updateDrag(NSPoint(x: grid.box(1).maxX, y: grid.box(1).midY))
    precondition(grid.drop == .insert(2))
    update()
    precondition(grid.displayItems[0]?.id == second.id && grid.displayItems[1] == nil)
    grid.finish(first)
    precondition(grid.list[1].id == first.id)
    grid.dragged = first
    grid.updateDrag(NSPoint(x: grid.box(0).midX, y: grid.box(0).midY))
    grid.finish(first)
    precondition(grid.list[0].isFolder)
    update()
    let center = grid.convert(NSPoint(x: grid.box(0).midX, y: grid.box(0).midY), to: nil)
    for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
      let e = NSEvent.mouseEvent(
        with: type, location: center, modifierFlags: [], timestamp: 0,
        windowNumber: host.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
      if type == .leftMouseDown {
        grid.collection.mouseDown(with: e)
      } else {
        grid.collection.mouseUp(with: e)
      }
    }
    precondition(grid.list.count == 2)
    // Verify folder morph maps folderPlate exactly onto the clicked icon rect (all 4 corners & center).
    let originRect = grid.folderOriginRect!
    grid.applyFolderPose(progress: 0, from: originRect, opening: true)
    CATransaction.flush()
    host.display()
    let mappedCenter = grid.folderPlate.layer!.convert(
      CGPoint(x: grid.folderFrame.width / 2, y: grid.folderFrame.height / 2), to: grid.layer!)
    let mappedTL = grid.folderPlate.layer!.convert(CGPoint(x: 0, y: 0), to: grid.layer!)
    let mappedBR = grid.folderPlate.layer!.convert(
      CGPoint(x: grid.folderFrame.width, y: grid.folderFrame.height), to: grid.layer!)
    precondition(
      abs(mappedCenter.x - originRect.midX) < 1.0 && abs(mappedCenter.y - originRect.midY) < 1.0
        && abs(abs(mappedBR.x - mappedTL.x) - originRect.width) < 1.0
        && abs(abs(mappedBR.y - mappedTL.y) - originRect.height) < 1.0,
      "folder morph origin mismatch: center=\(mappedCenter) vs \(originRect)")
    // Verify mid-flight pose also captures cleanly with backdrop.
    grid.applyFolderPose(progress: 0.35, from: originRect, opening: true)
    try capture("folder-morph")
    grid.resetAppearance()
    // Verify closing a folder hides folderPlate while stage opacity is still 0 (no 1-frame flash).
    var sawHiddenAtZeroOpacity = false
    grid.folderProgress = 1
    grid.collapseFolder(to: originRect) {
      precondition(grid.stage.layer?.opacity == 0 || !grid.motion.enabled)
      grid.folder = nil
      grid.folderOriginRect = nil
      grid.page = grid.rootPage
      grid.reload()
      sawHiddenAtZeroOpacity = grid.folderPlate.isHidden
      grid.settleRootAfterFolder()
    }
    if grid.motion.enabled {
      RunLoop.main.run(until: Date().addingTimeInterval(0.34))
    }
    precondition(sawHiddenAtZeroOpacity && grid.folder == nil && grid.folderPlate.isHidden)
    grid.resetAppearance()
    // Re-open folder for capture and drag-out test.
    grid.openItem(grid.list[0])
    precondition(grid.list.count == 2)
    grid.resetAppearance()
    try capture("folder")
    // Verify edge-corner folders (top-right, bottom-left, bottom-right) map accurately at p=0.
    for edgeOrigin in [
      NSRect(x: grid.safeBounds.maxX - 180, y: grid.safeBounds.minY + 90, width: 70, height: 70),
      NSRect(x: grid.safeBounds.minX + 110, y: grid.safeBounds.maxY - 160, width: 70, height: 70),
      NSRect(x: grid.safeBounds.maxX - 180, y: grid.safeBounds.maxY - 160, width: 70, height: 70),
    ] {
      grid.applyFolderPose(progress: 0, from: edgeOrigin, opening: true)
      CATransaction.flush()
      host.display()
      let mid = grid.folderPlate.layer!.convert(
        CGPoint(x: grid.folderFrame.width / 2, y: grid.folderFrame.height / 2), to: grid.layer!)
      precondition(
        abs(mid.x - edgeOrigin.midX) < 1.0 && abs(mid.y - edgeOrigin.midY) < 1.0,
        "edge folder anchor mismatch: \(mid) vs \(edgeOrigin)")
    }
    grid.resetAppearance()
    validateCells()
    grid.dragged = first
    grid.updateDrag(NSPoint(x: 80, y: 80))
    precondition(grid.folder == nil && grid.drop == .insert(0))
    grid.finish(first)
    precondition(launcher.layout == inventory)
    launcher.commit(.merge(first.id, into: second.id, name: "测试"))
    grid.search.stringValue = first.id
    grid.reload()
    precondition(grid.list.first?.id == first.id)
    validateCells()
    grid.search.stringValue = ""
    grid.alphabetic = true
    grid.reload()
    precondition(grid.area.maxY <= grid.safeBounds.maxY)
    try capture("letters")
    validateCells()
    precondition(
      grid.list.count == apps.count && grid.headers.count > 1 && grid.scrollLimit > 0
        && grid.navigation.isEmpty)
    for y: CGFloat in [0.25, 7.125, 64.8, 142.625, 301.2, 1000, 2100, 160.45, 0] {
      grid.scroll(to: y)
      validateCells()
    }
    grid.scroll(to: grid.scrollLimit)
    validateCells()
    try capture("bottom")
    let end = grid.box(grid.list.count - 1)
    precondition(grid.hit(NSPoint(x: end.midX, y: end.midY)) == grid.list.count - 1)
    grid.alphabetic = false
    grid.reload()
    precondition(grid.list[0].isFolder)
    launcher.layout = inventory.applying(.organizeSystem(grid.categories()))
    grid.reload()
    try capture("groups")
    validateCells()
    // Option multi-select & batch drag verification (all 4 rules).
    let groupedBase = launcher.layout
    let leadingFolder = grid.list[0]
    precondition(leadingFolder.isFolder)
    let appIndices = grid.list.indices.filter { !grid.list[$0].isFolder && $0 < grid.capacity }
    let aIdx = appIndices[0]
    let bIdx = appIndices[1]
    let cIdx = appIndices[2]
    let dIdx = appIndices[3]
    let aItem = grid.list[aIdx]
    let bItem = grid.list[bIdx]
    let cItem = grid.list[cIdx]
    let dItem = grid.list[dIdx]
    grid.setOption(true)
    update()
    let visibleCells = grid.collection.visibleItems().compactMap { $0 as? AppCell }
    precondition(visibleCells.first { $0.identity == leadingFolder.id }?.badgeVisible == false)
    let aCell = visibleCells.first { $0.identity == aItem.id }!
    precondition(aCell.badgeVisible && !aCell.isChecked)
    if grid.motion.enabled { precondition(aCell.isJiggling) }
    // Toggle check on & off.
    grid.toggleSelection(aItem.id)
    precondition(aCell.isChecked)
    grid.toggleSelection(aItem.id)
    precondition(!aCell.isChecked)
    // Check cItem and aItem (out of order), then drag unselected bItem -> auto-selects bItem -> batch [a, b, c].
    grid.toggleSelection(cItem.id)
    grid.toggleSelection(aItem.id)
    try capture("jiggle")
    grid.beginDrag(bItem)
    precondition(grid.dragBatch == [aItem.id, bItem.id, cItem.id])
    // Rule 3.1: Drop onto leading folder -> all 3 move into folder.
    grid.updateDrag(NSPoint(x: grid.box(0).midX, y: grid.box(0).midY))
    precondition(grid.drop == .join(0))
    try capture("batch-drag")
    grid.finish(bItem)
    precondition(grid.selectedIDs.isEmpty)
    precondition(grid.list[0].apps.suffix(3) == [aItem.id, bItem.id, cItem.id])
    // Rule 3.2a: Drop batch onto unselected app dItem -> creates new folder at dItem's spot.
    launcher.layout = groupedBase
    grid.reload()
    grid.setOption(true)
    grid.toggleSelection(aItem.id)
    grid.beginDrag(bItem)
    grid.updateDrag(NSPoint(x: grid.box(dIdx).midX, y: grid.box(dIdx).midY))
    precondition(grid.drop == .create(dIdx))
    grid.finish(bItem)
    let createdUnselected = grid.list.first { $0.apps == [dItem.id, aItem.id, bItem.id] }
    precondition(createdUnselected?.isFolder == true)
    // Rule 3.2b: Drop batch onto already-selected app bItem -> creates new folder at bItem's spot.
    launcher.layout = groupedBase
    grid.reload()
    grid.setOption(true)
    grid.toggleSelection(aItem.id)
    grid.toggleSelection(bItem.id)
    grid.beginDrag(cItem)
    grid.updateDrag(NSPoint(x: grid.box(bIdx).midX, y: grid.box(bIdx).midY))
    precondition(grid.drop == .create(bIdx))
    grid.finish(cItem)
    let createdSelected = grid.list.first { $0.apps == [bItem.id, aItem.id, cItem.id] }
    precondition(createdSelected?.isFolder == true)
    // Rule 3.3: Drop before page-0 row-0 col-0 (before leading folder) -> inserted at very front in prior order.
    launcher.layout = groupedBase
    grid.reload()
    grid.setOption(true)
    grid.toggleSelection(cItem.id)
    grid.toggleSelection(aItem.id)
    grid.beginDrag(bItem)
    grid.updateDrag(NSPoint(x: grid.box(0).minX - 6, y: grid.box(0).midY))
    precondition(grid.drop == .insert(0))
    grid.finish(bItem)
    precondition(Array(grid.list.prefix(3).map(\.id)) == [aItem.id, bItem.id, cItem.id])
    precondition(grid.list[3].id == leadingFolder.id)
    // Rule 3.4: Drop after current page's last row & last col -> appended to very end of all items (including folders).
    let lastIdx = inventory.items.count - 1
    let tailFolderLayout = inventory.applying(
      .merge(inventory.items[lastIdx].id, into: inventory.items[lastIdx - 1].id, name: "尾夹"))
    let tailFolderID = tailFolderLayout.items.last!.id
    launcher.layout = tailFolderLayout
    grid.page = 0
    grid.reload()
    let p0 = grid.list[1]
    let p1 = grid.list[4]
    let p2 = grid.list[2]
    grid.setOption(true)
    grid.toggleSelection(p1.id)
    grid.toggleSelection(p0.id)
    grid.beginDrag(p2)
    let lastSlot = grid.capacity - 1
    grid.updateDrag(NSPoint(x: grid.box(lastSlot).maxX + 6, y: grid.box(lastSlot).midY))
    precondition(grid.drop == .insert(grid.capacity))
    grid.finish(p2)
    precondition(Array(launcher.layout.items.suffix(3).map(\.id)) == [p0.id, p2.id, p1.id])
    precondition(launcher.layout.items[launcher.layout.items.count - 4].id == tailFolderID)
    grid.clearSelection()
    launcher.layout = groupedBase
    grid.reload()
    // Snapshots: grouping stores the original and a record; both can be restored.
    launcher.layout = inventory
    launcher.snapshots = Snapshots()
    launcher.applyOrganization(grid.categories())
    let grouped = launcher.layout
    precondition(launcher.snapshots.original == inventory)
    precondition(launcher.snapshots.records.count == 1 && grid.list[0].isFolder)
    precondition(launcher.store.loadSnapshots() == launcher.snapshots)
    launcher.adopt(launcher.snapshots.original!)
    precondition(launcher.layout.items == inventory.items && !grid.list.contains { $0.isFolder })
    precondition(grid.count > 1)  // pagination visible again
    launcher.adopt(launcher.snapshots.records[0].layout)
    precondition(launcher.layout.items == grouped.items && grid.list[0].isFolder)
    // Verify single-folder right-click dissolve expands its apps in place without flattening other folders.
    let dissolveTarget = grid.list[0]
    let dissolveApps = dissolveTarget.apps
    let nextItemID = grid.list[1].id
    let dissolveMenuItem = NSMenuItem(title: "解散", action: nil, keyEquivalent: "")
    dissolveMenuItem.representedObject = dissolveTarget.id
    grid.action(dissolveMenuItem)
    precondition(Array(grid.list.prefix(dissolveApps.count).map(\.id)) == dissolveApps)
    precondition(grid.list[dissolveApps.count].id == nextItemID)
    precondition(grid.list.contains { $0.isFolder })
    launcher.adopt(launcher.snapshots.records[0].layout)
    launcher.flattenFolders()
    precondition(
      !launcher.layout.items.contains { $0.isFolder }
        && Set(launcher.layout.items.flatMap(\.apps)) == Set(inventory.items.flatMap(\.apps)))
    for i in 0..<4 {
      launcher.commit(.move(grid.list[i].id, before: nil))
      launcher.record("手动保存")
    }
    precondition(launcher.snapshots.records.count == Snapshots.limit)
    precondition(launcher.snapshots.original == inventory)
    launcher.commit(.organizeSystem(grid.categories()))
    grid.reload()
    // Verify re-running organize attaches a sheet at or above the .popUpMenu panel level.
    grid.organize()
    let sheet = host.attachedSheet
    precondition(sheet != nil, "expected alert sheet on fullscreen panel")
    precondition(
      sheet!.level.rawValue >= host.level.rawValue,
      "sheet level \(sheet!.level.rawValue) < panel level \(host.level.rawValue)")
    host.endSheet(sheet!)
    let preferences = NSHostingController(rootView: Preferences(grid: grid))
    precondition(preferences.view.fittingSize.width > 300)
    let settings = preferences.view
    settings.frame = NSRect(origin: NSPoint(x: 40, y: 60), size: settings.fittingSize)
    grid.addSubview(settings)
    settings.layoutSubtreeIfNeeded()
    update()
    try capture("settings")
    settings.removeFromSuperview()
    // Clicking outside a transient settings popover must dismiss only the popover, not the launcher.
    grid.dismissedPopoverAt = CACurrentMediaTime()
    let blank = grid.convert(NSPoint(x: 20, y: 20), to: nil)
    for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
      let e = NSEvent.mouseEvent(
        with: type, location: blank, modifierFlags: [], timestamp: 0,
        windowNumber: host.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
      if type == .leftMouseDown { grid.mouseDown(with: e) } else { grid.mouseUp(with: e) }
    }
    precondition(!launcher.closing, "clicking outside settings popover must not close launcher")
    grid.dismissedPopoverAt = 0
    // Verify Dock icon reopen toggles close when already visible.
    launcher.launchedAt = 0
    _ = launcher.applicationShouldHandleReopen(NSApp, hasVisibleWindows: true)
    precondition(launcher.closing, "clicking Dock icon while open must close launcher")
    // Verify wallpaper cache survives panel teardown so reopening after idle renders immediately without a dark flash.
    if let mainScreen = NSScreen.main, NSWorkspace.shared.desktopImageURL(for: mainScreen) != nil {
      let deadline = Date().addingTimeInterval(1.0)
      while launcher.wallpaperCache == nil && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
      precondition(launcher.wallpaperCache != nil, "wallpaper cache should populate")
      let recreated = Grid(owner: launcher, screen: mainScreen)
      precondition(
        recreated.wallpaperLayer.contents != nil && recreated.wallpaperLayer.opacity > 0.5,
        "recreated Grid must synchronously restore cached wallpaper")
    }
    // Verify SIP / System applications are excluded from "移到废纸篓…" while user apps are allowed.
    if FileManager.default.fileExists(atPath: "/System/Applications/News.app") {
      precondition(!Grid.canTrash(URL(fileURLWithPath: "/System/Applications/News.app")))
    }
    if FileManager.default.fileExists(atPath: "/Applications/Safari.app") {
      precondition(!Grid.canTrash(URL(fileURLWithPath: "/Applications/Safari.app")))
      precondition(launcher.entries["com.apple.Safari"] != nil, "Safari should be discovered")
    }
    precondition(
      launcher.entries["com.apple.campo"] == nil,
      "feature-flagged hidden Siri AI must not duplicate Siri")
    precondition(
      launcher.entries.values.filter { $0.title == "Siri" }.count <= 1,
      "Siri must not appear twice")
    if Locale.current.region?.identifier.uppercased() == "CN" {
      precondition(launcher.entries["com.apple.news"] == nil, "News must be filtered in CN region")
    }
    precondition(Grid.canTrash(stagedApp))
    // Verify default shortcut is Control+Option+L and custom shortcuts parse/validate cleanly.
    precondition(Shortcut.defaultValue.display == "⌃⌥L")
    precondition(Shortcut.from(keyCode: UInt16(kVK_ANSI_A), flags: []) == nil)
    precondition(Shortcut.from(keyCode: UInt16(kVK_ANSI_A), flags: [.shift]) == nil)
    precondition(
      Shortcut.from(keyCode: UInt16(kVK_ANSI_K), flags: [.command, .option])?.display == "⌥⌘K")
    precondition(Shortcut.from(keyCode: UInt16(kVK_F4), flags: [])?.display == "F4")
    launcher.hotKey.start()
    precondition(launcher.hotKey.current != nil)
    // Verify shortcut recording monitor cleans up and resumes global hotkey when popover closes.
    grid.beginShortcutRecording { _ in }
    precondition(grid.shortcutMonitor != nil && launcher.hotKey.ref == nil)
    grid.dismissSettings()
    precondition(grid.shortcutMonitor == nil && launcher.hotKey.ref != nil)
    // Verify Motion.stopAll and Motion.cancel invalidate CADisplayLink immediately.
    grid.motion.stopAll()
    precondition(!grid.motion.isRunning)
    grid.motion.run(.page, in: grid, duration: 1.0) { _ in }
    grid.motion.cancel(.page)
    precondition(!grid.motion.isRunning)
    // Verify rename invalidates search key cache immediately.
    let renameID = first.id
    launcher.commit(.rename(renameID, "星辰独有测试名"))
    grid.search.stringValue = "星辰独有测试名"
    grid.reload()
    precondition(grid.list.first?.id == renameID)
    grid.search.stringValue = ""
    launcher.commit(.rename(renameID, ""))
    print(
      "Native cells, page, drag, folder, search, vertical scrolling, index and settings verified")
  }
#endif
