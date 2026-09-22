//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import AVFoundation
import AVKit
import SwiftUI

/**
 What stands behind everything else in the About panel.

 Three layers, bottom to top: a dark surface, the clip where one ships with the app, and the dimming
 that makes white text legible over a moving picture. Without a clip the dark surface is what remains,
 which is why it is dark enough on its own to carry the same text.
 */
struct AboutBackgroundView: View {
    let player: AVQueuePlayer?

    var body: some View {
        ZStack {
            LinearGradient(colors: [AboutPalette.fallbackTop, AboutPalette.fallbackBottom],
                           startPoint: .top,
                           endPoint: .bottom)

            if let player {
                AboutVideoSurface(player: player)
            }

            Color.black.opacity(AboutMetrics.backgroundDimming)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - The clip

/// Draws the player's picture, cropped to fill the panel rather than letterboxed inside it.
private struct AboutVideoSurface: NSViewRepresentable {
    let player: AVQueuePlayer

    func makeNSView(context: Context) -> AboutVideoLayerView {
        AboutVideoLayerView(player: player)
    }

    func updateNSView(_ nsView: AboutVideoLayerView, context: Context) {}
}

/**
 A view whose backing layer is the player's own.

 `AVPlayerLayer` as the backing layer rather than as a sublayer means AppKit resizes it with the view,
 so there is no layout pass here to keep the two in step.
 */
final class AboutVideoLayerView: NSView {
    private let player: AVQueuePlayer

    init(player: AVQueuePlayer) {
        self.player = player
        super.init(frame: .zero)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used: this view is built in code")
    }

    override func makeBackingLayer() -> CALayer {
        let playerLayer = AVPlayerLayer(player: player)
        playerLayer.videoGravity = .resizeAspectFill

        return playerLayer
    }
}
