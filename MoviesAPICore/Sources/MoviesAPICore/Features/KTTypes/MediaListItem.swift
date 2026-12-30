//
//  MediaListItem.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 9/18/26.
//

protocol MediaListItem: Equatable {
    var id: Int32 { get }
    var displayName: String { get }
    var posterPath: String? { get }
    var logoPath: String? { get }
    var backdropPath: String? { get }
    var genresTypes: [String] { get }
    var heroPosterPath: String? { get }
    var mediaType: KTMediaType { get }
}

struct MediaListItemID: Hashable {
    let mediaType: String
    let id: Int32
}

extension MediaListItem {
    var mediaListItemID: MediaListItemID {
        MediaListItemID(mediaType: mediaType.rawValue, id: id)
    }
}

/// Concrete wrapper so a mixed `[any MediaListItem]` can be passed to views
/// that are generic over `Media: MediaListItem`.
struct AnyMediaListItem: MediaListItem {
    let base: any MediaListItem

    init(_ base: any MediaListItem) {
        self.base = base
    }

    var id: Int32 { base.id }
    var displayName: String { base.displayName }
    var posterPath: String? { base.posterPath }
    var logoPath: String? { base.logoPath }
    var backdropPath: String? { base.backdropPath }
    var genresTypes: [String] { base.genresTypes }
    var heroPosterPath: String? { base.heroPosterPath }
    var mediaType: KTMediaType { base.mediaType }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.mediaListItemID == rhs.mediaListItemID
    }
}

extension Sequence where Element: MediaListItem {
    func deduplicatedByMediaIdentity() -> [Element] {
        var seen = Set<MediaListItemID>()
        return filter { seen.insert($0.mediaListItemID).inserted }
    }
}

extension KTMovieListResult: MediaListItem {
    var displayName: String { title }
    var mediaType: KTMediaType { .movie }
    var genresTypes: [String] { genres }
    var heroPosterPath: String? { nil }
}

extension KTTVListResult: MediaListItem {
    var displayName: String { name }
    var mediaType: KTMediaType { .tv }
    var genresTypes: [String] { genres }
    var heroPosterPath: String? { nil }
}

extension KTTrendingResult: MediaListItem {
    var displayName: String { name ?? title ?? "" }
    var genresTypes: [String] { genres }
}
