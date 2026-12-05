//
//  KTSearchResult+year.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

extension KTSearchResult {
    var year: Int? {
        let date: String? = switch mediaType {
        case .movie: releaseDate
        case .tv: firstAirDate
        default: nil
        }
        return date.flatMap { Int($0.prefix(4)) }
    }
}
