import AppKit
import CoreServices

struct Entry: Equatable, Sendable {
  let id: String, title: String, original: String, category: String, url: URL
  var localized: [String] = []
  static let roots = [
    "/Applications", "/System/Applications", "/System/Cryptexes/App/System/Applications",
    NSHomeDirectory() + "/Applications",
    "/opt/homebrew/Caskroom", "/usr/local/Caskroom",
  ]

  private static func flag(_ info: [String: Any], _ key: String) -> Bool {
    if let b = info[key] as? Bool { return b }
    if let n = info[key] as? NSNumber { return n.boolValue }
    if let s = info[key] as? String { return s == "1" || s.lowercased() == "true" }
    return false
  }

  private static func readPlist(_ url: URL) -> [String: Any]? {
    guard let data = try? Data(contentsOf: url),
      let obj = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any]
    else { return nil }
    return obj
  }

  private static func readStrings(_ url: URL) -> [String: String]? {
    guard let data = try? Data(contentsOf: url),
      let obj = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: String]
    else { return nil }
    return obj
  }

  private static func clean(_ raw: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return trimmed.hasSuffix(".app") ? String(trimmed.dropLast(4)) : trimmed
  }

  private static func languageKeys(_ languages: [String]) -> [String] {
    var out = [String]()
    func add(_ s: String) { if !out.contains(s) { out.append(s) } }
    for lang in languages {
      add(lang)
      let under = lang.replacingOccurrences(of: "-", with: "_")
      add(under)
      if lang.hasPrefix("zh-Hans") || under.hasPrefix("zh_CN") {
        add("zh-Hans")
        add("zh_CN")
        add("zh-Hans_CN")
      } else if lang.hasPrefix("zh-Hant") || under.hasPrefix("zh_TW") || under.hasPrefix("zh_HK") {
        add("zh-Hant")
        add("zh_TW")
        add("zh_HK")
      }
      if let base = lang.split(whereSeparator: { $0 == "-" || $0 == "_" }).first {
        add(String(base))
      }
    }
    return out
  }

  // Read InfoPlist.loctable / .lproj/InfoPlist.strings directly from disk so
  // Foundation's process-wide Bundle(url:) cache can never poison an in-progress install.
  private static func localizedNames(resources: URL, languages: [String]) -> [String] {
    let keys = languageKeys(languages)
    if let loctable = readPlist(resources.appendingPathComponent("InfoPlist.loctable")) {
      for k in keys {
        guard let dict = loctable[k] as? [String: Any] else { continue }
        let found = ["CFBundleDisplayName", "CFBundleName"].compactMap {
          ($0.isEmpty ? nil : dict[$0] as? String).flatMap(clean)
        }
        if !found.isEmpty { return found }
      }
    }
    for k in keys {
      let path = resources.appendingPathComponent("\(k).lproj/InfoPlist.strings")
      guard let dict = readStrings(path) else { continue }
      let found = ["CFBundleDisplayName", "CFBundleName"].compactMap { dict[$0].flatMap(clean) }
      if !found.isEmpty { return found }
    }
    return []
  }

  static func scan(roots: [String] = Entry.roots) -> [Entry] {
    var results = [String: Entry]()
    let fm = FileManager.default
    for path in roots {
      guard
        let files = fm.enumerator(
          at: URL(fileURLWithPath: path), includingPropertiesForKeys: nil,
          options: [.skipsHiddenFiles, .skipsPackageDescendants])
      else { continue }
      for case let url as URL in files where url.pathExtension.lowercased() == "app" {
        files.skipDescendants()
        autoreleasepool {
          let real = url.resolvingSymlinksInPath()
          // Support both standard macOS bundles and Apple Silicon iOS/iPadOS WrappedBundle apps.
          let wrapped = real.appendingPathComponent("WrappedBundle").resolvingSymlinksInPath()
          let isWrapped = fm.fileExists(atPath: wrapped.appendingPathComponent("Info.plist").path)
          let plistURL =
            isWrapped
            ? wrapped.appendingPathComponent("Info.plist")
            : real.appendingPathComponent("Contents/Info.plist")
          guard let info = readPlist(plistURL),
            let execName = info["CFBundleExecutable"] as? String, !execName.isEmpty
          else { return }
          // Skip headless background-only shims (e.g. Defender Shim).
          if flag(info, "LSBackgroundOnly") { return }
          // Skip system apps restricted to other regions (e.g. News in CN).
          if let regions = info["LSSupportedRegions"] as? [String], !regions.isEmpty,
            let current = Locale.current.region?.identifier.uppercased(), !current.isEmpty,
            !regions.map({ $0.uppercased() }).contains(current)
          {
            return
          }
          // Skip feature-flagged default-hidden system variants (e.g. Siri AI duplicating Siri).
          if flag(info, "LSDefaultSystemHidden") && info["LSRequiredFeatureFlags"] != nil {
            return
          }
          let execURL =
            isWrapped
            ? wrapped.appendingPathComponent(execName)
            : real.appendingPathComponent("Contents/MacOS/\(execName)")
          guard fm.isExecutableFile(atPath: execURL.path) else { return }
          let id = (info["CFBundleIdentifier"] as? String) ?? real.path
          guard results[id] == nil else { return }
          let resources = isWrapped ? wrapped : real.appendingPathComponent("Contents/Resources")
          let local = localizedNames(resources: resources, languages: Locale.preferredLanguages)
          let title =
            local.first ?? clean(fm.displayName(atPath: url.path))
            ?? url.deletingPathExtension().lastPathComponent
          let original =
            (info["CFBundleName"] as? String).flatMap(clean)
            ?? url.deletingPathExtension().lastPathComponent
          results[id] = Entry(
            id: id, title: title, original: original,
            category: info["LSApplicationCategoryType"] as? String ?? "", url: real,
            localized: local
              + localizedNames(resources: resources, languages: ["zh-Hans"])
              + localizedNames(resources: resources, languages: ["en"]))
        }
      }
    }
    return results.values.sorted {
      $0.title.localizedStandardCompare($1.title) == .orderedAscending
    }
  }
}

