import AppKit
import Carbon

struct Shortcut: Equatable, Sendable {
  let keyCode: UInt32
  let modifiers: UInt32
  static let defaultValue = Shortcut(
    keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(controlKey | optionKey))
  static let functionKeys: Set<UInt32> = [
    UInt32(kVK_F1), UInt32(kVK_F2), UInt32(kVK_F3), UInt32(kVK_F4), UInt32(kVK_F5),
    UInt32(kVK_F6), UInt32(kVK_F7), UInt32(kVK_F8), UInt32(kVK_F9), UInt32(kVK_F10),
    UInt32(kVK_F11), UInt32(kVK_F12), UInt32(kVK_F13), UInt32(kVK_F14), UInt32(kVK_F15),
    UInt32(kVK_F16), UInt32(kVK_F17), UInt32(kVK_F18), UInt32(kVK_F19), UInt32(kVK_F20),
  ]
  static let modifierOnlyKeys: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
  static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
    var mask: UInt32 = 0
    if flags.contains(.control) { mask |= UInt32(controlKey) }
    if flags.contains(.option) { mask |= UInt32(optionKey) }
    if flags.contains(.shift) { mask |= UInt32(shiftKey) }
    if flags.contains(.command) { mask |= UInt32(cmdKey) }
    return mask
  }
  static func from(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Shortcut? {
    guard !modifierOnlyKeys.contains(keyCode) else { return nil }
    let code = UInt32(keyCode)
    let mask = carbonModifiers(from: flags)
    let hasPrimary = (mask & UInt32(controlKey | optionKey | cmdKey)) != 0
    guard functionKeys.contains(code) || hasPrimary else { return nil }
    return Shortcut(keyCode: code, modifiers: mask)
  }
  var display: String {
    var prefix = ""
    if (modifiers & UInt32(controlKey)) != 0 { prefix += "⌃" }
    if (modifiers & UInt32(optionKey)) != 0 { prefix += "⌥" }
    if (modifiers & UInt32(shiftKey)) != 0 { prefix += "⇧" }
    if (modifiers & UInt32(cmdKey)) != 0 { prefix += "⌘" }
    return prefix + Self.keyLabel(for: keyCode)
  }
  private static func keyLabel(for code: UInt32) -> String {
    switch Int(code) {
    case kVK_ANSI_A: "A"
    case kVK_ANSI_B: "B"
    case kVK_ANSI_C: "C"
    case kVK_ANSI_D: "D"
    case kVK_ANSI_E: "E"
    case kVK_ANSI_F: "F"
    case kVK_ANSI_G: "G"
    case kVK_ANSI_H: "H"
    case kVK_ANSI_I: "I"
    case kVK_ANSI_J: "J"
    case kVK_ANSI_K: "K"
    case kVK_ANSI_L: "L"
    case kVK_ANSI_M: "M"
    case kVK_ANSI_N: "N"
    case kVK_ANSI_O: "O"
    case kVK_ANSI_P: "P"
    case kVK_ANSI_Q: "Q"
    case kVK_ANSI_R: "R"
    case kVK_ANSI_S: "S"
    case kVK_ANSI_T: "T"
    case kVK_ANSI_U: "U"
    case kVK_ANSI_V: "V"
    case kVK_ANSI_W: "W"
    case kVK_ANSI_X: "X"
    case kVK_ANSI_Y: "Y"
    case kVK_ANSI_Z: "Z"
    case kVK_ANSI_0: "0"
    case kVK_ANSI_1: "1"
    case kVK_ANSI_2: "2"
    case kVK_ANSI_3: "3"
    case kVK_ANSI_4: "4"
    case kVK_ANSI_5: "5"
    case kVK_ANSI_6: "6"
    case kVK_ANSI_7: "7"
    case kVK_ANSI_8: "8"
    case kVK_ANSI_9: "9"
    case kVK_ANSI_Minus: "-"
    case kVK_ANSI_Equal: "="
    case kVK_ANSI_LeftBracket: "["
    case kVK_ANSI_RightBracket: "]"
    case kVK_ANSI_Backslash: "\\"
    case kVK_ANSI_Semicolon: ";"
    case kVK_ANSI_Quote: "'"
    case kVK_ANSI_Comma: ","
    case kVK_ANSI_Period: "."
    case kVK_ANSI_Slash: "/"
    case kVK_ANSI_Grave: "`"
    case kVK_Space: "Space"
    case kVK_Return: "↩"
    case kVK_Tab: "⇥"
    case kVK_Delete: "⌫"
    case kVK_ForwardDelete: "⌦"
    case kVK_Escape: "⎋"
    case kVK_Home: "↖"
    case kVK_End: "↘"
    case kVK_PageUp: "⇞"
    case kVK_PageDown: "⇟"
    case kVK_LeftArrow: "←"
    case kVK_RightArrow: "→"
    case kVK_UpArrow: "↑"
    case kVK_DownArrow: "↓"
    case kVK_F1: "F1"
    case kVK_F2: "F2"
    case kVK_F3: "F3"
    case kVK_F4: "F4"
    case kVK_F5: "F5"
    case kVK_F6: "F6"
    case kVK_F7: "F7"
    case kVK_F8: "F8"
    case kVK_F9: "F9"
    case kVK_F10: "F10"
    case kVK_F11: "F11"
    case kVK_F12: "F12"
    case kVK_F13: "F13"
    case kVK_F14: "F14"
    case kVK_F15: "F15"
    case kVK_F16: "F16"
    case kVK_F17: "F17"
    case kVK_F18: "F18"
    case kVK_F19: "F19"
    case kVK_F20: "F20"
    default: "Key\(code)"
    }
  }
}

