import AppKit
import Carbon
import Darwin
import Engine
import SwiftUI

@MainActor struct Preferences: View {
  weak var grid: Grid?
  @State private var alphabetic: Bool
  @State private var rows: Int
  @State private var columns: Int
  @State private var shortcut: Shortcut?
  @State private var recording = false
  @State private var shortcutError: String?
  @State private var hidden: [String]
  @State private var snapshots: Snapshots
  init(grid: Grid) {
    self.grid = grid
    _alphabetic = State(initialValue: grid.alphabetic)
    _rows = State(initialValue: UserDefaults.standard.integer(forKey: "rows"))
    _columns = State(initialValue: UserDefaults.standard.integer(forKey: "cols"))
    _shortcut = State(initialValue: grid.owner.hotKey.current)
    _hidden = State(initialValue: grid.owner.layout.hidden.sorted())
    _snapshots = State(initialValue: grid.owner.snapshots)
  }
  private func refresh() {
    if let owner = grid?.owner { snapshots = owner.snapshots }
  }
  private func stopRecording() {
    if recording {
      recording = false
    }
    grid?.endShortcutRecording()
  }
  private func startRecording() {
    guard let grid else { return }
    let hotkey = grid.owner.hotKey
    stopRecording()
    shortcutError = nil
    recording = true
    grid.beginShortcutRecording { event in
      if event.keyCode == UInt16(kVK_Escape),
        Shortcut.carbonModifiers(from: event.modifierFlags) == 0
      {
        stopRecording()
        return
      }
      if Shortcut.modifierOnlyKeys.contains(event.keyCode) { return }
      guard let candidate = Shortcut.from(keyCode: event.keyCode, flags: event.modifierFlags) else {
        shortcutError = "请搭配 ⌃ / ⌥ / ⌘，或直接按功能键 F1–F20"
        return
      }
      if hotkey.bind(candidate) {
        shortcut = hotkey.current
        shortcutError = nil
        stopRecording()
      } else {
        shortcutError = "快捷键 \(candidate.display) 已被系统或其他应用占用"
      }
    }
  }
  @ViewBuilder private var plans: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("布局方案").font(.headline)
      HStack {
        Button("恢复原始布局") {
          if let original = snapshots.original { grid?.owner.adopt(original) }
        }.disabled(snapshots.original == nil)
        Button("打散全部文件夹") {
          guard let grid else { return }
          grid.dismissSettings()
          DispatchQueue.main.async { grid.confirmFlatten() }
        }
        Spacer()
      }
      Text(snapshots.original == nil ? "首次自动归类前，会自动保存原始布局。" : "原始布局是首次自动归类之前的排列。")
        .font(.caption).foregroundStyle(.secondary)
      ForEach(0..<Snapshots.limit, id: \.self) { i in
        HStack {
          if i < snapshots.records.count {
            let record = snapshots.records[i]
            VStack(alignment: .leading, spacing: 1) {
              Text(record.title).lineLimit(1)
              Text("\(record.layout.items.filter(\.isFolder).count) 个文件夹")
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("应用") { grid?.owner.adopt(record.layout) }
            Button("删除") {
              grid?.owner.deleteRecord(record.id)
              refresh()
            }
          } else {
            Text("空记录位").foregroundStyle(.tertiary)
            Spacer()
          }
        }.frame(height: 34)
      }
      Button("保存当前布局为记录") {
        grid?.owner.record("手动保存")
        refresh()
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text("Lattice").font(.title2.bold())
        Spacer()
        Button("完成") { grid?.dismissSettings() }.keyboardShortcut(.defaultAction)
      }
      Picker("布局", selection: $alphabetic) {
        Text("分页网格").tag(false)
        Text("竖向字母分组").tag(true)
      }.pickerStyle(.segmented).labelsHidden()
        .onChange(of: alphabetic) { _, new in if grid?.alphabetic != new { grid?.switchMode() } }
      HStack {
        Stepper("列数  \(columns)", value: $columns, in: 4...12)
        Spacer()
        Stepper("行数  \(rows)", value: $rows, in: 3...8)
      }
      .onChange(of: columns) { _, v in
        UserDefaults.standard.set(v, forKey: "cols")
        grid?.reload()
      }
      .onChange(of: rows) { _, v in
        UserDefaults.standard.set(v, forKey: "rows")
        grid?.reload()
      }
      Divider()
      if let hotkey = grid?.owner.hotKey {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            Text("全局快捷键")
            Spacer()
            Button {
              if recording { stopRecording() } else { startRecording() }
            } label: {
              Text(recording ? "请按下快捷键…" : (shortcut?.display ?? "未设置"))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .frame(minWidth: 112)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(recording ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08))
                )
                .overlay(
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(
                      recording ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: 1)
                )
            }.buttonStyle(.plain)
              .help(recording ? "按 Esc 取消录入" : "点击后直接按下自定义快捷键")
            Button {
              stopRecording()
              if hotkey.bind(.defaultValue) {
                shortcut = hotkey.current
                shortcutError = nil
              } else {
                shortcutError = "默认快捷键 \(Shortcut.defaultValue.display) 不可用"
              }
            } label: {
              Image(systemName: "arrow.counterclockwise")
            }.buttonStyle(.borderless)
              .disabled(shortcut == .defaultValue)
              .help("恢复默认快捷键 \(Shortcut.defaultValue.display)")
          }
          if let shortcutError {
            Text(shortcutError).font(.caption).foregroundStyle(.orange)
          } else if recording {
            Text("直接按下组合键完成设置，按 Esc 取消").font(.caption).foregroundStyle(.secondary)
          }
        }
      }
      Button("自动归类系统应用…") {
        guard let grid else { return }
        grid.dismissSettings()
        DispatchQueue.main.async { grid.organize() }
      }
      Divider()
      plans
      Divider()
      Menu("恢复隐藏的应用（\(hidden.count)）") {
        ForEach(hidden, id: \.self) { id in
          Button(grid?.title(.app(id)) ?? id) {
            grid?.owner.commit(.restore(id))
            hidden.removeAll { $0 == id }
          }
        }
      }.disabled(hidden.isEmpty)
      Divider()
      HStack {
        Text(
          "版本 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0")"
        ).foregroundStyle(.secondary)
        Spacer()
        Button("退出 Lattice") { NSApp.terminate(nil) }
      }
    }.padding(20).frame(width: 340).fixedSize(horizontal: false, vertical: true)
      .background(Color(nsColor: .windowBackgroundColor))
      .onDisappear { stopRecording() }
  }
}

