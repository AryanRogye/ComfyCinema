//
//  EnvFlags.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/29/26.
//

enum EnvFlags {
#if os(iOS)
    public static let useCollectionView = Bundle.main.object(forInfoDictionaryKey: "ENABLE_IOS_MEDIA_SECTION_COLLECTION_VIEW") as? String == "1"
#else
    public static let useCollectionView = false
#endif
}