@MainActor final class HotKey {
  private static let codeKey = "hotkeyCode"
  private static let modifiersKey = "hotkeyModifiers"
  nonisolated(unsafe) var ref: EventHotKeyRef?, handler: EventHandlerRef?
  var current: Shortcut?
  private var generation: UInt32 = 0
  deinit {
    if let ref { UnregisterEventHotKey(ref) }
    if let handler { RemoveEventHandler(handler) }
  }
  static func saved() -> Shortcut {
    let defaults = UserDefaults.standard
    guard defaults.object(forKey: codeKey) != nil else { return .defaultValue }
    return Shortcut(
      keyCode: UInt32(defaults.integer(forKey: codeKey)),
      modifiers: UInt32(defaults.integer(forKey: modifiersKey)))
  }
  func start() {
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let result = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr, id.signature == 0x4c41_5454
        else { return OSStatus(eventNotHandledErr) }
        Task { @MainActor in (NSApp.delegate as? Launcher)?.toggle() }
        return noErr
      }, 1, &type, nil, &handler)
    if result == noErr { _ = bind(Self.saved()) }
  }
  func suspend() {
    if let ref {
      UnregisterEventHotKey(ref)
      self.ref = nil
    }
  }
  func resume() {
    guard ref == nil, let current else { return }
    _ = register(current)
  }
  private func register(_ shortcut: Shortcut) -> Bool {
    guard handler != nil else { return false }
    generation &+= 1
    var next: EventHotKeyRef?
    guard
      RegisterEventHotKey(
        shortcut.keyCode, shortcut.modifiers,
        EventHotKeyID(signature: 0x4c41_5454, id: max(1, generation)),
        GetApplicationEventTarget(), 0, &next) == noErr
    else { return false }
    if let ref { UnregisterEventHotKey(ref) }
    ref = next
    return true
  }
  func bind(_ shortcut: Shortcut) -> Bool {
    if current == shortcut, ref != nil { return true }
    guard register(shortcut) else { return false }
    current = shortcut
    #if !PROFILE
      UserDefaults.standard.set(Int(shortcut.keyCode), forKey: Self.codeKey)
      UserDefaults.standard.set(Int(shortcut.modifiers), forKey: Self.modifiersKey)
    #endif
    return true
  }
}
