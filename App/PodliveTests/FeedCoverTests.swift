//
//  FeedCoverTests.swift
//  The cover a feed names for its podcast, and how the app asks for it.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

import Synchronization
import XCTest

@testable import Podlive

/**
 What `FeedCover` finds in the head of a feed.

 A wrong answer fails nowhere visible. The grid shows the StudioLink cover instead, which looks exactly
 like a feed that names none, or it shows an episode's picture as the podcast's, which looks like a cover.
 */
final class FeedCoverTests: XCTestCase {
    private let feedURL = URL(string: "https://podcast.example/feed/mp3")!

    func testTheITunesImageIsPreferredOverTheRSSImage() {
        let head = feed(channel: """
            <image><url>https://podcast.example/rss.png</url></image>
            <itunes:image href="https://podcast.example/itunes.png"/>
            """)

        XCTAssertEqual(cover(in: head), URL(string: "https://podcast.example/itunes.png"))
    }

    func testTheRSSImageIsUsedWhereThereIsNoITunesImage() {
        let head = feed(channel: "<image>\n  <url>\n    https://podcast.example/rss.png\n  </url>\n</image>")

        XCTAssertEqual(cover(in: head), URL(string: "https://podcast.example/rss.png"))
    }

    func testAnEpisodeImageIsNeverTakenForThePodcastCover() {
        let head = feed(channel: "<title>Show</title>",
                        items: #"<item><title>One</title><itunes:image href="https://podcast.example/episode.png"/></item>"#)

        XCTAssertNil(cover(in: head))
    }

    func testAHeadThatEndsWhereTheFirstEpisodeBeginsStillAnswers() {
        // Exactly what the resolver hands over: it stops reading the moment `<item` has arrived.
        let whole = feed(channel: #"<itunes:image href="https://podcast.example/itunes.png"/>"#,
                         items: "<item><title>One</title></item>")
        let head = whole.prefix(upTo: whole.range(of: Data("<item".utf8))!.upperBound)

        XCTAssertEqual(cover(in: Data(head)), URL(string: "https://podcast.example/itunes.png"))
    }

    func testAHeadCutOffInsideTheChannelStillAnswersWithWhatCameBefore() {
        // What the resolver hands over where a feed reaches its length limit before any episode.
        let whole = feed(channel: #"<itunes:image href="https://podcast.example/itunes.png"/><description>Long"#)
        let head = whole.prefix(upTo: whole.range(of: Data("Lo".utf8))!.upperBound)

        XCTAssertEqual(cover(in: Data(head)), URL(string: "https://podcast.example/itunes.png"))
    }

    func testAWebPageNamesNoCover() {
        let page = Data(#"<!DOCTYPE html><html><head><link rel="icon" href="/icon.png"></head><body></body></html>"#.utf8)

        XCTAssertNil(cover(in: page))
    }

    func testARelativeAddressIsResolvedAgainstTheFeed() {
        let head = feed(channel: #"<itunes:image href="/wp-content/uploads/cover.jpg"/>"#)

        XCTAssertEqual(cover(in: head), URL(string: "https://podcast.example/wp-content/uploads/cover.jpg"))
    }

    func testAnAddressNothingHereLoadsGivesWayToTheRSSImage() {
        let head = feed(channel: """
            <itunes:image href="ftp://podcast.example/itunes.png"/>
            <image><url>https://podcast.example/rss.png</url></image>
            """)

        XCTAssertEqual(cover(in: head), URL(string: "https://podcast.example/rss.png"))
    }

    func testTheITunesNamespaceIsRecognizedUnderAnyPrefix() {
        let head = Data("""
            <?xml version="1.0" encoding="UTF-8"?>
            <rss version="2.0" xmlns:apple="http://www.itunes.com/dtds/podcast-1.0.dtd">
            <channel><apple:image href="https://podcast.example/itunes.png"/></channel></rss>
            """.utf8)

        XCTAssertEqual(cover(in: head), URL(string: "https://podcast.example/itunes.png"))
    }

    func testAnImageFromAnotherNamespaceIsNotTakenForTheCover() {
        let head = feed(channel: #"<googleplay:image href="https://podcast.example/googleplay.png"/>"#)

        XCTAssertNil(cover(in: head))
    }
}

// MARK: - Helpers

private extension FeedCoverTests {
    func cover(in head: Data) -> URL? {
        FeedCover.url(inFeedHead: head, feedURL: feedURL)
    }
}

/// A feed with the namespaces real feeds declare, around whatever the case puts into its channel.
private func feed(channel: String, items: String = "") -> Data {
    Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd"
             xmlns:googleplay="http://www.google.com/schemas/play-podcasts/1.0">
        <channel>
        \(channel)
        \(items)
        </channel>
        </rss>
        """.utf8)
}

/**
 How `FeedCoverResolver` asks for a feed.

 The grid asks for the same podcast every time it scrolls past it, and on a cold start the grid, the
 player and the menu bar panel ask at once. Without the shared lookup every one of those is a request to
 somebody else's server.
 */
final class FeedCoverResolverTests: XCTestCase {
    private let feedURL = URL(string: "https://podcast.example/feed/mp3")!

    override func tearDown() {
        FeedStub.reset()
        super.tearDown()
    }

    func testOverlappingLookupsShareOneRequestAndTheAnswerIsKept() async {
        FeedStub.answer(feedURL, status: 200, body: feed(channel: #"<itunes:image href="https://podcast.example/cover.png"/>"#))
        let resolver = FeedCoverResolver(configuration: FeedStub.configuration)

        // Read into a local first, because `async let` would otherwise carry the test case itself across.
        let feedURL = feedURL
        async let first = resolver.cover(forFeed: feedURL)
        async let second = resolver.cover(forFeed: feedURL)
        let overlapping = await [first, second]
        let later = await resolver.cover(forFeed: feedURL)

        let expected = URL(string: "https://podcast.example/cover.png")
        XCTAssertEqual(overlapping, [expected, expected])
        XCTAssertEqual(later, expected)
        XCTAssertEqual(FeedStub.requestCount, 1, "the feed was asked more than once in one session")
    }

    func testAnErrorPageNamesNoCoverEvenWhereItLooksLikeAFeed() async {
        FeedStub.answer(feedURL, status: 404, body: feed(channel: #"<itunes:image href="https://podcast.example/cover.png"/>"#))
        let resolver = FeedCoverResolver(configuration: FeedStub.configuration)

        let cover = await resolver.cover(forFeed: feedURL)

        XCTAssertNil(cover)
    }

    func testASlowFeedIsNotWaitedForAndItsAnswerServesTheNextAsk() async throws {
        FeedStub.answer(feedURL, status: 200, body: feed(channel: #"<itunes:image href="https://podcast.example/cover.png"/>"#),
                        after: .milliseconds(500))
        let resolver = FeedCoverResolver(configuration: FeedStub.configuration, patience: .milliseconds(100))

        let impatient = await resolver.cover(forFeed: feedURL)
        try await Task.sleep(for: .seconds(1))
        let later = await resolver.cover(forFeed: feedURL)

        XCTAssertNil(impatient, "the cover waited for a feed slower than the patience")
        XCTAssertEqual(later, URL(string: "https://podcast.example/cover.png"))
        XCTAssertEqual(FeedStub.requestCount, 1)
    }

    func testAFeedThatDoesNotAnswerNamesNoCover() async {
        let resolver = FeedCoverResolver(configuration: FeedStub.configuration)

        let cover = await resolver.cover(forFeed: feedURL)

        XCTAssertNil(cover)
    }
}

/// Answers the resolver's requests from what a test put in place, and counts them.
private final class FeedStub: URLProtocol {
    private struct Answer {
        let status: Int
        let body: Data
        let delay: Duration
    }

    private struct State {
        var answers: [URL: Answer] = [:]
        var requestCount = 0
    }

    private static let state = Mutex(State())

    static var configuration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FeedStub.self]
        return configuration
    }

    static var requestCount: Int {
        state.withLock { $0.requestCount }
    }

    static func answer(_ url: URL, status: Int, body: Data, after delay: Duration = .zero) {
        state.withLock { $0.answers[url] = Answer(status: status, body: body, delay: delay) }
    }

    static func reset() {
        state.withLock { $0 = State() }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else {
            return
        }

        let answer = Self.state.withLock { state in
            state.requestCount += 1
            return state.answers[url]
        }

        guard let answer, let response = HTTPURLResponse(url: url, statusCode: answer.status,
                                                         httpVersion: "HTTP/1.1", headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }

        DispatchQueue.global().asyncAfter(deadline: .now() + answer.delay / .seconds(1)) { [self] in
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: answer.body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {
    }
}
