//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import AppKit
import SwiftUI

/**
 The column down the left of the panel: the app icon, which version this is, what else phranck builds,
 and the button that turns the page beside it.

 It stays put whilst the column to its right changes, which is what makes the change read as turning a
 page rather than as opening a different window.
 */
struct AboutSidebar: View {
    @Binding var page: AboutPage

    var body: some View {
        VStack(spacing: AboutMetrics.gapLarge) {
            AboutIdentityView()
            AboutProjectsView()

            Spacer(minLength: AboutMetrics.gapLarge)

            AboutPageButton(page: $page)
        }
        .frame(width: AboutMetrics.sidebarWidth, alignment: .top)
        .aboutContentShadow()
    }
}

// MARK: - Identity

/// The app icon with the version and the copyright underneath it, which is the one block a person
/// opens this panel to read.
private struct AboutIdentityView: View {
    var body: some View {
        VStack(spacing: AboutMetrics.gapSmall) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: AboutMetrics.logoSize, height: AboutMetrics.logoSize)
                .aboutLogoShadow()
                .accessibilityHidden(true)

            VStack(spacing: AboutMetrics.gapTight) {
                Text(AboutContent.versionLine)
                    .font(.podliveMedium(AboutMetrics.captionSize))
                    .foregroundStyle(AboutPalette.secondaryText)

                AboutCopyrightView()
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The copyright, over two lines. Two views rather than one string with a break in it, because a break
/// inside a string is advice a layout may ignore, whilst two views cannot end up on one line.
private struct AboutCopyrightView: View {
    var body: some View {
        VStack(spacing: 2) {
            Text(AboutContent.copyright)
            Text(AboutContent.rightsReserved)
        }
        .font(.podliveRegular(AboutMetrics.captionSize))
        .foregroundStyle(AboutPalette.tertiaryText)
        .multilineTextAlignment(.center)
    }
}

// MARK: - Other projects

private struct AboutProjectsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AboutMetrics.gapSmall) {
            AboutSectionHeading(title: "Other Projects")

            if AboutContent.projects.isEmpty {
                AboutProjectsPlaceholder()
            } else {
                ForEach(AboutContent.projects) { project in
                    AboutProjectRow(project: project)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What stands in the list until phranck says which of his projects belong in it. `AboutContent.projects`
/// is the whole of that decision, and filling it in takes this line off the screen.
private struct AboutProjectsPlaceholder: View {
    var body: some View {
        Text("Other projects will be listed here.")
            .font(.podliveRegular(AboutMetrics.bodySize))
            .foregroundStyle(AboutPalette.tertiaryText)
    }
}

private struct AboutProjectRow: View {
    let project: AboutProject

    var body: some View {
        Link(destination: project.url) {
            VStack(alignment: .leading, spacing: 2) {
                Text(project.name)
                    .font(.podliveMedium(AboutMetrics.bodySize))
                    .foregroundStyle(AboutPalette.text)

                Text(project.summary)
                    .font(.podliveRegular(AboutMetrics.captionSize))
                    .foregroundStyle(AboutPalette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .help(project.url.absoluteString)
    }
}
