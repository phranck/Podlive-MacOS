//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import SwiftUI

/**
 Every measurement, duration and type size the About panel uses.

 Nothing below this file states a value of its own, so the panel is retuned here instead of being hunted
 through six views. The two values phranck will reach for first are `backgroundDimming` and
 `backgroundPlaybackRate`, which is why both say what they cost rather than only what they are.
 */
enum AboutMetrics {

    // MARK: - Window

    /// Comfortably larger than the panel `orderFrontStandardAboutPanel:` puts up, because this one
    /// carries a description, a list of projects and a moving picture behind all of it.
    static let windowSize = CGSize(width: 600, height: 640)

    // MARK: - Layout

    static let logoSize: CGFloat = 128

    /// Running text is held well short of the window's width, so a line stays short enough to take in
    /// at a glance.
    static let columnWidth: CGFloat = 420

    static let horizontalInset: CGFloat = 40
    static let topInset: CGFloat = 36
    static let bottomInset: CGFloat = 20

    static let gapTight: CGFloat = 6
    static let gapSmall: CGFloat = 12
    static let gapMedium: CGFloat = 24
    static let gapLarge: CGFloat = 32

    static let separatorHeight: CGFloat = 1

    // MARK: - Type

    static let headingSize: CGFloat = 15
    static let bodySize: CGFloat = 13
    static let captionSize: CGFloat = 11

    // MARK: - Motion

    /// Long enough to read as a push and short enough not to be in the way of a second click.
    static let pageTransitionDuration: TimeInterval = 0.32

    // MARK: - Background

    /// How much black sits between the clip and the content.
    ///
    /// Measured against the clip that ships rather than chosen by eye. At this setting the worst pixel
    /// in the clip still leaves white text at 9.1:1, the secondary weight at 6.3:1 and the tertiary one
    /// at 4.5:1, which is WCAG's floor for normal text. Lowering it takes the quiet lines below that
    /// floor first, so a different clip wants the figures taken again rather than this one kept.
    static let backgroundDimming: Double = 0.55

    /// The clip runs below the speed it was filmed at, which is what makes it read as a backdrop rather
    /// than as something happening. `AVPlayer` takes this as its rate, where 1 is that original speed.
    static let backgroundPlaybackRate: Float = 0.5
}

/**
 The colours the About panel draws in.

 The panel stands on a dimmed clip, so it is a dark surface whatever appearance the rest of the app is
 in, and its text is white against that rather than following `labelColor`. The window is put into the
 dark appearance for the same reason, so that the buttons AppKit draws sit on the same surface.
 */
enum AboutPalette {
    static let text = Color.white
    static let secondaryText = Color.white.opacity(0.78)
    static let tertiaryText = Color.white.opacity(0.6)

    /// A line rather than text, so it answers to the eye instead of to a contrast ratio.
    static let separator = Color.white.opacity(0.18)

    /// What stands behind the content where no clip has been supplied. Dark enough on its own that the
    /// dimming above it changes little, so the panel reads the same either way.
    static let fallbackTop = Color(.sRGB, red: 0.09, green: 0.10, blue: 0.13)
    static let fallbackBottom = Color(.sRGB, red: 0.02, green: 0.02, blue: 0.04)
}
