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

    /// Larger than the panel `orderFrontStandardAboutPanel:` puts up, because this one carries a
    /// description, a list of projects and a moving picture behind all of it, and no larger than that
    /// content needs.
    static let windowSize = CGSize(width: 520, height: 540)

    // MARK: - Layout

    static let logoSize: CGFloat = 112

    /// Running text is held short of the window's width, so a line stays short enough to take in at a
    /// glance.
    static let columnWidth: CGFloat = 400

    static let horizontalInset: CGFloat = 40
    static let topInset: CGFloat = 36
    static let bottomInset: CGFloat = 20

    static let gapTight: CGFloat = 6
    static let gapSmall: CGFloat = 12
    static let gapMedium: CGFloat = 24
    static let gapLarge: CGFloat = 32

    static let separatorHeight: CGFloat = 1

    // MARK: - Type

    static let headingSize: CGFloat = 17
    static let bodySize: CGFloat = 15
    static let captionSize: CGFloat = 13

    // MARK: - Motion

    /// Long enough to read as a push and short enough not to be in the way of a second click.
    static let pageTransitionDuration: TimeInterval = 0.32

    // MARK: - Background

    /// How much black sits between the clip and the content.
    ///
    /// Measured against the clip that ships rather than chosen by eye. At this setting the brightest
    /// pixel anywhere in the clip still leaves white text at 5.4:1, the secondary weight at 4.9:1 and
    /// the tertiary one at 4.5:1, which is WCAG's floor for normal text. That brightest pixel is the
    /// microphone capsule in the upper third, which is exactly where the version and the copyright sit,
    /// so this figure is set by them rather than by an average.
    ///
    /// Hierarchy in this panel comes from size and weight rather than from fading text out, because
    /// opacity is what runs out of contrast first over a moving picture. A different clip wants the
    /// figures taken again rather than this one kept.
    static let backgroundDimming: Double = 0.42

    /// The clip runs below the speed it was filmed at, which is what makes it read as a backdrop rather
    /// than as something happening. `AVPlayer` takes this as its rate, where 1 is that original speed.
    static let backgroundPlaybackRate: Float = 0.5
}

/**
 The colours the About panel draws in.

 The panel stands on a dimmed clip, so it is a dark surface whatever appearance the rest of the app is
 in, and its text is white against that rather than following `labelColor`. The window is put into the
 dark appearance for the same reason, so that the buttons AppKit draws sit on the same surface.

 The three weights of white are close together on purpose. Over a still background a quiet line can be
 faded out; over a moving one it disappears into whichever frame is brightest, so what separates a
 heading from a caption here is size and weight, and opacity only finishes the job.
 */
enum AboutPalette {
    static let text = Color.white
    static let secondaryText = Color.white.opacity(0.92)
    static let tertiaryText = Color.white.opacity(0.86)

    /// A line rather than text, so it answers to the eye instead of to a contrast ratio.
    static let separator = Color.white.opacity(0.24)

    /// What stands behind the content where no clip has been supplied. Dark enough on its own that the
    /// dimming above it changes little, so the panel reads the same either way.
    static let fallbackTop = Color(.sRGB, red: 0.09, green: 0.10, blue: 0.13)
    static let fallbackBottom = Color(.sRGB, red: 0.02, green: 0.02, blue: 0.04)
}
