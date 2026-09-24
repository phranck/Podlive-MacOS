# AppKit Liquid Glass on macOS 26/27: why `NSGlassEffectView` renders flat

## What was already measured here

A bare `NSGlassEffectView` (declared in `AppKit/NSGlassEffectView.h`, macOS 26+) was placed in a borderless, transparent, floating `NSWindow`, with `cornerRadius` set and `style = NSGlassEffectViewStyleRegular`. Screen captures of the real window, read pixel by pixel, showed:

- It renders and it samples what is behind it. Over a dark desktop the body reads (41,42,43) against (21,23,25) outside. Over a colourful gradient it reads (88,80,61) against (184,171,127) outside.
- Setting `contentView` to an empty `NSView` changes nothing: the edge and the body are identical with and without it.
- The edge is always one dark pixel line and then a flat body. No bright rim, no specular highlight, no refraction band, on either background.

macOS 27's own Control Centre cards visibly carry that rim and the refraction, and so do glass surfaces in Apple's own apps. The rest of this note answers why, from Apple's own sources first and third-party evidence second.

## The primary source: the macOS 27 SDK header

This machine has Xcode 27.0 (build 27A266a) installed, with SDKs `MacOSX.sdk`, `MacOSX27.0.sdk`, `MacOSX27.sdk`. The header at `AppKit.framework/Versions/C/Headers/NSGlassEffectView.h` in `MacOSX27.0.sdk` is the full, unabridged public surface of the class. Confidence: Apple, primary, verified directly against the installed SDK.

```objc
typedef NS_ENUM(NSInteger, NSGlassEffectViewStyle) {
    NSGlassEffectViewStyleRegular,
    NSGlassEffectViewStyleClear
} API_AVAILABLE(macos(26.0));

API_AVAILABLE(macos(26.0))
@interface NSGlassEffectView: NSView
@property (nullable, strong) __kindof NSView *contentView;
@property CGFloat cornerRadius;
@property (nullable, copy) NSColor *tintColor;
@property NSGlassEffectViewStyle style;
@property BOOL effectIsInteractive API_AVAILABLE(macos(27.0));
@end

API_AVAILABLE(macos(26.0))
@interface NSGlassEffectContainerView: NSView
@property (nullable, strong) __kindof NSView *contentView;
@property CGFloat spacing;
@end
```

Three facts follow directly from this header, with nothing left to infer:

1. **There is no rim, edge, refraction, frost, opacity, sheen, or highlight property anywhere on either class.** The entire public surface is `contentView`, `cornerRadius`, `tintColor`, `style`, and, from macOS 27 only, `effectIsInteractive`. Whatever produces a visible rim is not a switch on this object.
2. **`effectIsInteractive` is genuinely macOS 27.0+, not macOS 26.** The header carries its own `API_AVAILABLE(macos(27.0))`, distinct from the class's own `macos(26.0)`, confirmed directly in the shipped header rather than inferred from third-party reports.
3. **`style` only has two public cases**, `Regular` and `Clear`. Nothing named `ControlCenter` or similar exists in the public header (see the private-styles finding under Question 5).

## Question 1: what produces the rim and the refracted edge

**It is not a property that is off by default, and it is not `NSGlassEffectContainerView`.** The container's only job, per Apple, is merging nearby glass shapes into one sampling pass; it does not add a rim to a single view that lacks one. Source: WWDC25 session 310, "Build an AppKit app with the new design", ~17:30, Apple, primary: "The Liquid Glass material reflects and refracts light, picking color from nearby content. To create this effect, the glass material samples content from an area larger than itself." [Session video](https://developer.apple.com/videos/play/wwdc2025/310/)

**The best-supported explanation is geometric: the glass needs real backdrop area beyond its own edge to bend into the rim, and a transparent window that is sized flush with the glass view has none.** This is not stated by Apple in so many words, but it follows directly from the sentence above (the glass samples "an area larger than itself") and it was independently measured by a third-party developer building a real shipping feature. Confidence: third party, first-hand, well-documented; treat as a strong working hypothesis rather than a confirmed platform rule.

