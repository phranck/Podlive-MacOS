//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import SwiftUI

/// The page the Acknowledgements button pushes in: who worked on Podlive, what it ships that somebody
/// else wrote, and the typeface it is set in.
struct AboutAcknowledgementsPage: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AboutMetrics.gapLarge) {
                AboutPeopleSection()
                AboutComponentsSection()
                AboutTypefaceSection()
            }
            .padding(.top, AboutMetrics.topInset)
            .padding(.horizontal, AboutMetrics.horizontalInset)
            .padding(.bottom, AboutMetrics.gapLarge)
            .frame(maxWidth: .infinity, alignment: .leading)
            .aboutContentShadow()
        }
        .scrollContentBackground(.hidden)
    }
}

// MARK: - The people

private struct AboutPeopleSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AboutMetrics.gapSmall) {
            AboutSectionHeading(title: "Handcrafted by")

            ForEach(AboutContent.people) { person in
                AboutPersonRow(person: person)
            }
        }
    }
}

private struct AboutPersonRow: View {
    let person: AboutPerson

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(person.name)
                .font(.podliveMedium(AboutMetrics.bodySize))
                .foregroundStyle(AboutPalette.text)

            Text(person.affiliation)
                .font(.podliveRegular(AboutMetrics.captionSize))
                .foregroundStyle(AboutPalette.secondaryText)
        }
    }
}

// MARK: - The components

private struct AboutComponentsSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AboutMetrics.gapSmall) {
            AboutSectionHeading(title: "Software by Others")

            ForEach(AboutContent.components) { component in
                AboutComponentRow(component: component)
            }
        }
    }
}

// MARK: - The typeface

private struct AboutTypefaceSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: AboutMetrics.gapSmall) {
            AboutSectionHeading(title: "Typeface")

            AboutComponentRow(component: AboutContent.typeface)
        }
    }
}

// MARK: - A component

/// One third-party component. A component that arrives inside another one is set a step in, so the
/// three libraries that come with PlayableAirplay read as belonging to it rather than as further
/// entries beside it.
private struct AboutComponentRow: View {
    let component: AboutComponent

    var body: some View {
        AboutComponentLink(component: component)
            .padding(.leading, component.isNested ? AboutMetrics.gapMedium : 0)
    }
}

/// Makes the row openable where the component states where it lives, and leaves it as plain text where
/// it does not.
private struct AboutComponentLink: View {
    let component: AboutComponent

    var body: some View {
        if let url = component.url {
            Link(destination: url) {
                AboutComponentLabel(component: component)
            }
            .help(url.absoluteString)
        } else {
            AboutComponentLabel(component: component)
        }
    }
}

private struct AboutComponentLabel: View {
    let component: AboutComponent

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(component.name)
                .font(.podliveMedium(AboutMetrics.bodySize))
                .foregroundStyle(AboutPalette.text)

            Text(verbatim: "\(component.author) · \(component.licence)")
                .font(.podliveRegular(AboutMetrics.captionSize))
                .foregroundStyle(AboutPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
