import Foundation

public enum Organization {
  public static func sortKey(_ name: String) -> String {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let ascii = name.applyingTransform(.mandarinToLatin, reverse: false) ?? name
    return SearchKey.fold(ascii).uppercased()
  }
  public static func initial(_ key: String) -> String {
    guard let first = key.first, first.isASCII, first.isLetter else { return "#" }
    return String(first)
  }
  public static func sections(_ names: [String: String]) -> [(String, [String])] {
    let keys = names.mapValues(sortKey)
    let groups = Dictionary(grouping: keys.keys) { initial(keys[$0]!) }
    return groups.keys.sorted { ($0 == "#" ? "~" : $0) < ($1 == "#" ? "~" : $1) }.map { letter in
      let ids = groups[letter]!.sorted { a, b in
        let order = keys[a]!.compare(keys[b]!, options: .numeric)
        return order == .orderedSame ? a < b : order == .orderedAscending
      }
      return (letter, ids)
    }
  }
  private static let purposes: [String: String] = {
    let names = [
      "沟通与协作": ["Messages", "Mail", "FaceTime", "Phone", "Contacts", "Screen Sharing"],
      "效率与记录": [
        "Calendar", "Reminders", "Notes", "Freeform", "Stickies", "TextEdit", "Journal",
        "VoiceMemos", "Clock", "Calculator", "Preview",
      ],
      "影音与娱乐": ["TV", "Music", "Podcasts", "QuickTime Player", "Games", "Chess"],
      "图像与创作": [
        "Photos", "Photo Booth", "Image Capture", "Image Playground", "Screenshot",
        "ColorSync Utility", "Digital Color Meter", "Font Book",
      ],
      "阅读与生活": [
        "Books", "Dictionary", "News", "Stocks", "Weather", "Home", "Maps", "FindMy", "Tips",
        "Safari",
      ],
      "开发与自动化": ["Automator", "Shortcuts", "Terminal", "Script Editor", "Grapher", "Console"],
      "系统管理": [
        "Activity Monitor", "Disk Utility", "System Information", "Migration Assistant",
        "Time Machine", "System Settings", "Passwords", "App Store", "Mission Control", "Apps",
      ],
      "设备与辅助": [
        "AirPort Utility", "Audio MIDI Setup", "Bluetooth File Exchange", "Print Center",
        "Magnifier", "VoiceOver Utility", "iPhone Mirroring", "Siri", "Siri AI",
      ],
    ]
    return Dictionary(
      uniqueKeysWithValues: names.flatMap { category, apps in apps.map { ($0, category) } })
  }()
  public static func category(path: String, id: String, category: String) -> String? {
    guard
      path.hasPrefix("/System/Applications/")
        || (id == "com.apple.Safari"
          && (path == "/Applications/Safari.app" || path.hasPrefix("/System/")))
    else { return nil }
    let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    if let label = purposes[name] { return label }
    let fallback = [
      "productivity": "效率与记录", "music": "影音与娱乐", "games": "影音与娱乐", "video": "影音与娱乐",
      "developer-tools": "开发与自动化", "photography": "图像与创作", "graphics-design": "图像与创作",
      "social-networking": "沟通与协作", "utilities": "系统管理",
    ]
    return fallback[String(category.split(separator: ".").last ?? "")] ?? "其他系统应用"
  }
}
