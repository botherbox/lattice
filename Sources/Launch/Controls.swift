import AppKit
import Engine

extension Grid {
  private func button(
    _ button: NSButton, frame: NSRect, title: String, action: Selector, font: CGFloat = 14,
    symbol: String? = nil, in container: NSView? = nil
  ) {
    button.frame = frame
    button.title = title
    button.target = self
    button.action = action
    button.isBordered = false
    button.bezelStyle = .regularSquare
    button.focusRingType = .none
    button.font = .systemFont(ofSize: font, weight: .medium)
    button.contentTintColor = .white
    if let symbol {
      button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      button.imagePosition = .imageLeading
    }
    (container ?? self).addSubview(button)
  }
  func installControls() {
    button(
      folderButton, frame: heading, title: "", action: #selector(editFolder), font: 23, in: stage)
    button(settingsButton, frame: settings, title: "", action: #selector(showSettings))
    settingsButton.image = NSImage(
      systemSymbolName: "gearshape", accessibilityDescription: "设置"
    )?.withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
    settingsButton.imagePosition = .imageOnly
    settingsButton.contentTintColor = NSColor.white.withAlphaComponent(0.85)
    settingsButton.toolTip = "设置"
    settingsButton.setAccessibilityLabel("设置")
    message.frame = NSRect(
      x: safeBounds.minX, y: safeBounds.midY - 15, width: safeBounds.width, height: 30)
    message.textColor = .white
    message.font = .systemFont(ofSize: 18)
    message.alignment = .center
    addSubview(message)
  }
  func updateChromeLayout() {
    search.frame = searchFrame
    settingsButton.frame = settings
    folderPlate.frame = folderFrame
    folderButton.frame = heading
    message.frame = NSRect(
      x: safeBounds.minX, y: safeBounds.midY - 15, width: safeBounds.width, height: 30)
  }
  var settings: NSRect {
    NSRect(x: search.frame.maxX + 10, y: search.frame.midY - 15, width: 30, height: 30)
  }
  @objc func editFolder() { if let folder { rename(folder) } }
  func refreshControls() {
    folderPlate.isHidden = folder == nil
    folderButton.isHidden = folder == nil
    message.stringValue = owner.scanning ? "正在读取应用…" : "没有可显示的应用"
    message.isHidden = !list.isEmpty
    navigation.forEach { $0.removeFromSuperview() }
    navigation.removeAll()
    guard !vertical else { return }
    let step = min(19, safeBounds.width * 0.64 / CGFloat(max(1, count)))
    for i in 0..<count {
      let control = NSButton()
      let r = NSRect(
        x: safeBounds.midX + (CGFloat(i) - CGFloat(count) / 2) * step, y: safeBounds.maxY - 40,
        width: step, height: 34)
      button(
        control, frame: r, title: "●", action: #selector(selectIndex(_:)), font: 10)
      control.tag = i
      control.wantsLayer = true
      control.layer?.cornerRadius = min(r.height, r.width) * 0.44
      control.setAccessibilityLabel("第 \(i+1) 页")
      navigation.append(control)
    }
    updateIndex()
  }
  @objc func selectIndex(_ button: NSButton) {
    go(button.tag)
    window?.makeFirstResponder(search)
  }
  func updateIndex() {
    for button in navigation {
      button.alphaValue = page == button.tag ? 1 : 0.4
    }
  }
}
