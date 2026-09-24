# Podlive for macOS
### Developer Notes

Everything below applies to `App/Podlive`, which is the Objective-C half of the app. The Swift and SwiftUI half lives in `App/PodliveSwift` and follows the rules in [its own README](App/PodliveSwift/README.md).

#### 0. A build you run yourself is a Debug build

**Anything put into `~/Applications` to try out is built with the Debug configuration. Never Release.**

`LWBackendSwitch.isStaging` switches on `#if DEBUG` and nothing else, so Debug reaches the staging backend and Release reaches the live one. A Release build started on a development machine registers a push installation, saves the current user and subscribes to the realtime channel, all against the podcasts and accounts that people actually use.

The two are easy to mistake for one another, because size does not tell them apart. Xcode puts the Debug code in `Contents/MacOS/Podlive.debug.dylib` and leaves a stub of a few tens of kilobytes as the main binary, so a Debug bundle looks smaller than a Release one whilst carrying more. What tells them apart is the dylib being there at all:

```bash
ls ~/Applications/Podlive.app/Contents/MacOS/Podlive.debug.dylib
```

This project uses parts of [libextobjc](https://github.com/jspahrsummers/libextobjc) by Justin Spahr-Summers to handle `weak` and `strong` references in blocks. Additional, there is nothing special, but a few and simple rules based on Swift syntax:

#### 1. Type Inference

*When it’s possible*, we make use of two tiny but elegant macros:

```Objective-C
#define var __auto_type
#define let const __auto_type
```

Instead of using:

```Objective-C
NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
```

you should use:

```Objective-C
let defaults = [NSUserDefaults standardUserDefaults];
```

#### 2. Allways use dot notation

Keeping the example above in mind, instead of:

```Objective-C
let defaults = [NSUserDefaults standardUserDefaults];
```

you should use:

```Objective-C
let defaults = NSUserDefaults.standardUserDefaults;
```

#### 3. Indentation

The project uses `4 spaces`.

#### 4. One build setting that is not about Podlive

`GCC_PREPROCESSOR_DEFINITIONS` defines `PF_OSX_UNAVAILABLE_WARNING` as nothing, in both configurations and at the project level, where the Parse package's own targets inherit it.

The Parse SDK builds its whole source tree on every platform, so the three files it marks as iOS-only are compiled on macOS as well, and each of them says so through a `GCC warning` pragma on every build. That macro is the SDK's own and is declared with `#ifndef`, so defining it empty is what the SDK offers to anybody who already knows. Nothing else reads the name, which is why this is not `-Wno-deprecated-declarations`: that one would silence Podlive's own deprecations too.

`PF_OSX_UNAVAILABLE`, the availability attribute on those classes, is untouched, so using one of them on macOS still fails to compile.

#### 5. No Interface-Builder

This project uses absolutely no (ok, nearly) XIB’s and no Storyboards. The entire UI is prototyped in code. This gives you clarity on what is happening behind the scenes, you avoid mind boggling merge conflicts and last but not least it results in a better sleep at night. It’s that simple! 😉