@MainActor final class Watcher {
  nonisolated(unsafe) private var stream: FSEventStreamRef?
  nonisolated(unsafe) private var settleTask: DispatchWorkItem?
  init() {
    let flags = FSEventStreamCreateFlags(
      kFSEventStreamCreateFlagUseCFTypes
        | kFSEventStreamCreateFlagFileEvents
        | kFSEventStreamCreateFlagNoDefer
        | kFSEventStreamCreateFlagWatchRoot)
    let existingRoots = Entry.roots.filter { FileManager.default.fileExists(atPath: $0) }
    stream = FSEventStreamCreate(
      nil,
      { _, _, _, _, _, _ in
        Task { @MainActor in (NSApp.delegate as? Launcher)?.watcher?.notify() }
      }, nil, existingRoots as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.35,
      flags)
    if let stream {
      FSEventStreamSetDispatchQueue(stream, .main)
      FSEventStreamStart(stream)
    }
  }
  func notify() {
    (NSApp.delegate as? Launcher)?.refresh()
    // App Store installs stage files across multiple steps; schedule a settle rescan.
    settleTask?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard self != nil else { return }
      (NSApp.delegate as? Launcher)?.refresh()
    }
    settleTask = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
  }
  deinit {
    settleTask?.cancel()
    if let stream {
      FSEventStreamStop(stream)
      FSEventStreamInvalidate(stream)
      FSEventStreamRelease(stream)
    }
  }
}

@MainActor final class Icons {
  let cache = NSCache<NSString, CGImage>()
  init() { cache.totalCostLimit = 24 * 1024 * 1024 }
  func get(_ entry: Entry, size: CGFloat, scale: CGFloat) -> CGImage? {
    let n = max(1, Int((size * scale).rounded()))
    let key = "\(entry.id):\(n)" as NSString
    if let image = cache.object(forKey: key) { return image }
    return autoreleasepool {
      let icon = NSWorkspace.shared.icon(forFile: entry.url.path)
      guard
        let rep = NSBitmapImageRep(
          bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
          hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
          bitsPerPixel: 0), let context = NSGraphicsContext(bitmapImageRep: rep)
      else { return nil }
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = context
      context.imageInterpolation = .high
      icon.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
      NSGraphicsContext.restoreGraphicsState()
      guard let image = rep.cgImage else { return nil }
      cache.setObject(image, forKey: key, cost: rep.bytesPerRow * n)
      return image
    }
  }
}
