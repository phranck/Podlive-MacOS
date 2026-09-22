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

    /// Wider than it is tall, because the panel reads as two columns: what the app is beside the story
    /// of how it came about.
    static let windowSize = CGSize(width: 800, height: 500)

    // MARK: - Layout

    static let logoSize: CGFloat = 112

    /// The column down the left, which holds the icon, the version, the projects and the button. Wide
    /// enough for the copyright to sit on two lines rather than three, and no wider, because what is
    /// left over is where the reading happens.
    static let sidebarWidth: CGFloat = 300

    static let columnGap: CGFloat = 28

    static let horizontalInset: CGFloat = 32
    static let verticalInset: CGFloat = 28

    static let gapTight: CGFloat = 6
    static let gapSmall: CGFloat = 12
    static let gapMedium: CGFloat = 24
    static let gapLarge: CGFloat = 32

    static let separatorHeight: CGFloat = 1

    // MARK: - Type

    static let headingSize: CGFloat = 17
    static let bodySize: CGFloat = 15
    static let captionSize: CGFloat = 13

    // MARK: - Shadow

    /**
     The shadow the content casts on the clip.

     This is what carries legibility, rather than the wash below. A shadow darkens only what sits
     directly behind a glyph, whilst dimming darkens the whole picture to protect the few square
     centimetres that hold text, so trading one for the other buys a brighter clip at no cost to
     reading it.

     The icon takes the same shadow at a larger radius, which is what lifts it off the picture instead
     of leaving it pasted on.
     */
    static let shadowOpacity: Double = 0.45
    static let textShadowRadius: CGFloat = 4
    static let textShadowOffset: CGFloat = 1
    static let logoShadowRadius: CGFloat = 16
    static let logoShadowOffset: CGFloat = 8

    // MARK: - Motion

    /// Long enough to read as a push and short enough not to be in the way of a second click.
    static let pageTransitionDuration: TimeInterval = 0.32

    // MARK: - Background

    /// How much black sits between the clip and the content.
    ///
    /// Low enough to leave the clip plainly visible, because the shadow under the text is what makes
    /// the text readable rather than this. On the wash alone the brightest pixel of the clip would
    /// leave white text at 2.5:1, under WCAG's 4.5:1 floor for normal text; with the shadow the same
    /// pixel leaves it at 7.3:1, because a shadow darkens what lies directly behind a glyph instead of
    /// darkening the picture.
    ///
    /// What sets this figure is not the white text but the copyright, which is the one line drawn down
    /// from full strength. Against the brightest pixel of this clip it stands at 4.6:1, so it is the
    /// first thing to fall through the floor as the dimming comes down. A brighter clip wants the
    /// figure taken again rather than kept.
    static let backgroundDimming: Double = 0.34

    /// The clip runs at a third of the speed it was filmed at, which is what makes it read as a
    /// backdrop rather than as something happening. `AVPlayer` takes this as its rate, where 1 is that
    /// original speed.
    static let backgroundPlaybackRate: Float = 1.0 / 3.0
}

/**
 The colours the About panel draws in.

 The panel stands on a dimmed clip, so it is a dark surface whatever appearance the rest of the app is
 in, and its text is white against that rather than following `labelColor`. The window is put into the
 dark appearance for the same reason, so that the buttons AppKit draws sit on the same surface.

 The three weights of white stay close together, because over a moving picture a line faded far down
 disappears into whichever frame is brightest. What separates a heading from a caption here is size and
 weight, and opacity only finishes the job.
 */
enum AboutPalette {
    /// Every piece of text in the panel, at full strength. Over a moving picture a faded line
    /// disappears into whichever frame is brightest, so what separates a heading from a caption here is
    /// size and weight rather than how far the white is drawn down.
    static let text = Color.white

    /// The copyright, and nothing else. It is the one line that is meant to be read once and then to
    /// stop asking for attention, so it is the one line drawn down. It is also what sets
    /// `AboutMetrics.backgroundDimming`, because it runs out of contrast before anything else does.
    static let dimmedText = Color.white.opacity(0.70)

    /// A line rather than text, so it answers to the eye instead of to a contrast ratio.
    static let separator = Color.white.opacity(0.24)

    /// What stands behind the content where no clip has been supplied. Dark enough on its own that the
    /// dimming above it changes little, so the panel reads the same either way.
    static let fallbackTop = Color(.sRGB, red: 0.09, green: 0.10, blue: 0.13)
    static let fallbackBottom = Color(.sRGB, red: 0.02, green: 0.02, blue: 0.04)
}

// MARK: - Shadow

extension View {
    /// The shadow the panel's content casts on the clip behind it. Applied to a whole page rather than
    /// to each line, so every glyph carries it and no line is forgotten.
    func aboutContentShadow() -> some View {
        shadow(color: .black.opacity(AboutMetrics.shadowOpacity),
               radius: AboutMetrics.textShadowRadius,
               y: AboutMetrics.textShadowOffset)
    }

    /// The same shadow at the radius the app icon wants. Wider and further down, because the icon is
    /// large enough that a text shadow would read as an outline around it rather than as height.
    func aboutLogoShadow() -> some View {
        shadow(color: .black.opacity(AboutMetrics.shadowOpacity),
               radius: AboutMetrics.logoShadowRadius,
               y: AboutMetrics.logoShadowOffset)
    }
}
