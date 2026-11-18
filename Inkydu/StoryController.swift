import Combine
import Foundation
import InkyduEngine

@MainActor
final class StoryController: ObservableObject {
    @Published private(set) var pages: [StoryPage] = []
    @Published private(set) var currentPageIndex: Int = 0
    @Published private(set) var currentPage: StoryPage?
    @Published private(set) var approvedCharacters: [String] = []
    @Published private(set) var vocabularyTerms: [String] = []
    @Published private(set) var scene = SceneFSM(hasComment: false, hasHunt: false)
    private(set) var speechReplacements: [String: String] = [:]

    var canGoBack: Bool {
        currentPageIndex > 0
    }

    var canGoForward: Bool {
        currentPage != nil
    }

    func loadStoryJSON(named fileName: String, bundle: Bundle = .main) {
        // Clear first: an invalid pack must never replay the previously loaded book.
        pages = []
        currentPage = nil
        currentPageIndex = 0
        approvedCharacters = []
        vocabularyTerms = []
        speechReplacements = [:]
        if let pack = StoryCatalog.loadPacks(bundle: bundle).first(where: { $0.manifest.id == fileName }) {
            pages = pack.document.pages
            approvedCharacters = pack.document.characters
            vocabularyTerms = pack.document.vocabulary
            speechReplacements = pack.manifest.speechReplacements
            return
        }
        // Invalid or absent manifests remain unavailable; never bypass validation
        // by falling back to an old, unchecked story JSON.
    }

    func startStory() {
        guard !pages.isEmpty else {
            print("No story pages loaded.")
            return
        }

        currentPageIndex = 0
        currentPage = pages[currentPageIndex]
        resetScene()
    }

    func goToNextPage() {
        let nextIndex = currentPageIndex + 1

        if nextIndex < pages.count {
            currentPageIndex = nextIndex
            currentPage = pages[currentPageIndex]
            resetScene()
        } else {
            currentPage = nil
        }
    }

    func goToPreviousPage() {
        let previousIndex = currentPageIndex - 1
        guard previousIndex >= 0 else { return }

        currentPageIndex = previousIndex
        currentPage = pages[currentPageIndex]
        resetScene()
    }

    func reset() {
        currentPageIndex = 0
        currentPage = nil
    }

    func resetScene(canListen: Bool = true) {
        let interaction: SceneFSM.Interaction
        if currentPage?.comment != nil { interaction = .observation }
        else if currentPage?.interaction?.expectedAnswer != nil { interaction = .gradedQuestion }
        else if currentPage?.interaction != nil { interaction = .openQuestion }
        else { interaction = .none }
        scene = SceneFSM(interaction: interaction,
                         hasChoices: currentPage?.interaction?.choices.isEmpty == false,
                         hasHunt: currentPage?.hunt != nil)
        if !canListen { scene.reduce(.muted) }
    }

    @discardableResult
    func reduceScene(_ event: SceneFSM.Event, token: SceneFSM.Token? = nil) -> [SceneFSM.Effect] {
        scene.reduce(event, token: token)
    }
}