extension Grid: NSPopoverDelegate {
  @objc func showSettings() {
    if preferences?.isShown == true {
      dismissSettings()
      return
    }
    guard CACurrentMediaTime() - dismissedPopoverAt >= 0.25 else { return }
    let popover = NSPopover()
    popover.behavior = .transient
    popover.delegate = self
    let host = NSHostingController(rootView: Preferences(grid: self))
    popover.contentViewController = host
    popover.contentSize = host.view.fittingSize
    preferences = popover
    popover.show(relativeTo: settingsButton.bounds, of: settingsButton, preferredEdge: .maxY)
  }
  func dismissSettings() {
    endShortcutRecording()
    closingPopoverProgrammatically = true
    preferences?.performClose(nil)
    closingPopoverProgrammatically = false
  }
  func popoverWillClose(_ notification: Notification) {
    if let p = notification.object as? NSPopover, p === preferences,
      !closingPopoverProgrammatically
    {
      dismissedPopoverAt = CACurrentMediaTime()
    }
    endShortcutRecording()
  }
  func popoverDidClose(_ notification: Notification) {
    if let p = notification.object as? NSPopover, p === preferences {
      endShortcutRecording()
      if !closingPopoverProgrammatically { dismissedPopoverAt = CACurrentMediaTime() }
      preferences = nil
      window?.makeFirstResponder(search)
    }
  }
  static func canTrash(_ url: URL) -> Bool {
    let resolved = url.resolvingSymlinksInPath().path
    if resolved.hasPrefix("/System/") { return false }
    var st = stat()
    if lstat(resolved, &st) == 0, (st.st_flags & UInt32(SF_RESTRICTED)) != 0 { return false }
    return true
  }
  func menu(_ id: String, _ p: NSPoint) {
    let isFolder = owner.layout.items.contains { $0.isFolder && $0.id == id }
    let items: [String]
    if isFolder {
      items = ["重命名", "解散"]
    } else if let url = owner.entries[id]?.url, Self.canTrash(url) {
      items = ["在访达中显示", "重命名", "隐藏", "移到废纸篓…"]
    } else {
      items = ["在访达中显示", "重命名", "隐藏"]
    }
    let menu = NSMenu()
    for name in items {
      let item = menu.addItem(withTitle: name, action: #selector(action(_:)), keyEquivalent: "")
      item.target = self
      item.representedObject = id
    }
    menu.popUp(positioning: nil, at: p, in: self)
  }
  @objc func action(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? String else { return }
    switch sender.title {
    case "隐藏": owner.commit(.hide(id))
    case "重命名": rename(id)
    case "解散":
      var previous = painted
      if let folderCell = previous[id],
        let item = owner.layout.items.first(where: { $0.id == id })
      {
        for appID in item.apps { previous[appID] = folderCell }
      }
      owner.commit(.dissolve(id))
      slideNeighbors(from: previous)
    case "在访达中显示":
      if let url = owner.entries[id]?.url {
        owner.close()
        NSWorkspace.shared.activateFileViewerSelecting([url])
      }
    case "移到废纸篓…":
      guard let url = owner.entries[id]?.url, Self.canTrash(url) else { return }
      let alert = NSAlert()
      alert.messageText = "将 \(url.lastPathComponent) 移到废纸篓？"
      alert.informativeText = url.path
      let cancel = alert.addButton(withTitle: "取消")
      cancel.keyEquivalent = "\u{1b}"
      let trash = alert.addButton(withTitle: "移到废纸篓")
      trash.hasDestructiveAction = true
      presentAlert(alert) { [weak self] response in
        guard let self, response == .alertSecondButtonReturn else { return }
        NSWorkspace.shared.recycle([url]) { [weak self] _, error in
          Task { @MainActor [weak self] in
            guard let self else { return }
            if let error {
              self.presentAlert(NSAlert(error: error))
            } else if !FileManager.default.fileExists(atPath: url.path) {
              self.owner.commit(.remove(id))
              self.owner.refresh()
            }
          }
        }
      }
    default: break
    }
  }
  func presentAlert(
    _ alert: NSAlert,
    completion: @escaping @MainActor (NSApplication.ModalResponse) -> Void = { _ in }
  ) {
    #if !CHECK
      NSApp.activate()
    #endif
    guard let window, window.isVisible else {
      completion(alert.runModal())
      return
    }
    if let existing = window.attachedSheet { window.endSheet(existing) }
    #if !CHECK
      window.makeKeyAndOrderFront(nil)
    #else
      alert.window.alphaValue = 0
    #endif
    alert.beginSheetModal(for: window) { [weak self] response in
      DispatchQueue.main.async {
        Task { @MainActor in
          completion(response)
          if let self {
            self.setOption(NSEvent.modifierFlags.contains(.option))
            if self.window?.isVisible == true, self.window?.attachedSheet == nil {
              self.window?.makeFirstResponder(self.search)
            }
          }
        }
      }
    }
  }
  func rename(_ id: String) {
    let alert = NSAlert()
    alert.messageText = "重命名显示名称"
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 26))
    field.stringValue = title(owner.layout.items.first { $0.id == id } ?? .app(id))
    alert.accessoryView = field
    alert.window.initialFirstResponder = field
    alert.addButton(withTitle: "保存")
    let cancel = alert.addButton(withTitle: "取消")
    cancel.keyEquivalent = "\u{1b}"
    presentAlert(alert) { [weak self] response in
      guard let self, response == .alertFirstButtonReturn else { return }
      self.owner.commit(.rename(id, field.stringValue))
    }
  }
}
