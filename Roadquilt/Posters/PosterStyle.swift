import Foundation

/// A look for the road posters. Every one in the list is open to everyone with the plan.
///
/// Each month's update brings one more: move its file from `Later/` to this folder and put it first in `all`.
/// Nothing that isn't out yet may be in the app.
struct PosterStyle: Identifiable, Equatable {
    let id: String
    let name: String
    let paint: (PosterPainter) -> Void

    /// Newest first.
    static let all = [nightDrive, highwaySign]
    static var newest: PosterStyle { all[0] }

    static func == (a: PosterStyle, b: PosterStyle) -> Bool { a.id == b.id }
}
