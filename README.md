# EdgeSlide

A macOS menu bar app that turns the edges of the trackpad into sliders.

- **Right edge:** rest one finger briefly, then slide up or down to change the volume
- **Left edge:** rest one finger briefly, then slide up or down to change the built-in display's brightness

The trackpad ticks as the level changes. Turn this off with **Vibrate While Sliding** in the menu.

Works with built-in trackpads and Magic Trackpads.

## Build and run

Needs the Xcode Command Line Tools with Swift 6.

```sh
./scripts/build-app.sh
open build/EdgeSlide.app
```

Allow EdgeSlide under System Settings > Privacy & Security > Accessibility.
The app is ad-hoc signed, so after a rebuild macOS may need the permission again:

```sh
tccutil reset Accessibility local.edgeslide
```

Run the tests with `./scripts/test.sh`.

## Code

- `Sources/EdgeSlideCore`: gesture recognition, with no system dependencies. Adjust the feel in `Tuning.swift`.
- `Sources/EdgeSlide`: the app. To add an action, conform to `LevelControl` and assign it to an edge in `SlideController`.
- `Sources/CMultitouch`: wrapper for the private Apple frameworks.

EdgeSlide relies on private frameworks (MultitouchSupport, DisplayServices and SkyLight),
so it can't ship on the App Store and a macOS update could break it.
