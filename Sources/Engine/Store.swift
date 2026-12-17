import Foundation

public struct Store {
  public let directory: URL
  public init(_ directory: URL) { self.directory = directory }
  private var current: URL { directory.appendingPathComponent("layout.json") }
  private func backups() throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      .filter { $0.lastPathComponent.hasPrefix("backup-") && $0.pathExtension == "json" }
      .sorted { $0.lastPathComponent > $1.lastPathComponent }
  }
  private func decode(_ data: Data) -> Layout? {
    guard let layout = try? JSONDecoder().decode(Layout.self, from: data), layout.valid else {
      return nil
    }
    return layout
  }
  public func load() throws -> Layout {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    if let data = try? Data(contentsOf: current), let value = decode(data) { return value }
    let copies = try backups()
    for url in copies {
      if let data = try? Data(contentsOf: url), let value = decode(data) { return value }
    }
    guard copies.isEmpty, !FileManager.default.fileExists(atPath: current.path) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return Layout()
  }
  public func save(_ layout: Layout) throws {
    guard layout.valid else { throw CocoaError(.fileWriteUnknown) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    if FileManager.default.fileExists(atPath: current.path) {
      let previous = try Data(contentsOf: current)
      if decode(previous) != nil {
        try previous.write(
          to: directory.appendingPathComponent(
            "backup-\(Date().timeIntervalSince1970)-\(UUID()).json"), options: .atomic)
      }
    }
    for url in try backups().dropFirst(20) { try FileManager.default.removeItem(at: url) }
    try JSONEncoder().encode(layout).write(to: current, options: .atomic)
  }
}
