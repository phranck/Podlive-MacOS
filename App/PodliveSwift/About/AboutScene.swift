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
 The whole of the About panel: the background, whichever page is showing, and the two buttons along the
 bottom.

 The page change is a push rather than a fade. The summary leaves towards the leading edge and comes
 back from it, whilst the acknowledgements arrive from the trailing edge and leave that way again, which
 is the movement a navigation stack makes and the reason somebody knows which way they just went.
 */
struct AboutScene: View {
    let player: AVQueuePlayer?
    let close: () -> Void

    @State private var page: AboutPage = .summary

    var body: some View {
        ZStack {
            AboutBackgroundView(player: player)

            VStack(spacing: 0) {
                AboutPageContainer(page: page)
                AboutButtonBar(page: $page, close: close)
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

private struct AboutButtonBar: View {
    @Binding var page: AboutPage
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(AboutPalette.separator)
                .frame(height: AboutMetrics.separatorHeight)

            HStack(spacing: AboutMetrics.gapSmall) {
                Button(leadingButtonTitle) {
                    turnThePage()
                }

                Spacer(minLength: 0)

                Button("OK") {
                    close()
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.horizontal, AboutMetrics.horizontalInset)
            .padding(.vertical, AboutMetrics.bottomInset)
        }
    }
}

private extension AboutButtonBar {
    /// The left button says where it goes rather than where it is, so it reads as Acknowledgements on
    /// the way in and as Back on the way out.
    var leadingButtonTitle: LocalizedStringKey {
        page == .summary ? "Acknowledgements" : "Back"
    }

    func turnThePage() {
        withAnimation(.easeInOut(duration: AboutMetrics.pageTransitionDuration)) {
            page = (page == .summary ? .acknowledgements : .summary)
        }
    }
}
