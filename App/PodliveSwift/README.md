# PodliveSwift

Everything in this folder is Swift, and most of it is SwiftUI. Everything in `../Podlive` is the Objective-C application Podlive grew up as. New work belongs here, and the two folders are kept apart on purpose so that a glance at the project says which half a file belongs to.

Both halves compile into the one `Podlive` target. The separation is in the source tree and in the direction things are allowed to point, not in a second binary.

## The boundary

This folder does not reach into the Objective-C side. The target has no bridging header, so nothing in `../Podlive` is visible from here at all. That is the point: a screen built here states what it needs and is handed it, instead of reaching across for a manager, a category or a singleton.

The Objective-C side reaches this one through the header the Swift compiler generates for the target, `Podlive-Swift.h`. A type that has to be reachable from there is `public` and `@objc`, and carries the project's Objective-C prefix, so `AboutWindowController` arrives on that side as `LWAboutWindowController`. `public` is what actually puts it into that header, which makes the keyword mean one thing in this folder: the other half reaches this. Everything else stays internal and carries no prefix, because Swift already namespaces it by module.

There are four such types today, `LWPodliveFont`, `LWAboutWindowController`, `LWFeedCoverResolver` and `LWCoverTransparency`, and a fifth wants a reason.

## Where a shared value lives

Where both halves need the same value, it is declared here and read from there. `PodliveFont` holds the names of the app's typeface and `NSFont+Podlive.m` answers its class methods from it, so the three font names exist once rather than once per language.

## Layout

`Design` holds what several screens share. Below that comes one folder per screen or feature, holding its views, its window controller and the data it puts on screen.
