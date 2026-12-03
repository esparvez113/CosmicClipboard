import Foundation

struct CollectionItem: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var iconName: String = "folder"
    var count: Int = 0
}

enum SidebarDestination: Hashable {
    case all
    case pinned
    case recent
    case docsFolder
    case docItem(UUID)
    case collection(String)
    case settings
}

enum ContentTab: String, CaseIterable {
    case allTypes = "ALL TYPES"
    case text = "TEXT"
    case images = "IMAGES"
    case docs = "DOCS"
}

enum SortOption: String, CaseIterable {
    case newest = "Newest first"
    case oldest = "Oldest first"
    case mostCopied = "Most copied"
}
