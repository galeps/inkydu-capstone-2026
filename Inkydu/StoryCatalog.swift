import Foundation

/// One entry in the library shelf. `isAvailable` gates whether the shelf slot is a real,
/// tappable book or still renders as a placeholder — this lets a story's data/engineering
/// wiring exist and be tested before its final art is approved and added, without ever
/// showing a child a book with a missing cover image.
struct StoryCatalogEntry: Identifiable, Equatable {
    let id: String
    let title: String
    let storyFileName: String
    let coverImageName: String
    let isAvailable: Bool
}

enum StoryCatalog {
    /// Ordered library shelf. `LibraryShelf` renders one row per entry (real, tappable
    /// cover if `isAvailable`, an inert placeholder otherwise), then fills any remaining
    /// rows with placeholders. Adding a new story pack (docs/ROADMAP.md P4) means adding
    /// an entry here once its story JSON, cover art, and pages are ready.
    static let entries: [StoryCatalogEntry] = [
        StoryCatalogEntry(
            id: "story",
            title: "Bunnyfield VS McFluff",
            storyFileName: "story",
            coverImageName: "page1",
            isAvailable: true
        ),
        StoryCatalogEntry(
            id: "story2",
            title: "Goldilocks and the Three Bears",
            storyFileName: "story2",
            coverImageName: "story2_page1",
            isAvailable: true
        ),
        StoryCatalogEntry(
            id: "story3",
            title: "Little Red Riding Hood",
            storyFileName: "story3",
            coverImageName: "story3_page1",
            // Text/interactions are ready; art hasn't been generated yet — never ship a
            // tappable shelf slot with a missing image.
            isAvailable: false
        ),
        StoryCatalogEntry(
            id: "story4",
            title: "The Three Little Pigs",
            storyFileName: "story4",
            coverImageName: "story4_page1",
            isAvailable: false
        ),
        StoryCatalogEntry(
            id: "story5",
            title: "The Tortoise and the Hare",
            storyFileName: "story5",
            coverImageName: "story5_page1",
            isAvailable: false
        ),
        StoryCatalogEntry(
            id: "story6",
            title: "The Three Billy Goats Gruff",
            storyFileName: "story6",
            coverImageName: "story6_page1",
            isAvailable: false
        ),
        StoryCatalogEntry(
            id: "story7",
            title: "It's Mountain Music to My Ears",
            storyFileName: "story7",
            coverImageName: "story7_page1",
            isAvailable: true
        )
    ]
}
