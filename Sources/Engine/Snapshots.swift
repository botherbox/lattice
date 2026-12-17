import Foundation

// One "original" arrangement plus a short history of grouped arrangements.
public struct Snapshots: Codable, Equatable, Sendable {
  public struct Record: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let title: String
    public let layout: Layout
    public init(id: UUID = UUID(), date: Date = Date(), title: String, layout: Layout) {
      self.id = id
      self.date = date
      self.title = title
      self.layout = layout
    }
  }
  public static let limit = 3
  public private(set) var original: Layout?
  public private(set) var records: [Record] = []
  public init() {}

  // The original is captured once, before the first grouping.
  public func capturingOriginal(_ layout: Layout) -> Self {
    guard original == nil else { return self }
    var next = self
    next.original = layout
    return next
  }
  // Newest first. An identical arrangement is not recorded twice.
  public func adding(_ record: Record) -> Self {
    guard records.first?.layout != record.layout else { return self }
    var next = self
    next.records = Array(([record] + records).prefix(Self.limit))
    return next
  }
  public func removing(_ id: UUID) -> Self {
    var next = self
    next.records.removeAll { $0.id == id }
    return next
  }
  public func clearingOriginal() -> Self {
    var next = self
    next.original = nil
    return next
  }
  var sanitized: Self {
    var next = self
    if let layout = next.original, !layout.valid { next.original = nil }
    next.records = Array(next.records.filter { $0.layout.valid }.prefix(Self.limit))
    return next
  }
}

extension Store {
  private var snapshotURL: URL { directory.appendingPathComponent("snapshots.json") }
  public func loadSnapshots() -> Snapshots {
    guard let data = try? Data(contentsOf: snapshotURL),
      let value = try? JSONDecoder().decode(Snapshots.self, from: data)
    else { return Snapshots() }
    return value.sanitized
  }
  public func saveSnapshots(_ snapshots: Snapshots) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try JSONEncoder().encode(snapshots.sanitized).write(to: snapshotURL, options: .atomic)
  }
}
