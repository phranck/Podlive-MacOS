//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import AVFoundation
import SwiftUI

/// Which of the panel's two pages is showing.
enum AboutPage {
    case summary
    case acknowledgements
}

/**
 The whole of the About panel: the background, whichever page is showing, and the one button along the
 bottom.

 The page change is a push rather than a fade. The summary leaves towards the leading edge and comes
 back from it, whilst the acknowledgements arrive from the trailing edge and leave that way again, which
 is the movement a navigation stack makes and the reason somebody knows which way they just went.
 */
struct AboutScene: View {
    let player: AVQueuePlayer?

    @State private var page: AboutPage = .summary

    var body: some View {
        ZStack {
            AboutBackgroundView(player: player)

            VStack(spacing: 0) {
                AboutPageContainer(page: page)
                AboutPageButton(page: $page)
            }
        }
        .frame(width: AboutMetrics.windowSize.width, height: AboutMetrics.windowSize.height)
    }
}

// MARK: - The pages

private struct AboutPageContainer: View {
    let page: AboutPage

    var body: some View {
        ZStack {
            if page == .summary {
                AboutSummaryPage()
                    .transition(.move(edge: .leading))
            } else {
                AboutAcknowledgementsPage()
                    .transition(.move(edge: .trailing))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
}

// MARK: - The buttons

/**
 The one control along the bottom, centred.

 There is no OK beside it and no rule above it. The panel is closed the way any window is, with its own
 close button, with Escape, or with Command W, so a button that only repeats that would take up the
 middle of the row where this one belongs.
 */
private struct AboutPageButton: View {
    @Binding var page: AboutPage

    var body: some View {
        Button(title) {
            turnThePage()
        }
        .controlSize(.large)
        .padding(.horizontal, AboutMetrics.horizontalInset)
        .padding(.vertical, AboutMetrics.bottomInset)
    }
}

private extension AboutPageButton {
    /// It says where it goes rather than where it is, so it reads as Acknowledgements on the way in and
    /// as Back on the way out.
    var title: LocalizedStringKey {
        page == .summary ? "Acknowledgements" : "Back"
    }

    func turnThePage() {
        withAnimation(.easeInOut(duration: AboutMetrics.pageTransitionDuration)) {
            page = (page == .summary ? .acknowledgements : .summary)
        }
    }
}
