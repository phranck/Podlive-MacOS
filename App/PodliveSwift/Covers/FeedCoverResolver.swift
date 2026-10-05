//
//  Created by Frank Gregor on 05.10.26.
//  Copyright © 2026 LAYERED. All rights reserved.
//

import Foundation
import Synchronization

/**
 The cover each podcast names in its own feed, looked up once per session.

 Podlive's backend takes its covers from StudioLink, where a podcaster sets one up once and rarely looks
 again. The feed is what Apple Podcasts and Spotify read, so that is where a cover is kept current. The
 backend cannot be changed from here, so the app reads the feed itself.

 Only the head of a feed is read, up to its first episode and never more than `maximumHeadLength`. Every
 feed measured names its cover before its first episode, while whole feeds run to ten megabytes.

 A cover waits for its feed no longer than `defaultPatience`, and is shown from StudioLink where the feed
 takes longer. The lookup carries on regardless, so later asks in the same session get the feed's answer.

 Every answer is kept until the app quits, including the answer that a feed names nothing or does not
 respond, so a grid scrolling past the same podcast does not ask again. Lookups of one feed that overlap
 share a single request. The resolver is safe to use from any thread, and has to be: the channel list is
 turned into channels off the main thread, and the live covers are fetched from there.
 */
/// `public` puts this into `Podlive-Swift.h`, where `LWImageCache.m` reaches it.
@objc(LWFeedCoverResolver)
nonisolated public final class FeedCoverResolver: NSObject, Sendable {
    @objc public static let shared = FeedCoverResolver()

    /// Enough for the head of every feed measured, whose first episode started no later than byte 6242,
    /// and small enough that a feed without episodes costs next to nothing.
    static let maximumHeadLength = 64 * 1024

    /// How long a feed may stay silent before the lookup gives up on it. Nothing on screen waits this
    /// long, because `defaultPatience` ends the wait first.
    static let requestTimeout: TimeInterval = 10

    /// How long a cover waits for its feed before StudioLink's cover is shown instead. Of the 110 feeds
    /// that named a cover, 108 started answering within two seconds and the median within a quarter of
    /// one. The slowest took twelve, because it builds twenty megabytes of feed on every request.
    static let defaultPatience: Duration = .seconds(2)

    private let session: URLSession
    private let patience: Duration
    private let lookups = Mutex<[URL: Task<URL?, Never>]>([:])

    /**
     A resolver with a cache of its own.

     - Parameters:
       - configuration: How feeds are requested. The tests hand in one whose requests answer from a stub,
         and the app uses `defaultConfiguration` through `shared`.
       - patience: How long `cover(forFeed:)` waits for a lookup before answering without it.
     */
    init(configuration: URLSessionConfiguration = FeedCoverResolver.defaultConfiguration,
         patience: Duration = FeedCoverResolver.defaultPatience) {
        session = URLSession(configuration: configuration)
        self.patience = patience
    }

    /// Ephemeral, because a feed's head is read once per session and a cancelled request leaves
    /// nothing worth keeping on disk.
    static var defaultConfiguration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = requestTimeout
        configuration.timeoutIntervalForResource = 2 * requestTimeout
        return configuration
    }

    /**
     The cover a feed names for its podcast, for the Objective-C side.

     Written out by hand rather than left to `@objc` on the async method below, because Swift 6.4 crashes
     generating that bridge.

     - Parameters:
       - feedURL: The feed's address as the backend holds it.
       - completion: Called once with the answer, on whatever thread the lookup finished on.
     */
    @objc(coverForFeed:completionHandler:)
    public func cover(forFeed feedURL: URL, completion: @escaping @Sendable (URL?) -> Void) {
        Task {
            completion(await cover(forFeed: feedURL))
        }
    }

    /**
     The cover a feed names for its podcast.

     - Parameter feedURL: The feed's address as the backend holds it.
     - Returns: The cover's absolute URL, or nil where the feed does not answer within the patience, is
       not a feed, or names no cover.
     */
    func cover(forFeed feedURL: URL) async -> URL? {
        let lookup = lookups.withLock { lookups in
            if let known = lookups[feedURL] {
                return known
            }

            let session = self.session
            let started = Task { await Self.readCover(ofFeed: feedURL, using: session) }
            lookups[feedURL] = started
            return started
        }

        return await Self.answer(of: lookup, waitingAtMost: patience)
    }
}

// MARK: - Private

nonisolated private extension FeedCoverResolver {
    /// What a feed's first episode starts with. Reading stops on it, because nothing after it is about
    /// the podcast itself.
    static let episodeMarker = Data("<item".utf8)

    static func readCover(ofFeed feedURL: URL, using session: URLSession) async -> URL? {
        guard let read = try? await readHead(ofFeed: feedURL, using: session) else {
            return nil
        }

        return FeedCover.url(inFeedHead: read.head, feedURL: read.finalURL)
    }

    /**
     The beginning of a feed, up to its first episode.

     The request is cancelled as soon as enough has arrived, so a feed of ten megabytes costs what its
     first few kilobytes cost.

     - Returns: The bytes read, and the address they came from after redirects.
     - Throws: Whatever the request fails with, or `URLError.badServerResponse` for a status other than
       success, whose body is an error page rather than a feed.
     */
    static func readHead(ofFeed feedURL: URL, using session: URLSession) async throws -> (head: Data, finalURL: URL) {
        let (bytes, response) = try await session.bytes(from: feedURL)
        defer { bytes.task.cancel() }

        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            throw URLError(.badServerResponse)
        }

        var head = Data()
        for try await byte in bytes {
            head.append(byte)

            if head.count >= maximumHeadLength {
                break
            }

            if byte == episodeMarker.last, head.suffix(episodeMarker.count) == episodeMarker {
                break
            }
        }

        return (head, response.url ?? feedURL)
    }

    /**
     A lookup's answer, or nil once the patience has run out first.

     Waiting is given up, the lookup is not: it goes on in the background and keeps its answer for the
     next ask.
     */
    static func answer(of lookup: Task<URL?, Never>, waitingAtMost patience: Duration) async -> URL? {
        await withCheckedContinuation { continuation in
            let first = FirstAnswer(continuation)

            let timer = Task {
                try? await Task.sleep(for: patience)
                first.give(nil)
            }

            Task {
                first.give(await lookup.value)
                timer.cancel()
            }
        }
    }
}

/// Resumes a waiting caller with whichever of two answers arrives first, and ignores the other.
nonisolated private final class FirstAnswer: Sendable {
    private let continuation: Mutex<CheckedContinuation<URL?, Never>?>

    init(_ continuation: CheckedContinuation<URL?, Never>) {
        self.continuation = Mutex(continuation)
    }

    func give(_ answer: URL?) {
        continuation.withLock { $0.take() }?.resume(returning: answer)
    }
}
