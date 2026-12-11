import XCTest
@testable import MagicCommit

final class ProjectSortOrderTests: XCTestCase {
    private let alpha = Project(path: "/code/alpha")
    private let beta = Project(path: "/code/Beta")
    private let gamma = Project(path: "/code/gamma")
    private let delta = Project(path: "/code/delta")

    func testMostRecentPutsNewestFirstAndUndatedLast() {
        let dates: [UUID: Date] = [
            alpha.id: Date(timeIntervalSince1970: 100),
            beta.id: Date(timeIntervalSince1970: 300),
            gamma.id: Date(timeIntervalSince1970: 200),
        ]
        let sorted = ProjectSortOrder.recent.sorted([delta, alpha, beta, gamma]) { dates[$0.id] }
        XCTAssertEqual(sorted.map(\.name), ["Beta", "gamma", "alpha", "delta"])
    }

    func testMostRecentBreaksTiesByName() {
        let same = Date(timeIntervalSince1970: 100)
        let sorted = ProjectSortOrder.recent.sorted([gamma, beta, alpha, delta]) { $0.id == delta.id ? nil : same }
        XCTAssertEqual(sorted.map(\.name), ["alpha", "Beta", "gamma", "delta"])
    }

    func testNameIgnoresActivityAndCase() {
        let sorted = ProjectSortOrder.name.sorted([gamma, beta, alpha]) { _ in Date() }
        XCTAssertEqual(sorted.map(\.name), ["alpha", "Beta", "gamma"])
    }

    func testDefaultsToMostRecent() {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: ProjectSortOrder.defaultsKey)
        defer { defaults.set(saved, forKey: ProjectSortOrder.defaultsKey) }
        defaults.removeObject(forKey: ProjectSortOrder.defaultsKey)
        XCTAssertEqual(ProjectSortOrder.current, .recent)
    }
}

final class ChangedPathsParsingTests: XCTestCase {
    func testModifiedUntrackedRenamedAndQuoted() {
        let paths = Git.changedPaths(fromPorcelain: [
            " M Sources/App.swift",
            "?? notes/",
            "R  old.txt -> new.txt",
            "?? \"with space.txt\"",
        ])
        XCTAssertEqual(paths, ["Sources/App.swift", "notes/", "new.txt", "with space.txt"])
    }
}

/// Last activity dates against a throwaway repository.
final class LastActivityIntegrationTests: XCTestCase {
    private var repo: URL!

    override func setUp() async throws {
        repo = FileManager.default.temporaryDirectory
            .appendingPathComponent("magic-commit-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        try await git("init", "-q", "-b", "main")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: repo)
    }

    private func git(_ args: String..., date: String = "2020-01-01T00:00:00Z") async throws {
        let env = [
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
            "GIT_AUTHOR_DATE": date, "GIT_COMMITTER_DATE": date,
        ]
        let r = await Shell.run(["git", "-c", "commit.gpgsign=false"] + args, in: repo.path, extraEnvironment: env)
        guard r.succeeded else { throw NSError(domain: "git", code: Int(r.status), userInfo: [NSLocalizedDescriptionKey: r.combinedOutput]) }
    }

    func testNoCommitsAndNoChangesHasNoDate() async {
        let status = await Git.status(at: repo.path)
        XCTAssertNil(status.lastActivity)
    }

    func testCleanCheckoutUsesLastCommitDate() async throws {
        try await git("commit", "-q", "--allow-empty", "-m", "Initial commit")
        let status = await Git.status(at: repo.path)
        XCTAssertEqual(status.lastActivity, ISO8601DateFormatter().date(from: "2020-01-01T00:00:00Z"))
    }

    func testUncommittedChangeNewerThanLastCommitWins() async throws {
        try await git("commit", "-q", "--allow-empty", "-m", "Initial commit")
        let file = repo.appendingPathComponent("new.txt")
        try "hello".write(to: file, atomically: true, encoding: .utf8)
        let modified = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)

        let status = await Git.status(at: repo.path)
        XCTAssertEqual(status.lastActivity, modified)
    }
}