Source: [rossshannon/StarBar, pull request #9](https://github.com/rossshannon/StarBar/pull/9), a Growl-style announcement strip for a floating panel. Quoted verbatim from the PR body:

> "Glass needs a rim. A square-cornered band showed no lensing at all and read as another blur. The glass view is now inset 16 points from each side and hangs one corner radius below the strip, so its top corners round and lens while the bottom corners stay below the screen edge... The window must extend past the glass, or the rim shows no refraction. Liquid Glass bends what lies just outside its edge into its rim, and a window's backdrop stops at the window. With the panel's top flush with the glass's top, the straight edge showed no lensing at all while the corners, with window either side of them, did; the effect looked like frosting. The panel now has 48 points (scaled) of empty window above the strip... and the top edge bends what crosses it."

This matches the measurement in this project closely: a window sized to fit the glass view, with no transparent margin around it, is exactly the "flush" case StarBar found produces no lensing at all. The same PR independently confirms the two facts already measured here:

> "`NSGlassEffectView`'s whole public surface is `style`, `tintColor`, `cornerRadius`, `contentView` and `effectIsInteractive`: there is no frost, opacity or refraction property, so those knobs are everything there is to turn."

> "A bare, untinted, empty `NSGlassEffectView` in a throwaway panel of the same shape looks identical to the strip, so nothing in StarBar's hierarchy adds to the frost."

That second line is an independent, third-party reproduction of this project's own finding that an empty `contentView` changes nothing.

A second, independent production codebase reaches the same practical conclusion by a different route: it does not rely on the native rim at all. `PluginPaletteNativeGlass`, the `NSGlassEffectView` wrapper used by the Command Palette and Clipboard History panels in [ggbond268/MacTools](https://github.com/ggbond268/MacTools) (verified from the live file `Sources/MacToolsPluginKit/PluginPaletteComponents.swift` via `gh api`), creates a bare glass view with only `style`, `cornerRadius`, and an **empty** `contentView = NSView()`, then draws its own edge on top:

```swift
Group {
    ...
    PluginPaletteNativeGlass()
}
.overlay {
    shape.strokeBorder(
        contrast == .increased ? Color.primary : Color(nsColor: .separatorColor),
        lineWidth: contrast == .increased ? 1.5 : 0.5
    )
}
```

The comment on the wrapper reads: "An AppKit backdrop preserves pointer dragging in transparent borderless panels. Keep the hosted input/content views outside this background." Nothing in this file relies on `NSGlassEffectView` to draw a visible boundary; the `strokeBorder` overlay is unconditional. Confidence: third party, verified against the live source file, strong circumstantial evidence that even an experienced AppKit/SwiftUI codebase does not trust the bare view to produce a legible edge on its own, at least not reliably enough to skip drawing one.

**Whether Control Centre's own rim comes from a genuinely different code path (private `NSGlassEffectView.Style` case, or something only WindowServer/Apple's own process reaches) is answered under Question 5.** No public API confirms this directly; see that section for the private-style evidence.

## Question 2: does SwiftUI's `glassEffect(_:in:)` render the rim where `NSGlassEffectView` does not

**Apple's own SwiftUI article does not claim glassEffect renders a rim that AppKit's view does not.** Both are described with the same underlying material and the same sampling behaviour; SwiftUI adds container-level morphing (`GlassEffectContainer`, `glassEffectUnion`, `glassEffectID`) that AppKit's `NSGlassEffectContainerView` does not expose at the same level of abstraction (transition types, matched-geometry morphing). Source: [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), Apple, primary.

There is no first-hand pixel measurement in this research comparing a `glassEffect(.regular)` capsule to the AppKit `NSGlassEffectView` under the same geometric conditions (same window flushness, same corner radius, same backdrop). **This is an open question.** Given that Question 1's best explanation is geometric (backdrop margin, not a missing property), and SwiftUI's `Glass` type has exactly the same restricted public surface as AppKit's (`regular`, `clear`, `identity`, `.tint(_:)`, `.interactive(_:)`, confirmed against `SwiftUICore.swiftinterface` in the macOS 27 SDK, no rim/refraction case), the reasonable inference is that a SwiftUI capsule placed flush against its own window edge would show the same flat result. This is inference, not measurement, and is flagged as such.

One verified platform asymmetry, from the SDK itself: SwiftUI's `Glass.interactive(_:)` has been available since **macOS 26.0** (`@available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *)` in `SwiftUICore.swiftinterface`), a full OS generation before AppKit's `NSGlassEffectView.effectIsInteractive`, which is macOS 27.0 only per the header above. Confidence: Apple, primary, verified directly against the SDK swiftinterface file.

**Whether hosting a SwiftUI view in `NSHostingView` purely for the glass material is what people actually ship: yes, confirmed by two independent production codebases, though with an explicit caveat about window dragging.**

- [ggbond268/MacTools PR #426](https://github.com/ggbond268/MacTools/pull/426) does the opposite of what the question suggests: it deliberately keeps the glass **native (`NSGlassEffectView` via `NSViewRepresentable`)** rather than SwiftUI's `glassEffect`, specifically because of a pointer-dragging problem. The code comment states: "An AppKit backdrop preserves pointer dragging in transparent borderless panels." The PR description independently confirms: "The AppKit bridge passed native pointer tests for both panels; the initial SwiftUI glass approach had prevented Command Palette dragging." So in this shipping app, SwiftUI's `glassEffect` inside a borderless panel broke window dragging, and switching the backdrop to `NSGlassEffectView` fixed it. This is evidence against routinely using SwiftUI purely for the material in a draggable borderless panel, at least without separately handling drag.
- The same codebase still hosts most of its panel UI (search field, rows, buttons) as SwiftUI inside `NSHostingView`, wrapped in a small custom `NSView` subclass (`CommandPaletteHostingContainer`) specifically to avoid `NSHostingView`'s own safe-area and sizing behaviour leaking into the window: "Keep the window frame owned by AppKit, as in Clipboard History. A top-level NSHostingView can introduce window-level layout and safe-area treatment in addition to the palette's own rounded surface."
- The Hacking with Swift forum confirms the reverse pattern (SwiftUI `.glassEffect()` inside an `NSHostingView` hosted by an `NSPanel`) is something people do ship, but with an unresolved problem: [glassEffect in floating window/panel](https://www.hackingwithswift.com/forums/swiftui/glasseffect-in-floating-window-panel/30067), third party, two independent reports, no fix found in the visible thread. Quoted: "the glass effect turns into a simple blur when the app is not focused." This is relevant to Question 3.

## Question 3: does the rim depend on the window

**Transparent versus opaque, and how far the window extends past the glass: yes, per the StarBar finding above.** A window whose transparent backdrop stops exactly at the glass view's edge produces no lensing at that edge; a window with margin beyond the glass does. Confidence: third party, first-hand, not confirmed by Apple in these words, but consistent with Apple's own "samples content from an area larger than itself" (session 310).

**Key state: plausibly yes, unresolved.** Two independent developers report SwiftUI's `.glassEffect()` degrading to a plain blur when its hosting `NSPanel` is not focused/key (`styleMask: [.titled, .nonactivatingPanel]`, `hidesOnDeactivate = false`, `level = .floating`): [Hacking with Swift forum thread](https://www.hackingwithswift.com/forums/swiftui/glasseffect-in-floating-window-panel/30067), third party, unresolved, no Apple response found. This is about SwiftUI's modifier rather than `NSGlassEffectView` directly, so it does not transfer automatically, but AppKit's older `NSVisualEffectView` has exactly this kind of active/inactive dependency, and StarBar's own PR notes the same trap for its blur fallback: "The blur's `state` must be `.active`. The default follows the window's active state, and this panel is never key or active, so the blur silently switches off otherwise." Whether `NSGlassEffectView` has an equivalent undocumented key-state dependency was not found stated anywhere, Apple or third party, and is an open question worth testing directly (make the window key and re-measure).

**Shadow: no evidence either way was found that a window's `hasShadow` affects the glass render itself.** The MacTools PR toggles `panel.hasShadow` from `true` to `false`, but the stated reason is purely cosmetic, to avoid a second shadow outline around transparent padding, not because it changes how the glass renders: "Both entry points use the same shadow around the visible surface. A second window shadow would outline the transparent outer padding." (Verified from the live diff via `gh pr diff 426 --repo ggbond268/MacTools`.)

**Panel versus window: no distinction found.** Nothing in the header, the WWDC session, or any third-party source treats `NSPanel` differently from `NSWindow` for glass rendering purposes. The StarBar and MacTools examples both use panels; the underlying mechanism (backdrop area, key state) would apply identically to a plain `NSWindow`.

**A separate, confirmed bug affects moving windows on macOS 26.2 specifically:** a developer reports that in a borderless, transparent, floating (`NSWindowCollectionBehaviorCanJoinAllSpaces`) window with custom drag handling (`movable = NO`, manual `mouseDown`/`mouseDragged`), the glass backdrop is cached and does not update when the window moves or when another window is dragged underneath it, on macOS 26.2 specifically (26.0 and 26.1 were fine). Setting `movable`/`movableByWindowBackground` to `YES` fixes updates when the window itself moves, but not when other windows move underneath it. Source: [Apple Developer Forums thread 810314](https://developer.apple.com/forums/thread/810314), reported December 2025, zero replies, no Apple staff response as of this research. Confidence: third party, unconfirmed, unresolved, but directly relevant if this project's window uses custom drag handling.

## Question 4: does it depend on real content, `effectIsInteractive`, size, or corner radius

**Content: no, confirmed twice independently.** This project's own measurement (empty `NSView` as `contentView` changes nothing) is reproduced by StarBar's PR #9 ("A bare, untinted, empty `NSGlassEffectView` in a throwaway panel of the same shape looks identical to the strip") and by MacTools' `PluginPaletteNativeGlass`, which ships with `view.contentView = NSView()`, an intentionally empty content view, in production. Confidence: high, third party, but converging from three independent sources including this project's own.

**`effectIsInteractive`: not the answer to the missing rim.** Per the header, it is macOS 27.0+, defaults to `NO`, and its documented purpose is narrower than a rim: "Enables interactive glass behavior, which adds a visual response to user interactions... This should be enabled for glass that is used as the background for interactive controls or when used as the container of interactive controls." (Apple, primary, from the header.) It governs a response to pointer/touch interaction, not a static rim that should be visible at rest. No source found claims it adds the baseline edge highlight.

**Size and corner radius: size is confirmed by Apple to change the material's rendering intensity, though not documented down to a threshold.** Source: WWDC25 session 219, "Meet Liquid Glass", ~6:00, Apple, primary: "When glass flexes and morphs to larger sizes... its material characteristics change to simulate a thicker, more substantial material. It casts deeper, richer shadows, has more pronounced lensing and refraction effects, and a softer scattering of light." [Session video](https://developer.apple.com/videos/play/wwdc2025/219/) This describes SwiftUI's adaptive glass in general terms (menus, sidebars) rather than `NSGlassEffectView` specifically, and gives no numeric size threshold, so whether the glass in this project's measurement was simply too small to lens is untested. StarBar's finding (Question 1) points at backdrop margin rather than the glass's own size as the operative variable, since their fix was adding empty window space around the glass, not enlarging the glass itself. Both factors are plausibly independent contributors; only the backdrop-margin one has direct empirical support.

**Corner radius:** no source, Apple or third party, ties corner radius itself to whether the rim appears at all. StarBar changed corner radius as part of their visual tuning (settled on 8pt via a sampler grid) but their diagnosis of the "no lensing" defect was the window-flush problem, not the radius value.

## Question 5: a working example that looks like Control Centre, and what it does differently

**No example was found, from anyone, of a plain AppKit floating or menu bar panel using only the public `NSGlassEffectView` API that visually matches Control Centre's own rim and refraction.** Every third-party example found either (a) draws its own edge/highlight on top of a bare glass view (MacTools), (b) relies on geometric backdrop margin to get a rim that is real but described as subtler than the system chrome (StarBar), or (c) reaches for private, undocumented API to get closer to system materials.

The clearest evidence that Control Centre itself does not use the public API surface: [Stapxs/liquid-glass-rs](https://github.com/Stapxs/liquid-glass-rs), a Rust crate wrapping `NSGlassEffectView` for Tauri windows, exposes a `GlassMaterialVariant` enum with far more cases than the public `style` property allows. Cross-checked against `docs.rs/window-vibrancy`, which documents the same enum (`NSGlassEffectViewStyle` in the `window-vibrancy` crate) with explicit raw values:

| Case | Raw value | Status |
|---|---|---|
| Regular | 0 | Public (matches the SDK header) |
| Clear | 1 | Public (matches the SDK header) |
| Dock | 2 | Private |
| AppIcons | 3 | Private |
| Widgets | 4 | Private |
| Text | 5 | Private |
| AvPlayer | 6 | Private |
| FaceTime | 7 | Private |
| **ControlCenter** | **8** | **Private** |
| NotificationCenter | 9 | Private |
| Monogram | 10 | Private |
| Bubbles | 11 | Private |
| Identity | 12 | Private |
| FocusBorder | 13 | Private |
| FocusPlatter | 14 | Private |
| Keyboard | 15 | Private |
| Sidebar | 16 | Private |
| AbuttedSidebar | 17 | Private |
| Inspector | 18 | Private |
| Control | 19 | Private |
| Loupe | 20 | Private |
| Slider | 21 | Private |
| Camera | 22 | Private |
| CartouchePopover | 23 | Private |

The crate's own disclaimer, quoted: "Note that only the first two variants Regular (0) and Clear (1) are officially supported... All other variants use private macOS APIs and may change or break at any time." Confirmed against the SDK header in this project: the public `NSGlassEffectViewStyle` enum in `MacOSX27.0.sdk` genuinely contains only `Regular` and `Clear`; every other case listed above is absent from the header and was found only through runtime introspection by third parties (`fsalinas26/qt-liquid-glass` notes these are "private `_variant` values discovered at runtime"). Confidence: third party for the enum values themselves (reverse-engineered, unstable, may not match the running OS build exactly), Apple/primary for the confirmation that they are absent from the public header. **This directly answers "something only Apple's own code reaches": a literal `ControlCenter` style constant exists at the ABI level and is not part of the public API.** Whether that private style is what actually produces the visible rim, as opposed to some other private mechanism, was not verified, since testing it means calling private API, which was out of scope for this research.

The closest thing to a genuine "looks like Control Centre" menu bar panel found was [tbuettgen/tiro, pull request #1](https://github.com/tbuettgen/tiro/pull/1): a menu bar app whose panel uses `NSGlassEffectView` on macOS 26+ with an `NSVisualEffectView` HUD-material fallback for macOS 12 to 15, theme-aware, with a settings toggle to disable it entirely. The PR description gives no detail on rim treatment, window flushness, or corner radius, so it cannot be confirmed whether it reproduces the rim or reads flat like this project's own measurement; the PR text does not discuss that aspect at all. This is a real shipping pattern for the window/panel architecture (native glass with a versioned fallback, a user-facing on/off switch) rather than a confirmed visual match.

## Summary table

| Question | Best answer | Confidence |
|---|---|---|
| What produces the rim | Backdrop area beyond the glass view's own edge, within the same window; the class has no rim/refraction property to switch on | Third party, first-hand (StarBar), consistent with Apple's "samples an area larger than itself" |
| SwiftUI `glassEffect` vs `NSGlassEffectView` rim | No evidence either renders a rim the other does not; same restricted public surface on both | Apple primary for the surface comparison, inference for equal flatness under the same geometry |
| NSHostingView purely for material, shipped | Yes, but SwiftUI glass in a borderless panel broke window dragging in one shipping app, which switched to native `NSGlassEffectView` instead | Third party, verified against live source |
| Window dependency: backdrop margin | Confirmed by direct measurement in a shipping app | Third party, first-hand |
| Window dependency: key/active state | Plausible, unresolved, not tested against `NSGlassEffectView` directly | Third party, open question |
| Window dependency: shadow | No effect found on the glass render itself | Third party, negative evidence only |
| Content requirement | None; empty content view renders identically | Confirmed independently three times, including this project's own measurement |
| `effectIsInteractive` | macOS 27.0+ only; governs interaction feedback, not the baseline rim | Apple primary (SDK header) |
| Size / corner radius | Apple confirms size changes lensing intensity for SwiftUI's adaptive glass in general; no numeric threshold found; corner radius not tied to rim presence by any source | Apple primary (general), open for `NSGlassEffectView` specifically |
| Control Centre's own material | Uses at least one private `NSGlassEffectView.Style` case (`ControlCenter`, raw value 8) absent from the public header | Third party for the enum, Apple primary for its absence from the public API |
| A working Control-Centre-like AppKit example | Not found; every real example either draws its own edge or has unconfirmed visual fidelity | Open |

## Open questions, stated plainly

- Whether enlarging this project's window so the glass view sits inset from the window edges (StarBar's fix) actually produces the rim here was not tested in this research; it is the most actionable next step.
- Whether the window's key/active state affects `NSGlassEffectView` specifically (as opposed to the SwiftUI `.glassEffect()` reports) is unverified in either direction.
- Whether the private `ControlCenter` glass style, or some other private mechanism entirely, is what produces Control Centre's specific rim was not verified; doing so would require calling private API.
- No Apple engineer or DTS response confirming or denying any of the above was found on the Apple Developer Forums or in Feedback Assistant-adjacent public writing.
