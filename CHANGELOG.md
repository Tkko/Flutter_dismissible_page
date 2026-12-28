## 3.1.0

This release adds sheets: modal ones, persistent ones, and sheets that become a page. For existing pages, lists outside of iOS and macOS scroll differently by default, and semantics are fixed, see below.

- Added `context.showDismissibleSheet`: a modal sheet that is dragged away to close, also from a list in it. It sizes to its content, stays above the keyboard, and a swipe or a tap outside respects a `PopScope`. It can sit at any `side`, float with a `margin`, blur or scale the page behind it, and let heroes fly. It follows Android's back gesture.
- Added `context.closeDismissibleSheet`, which closes the sheet around a widget with a result, and never the page below. `context.maybeCloseDismissibleSheet` does the same, but respects a `PopScope`, for a close button.
- Added snap points for sheets (`detents`), and `DismissibleSheetController` to move and follow a sheet from code. A mouse wheel opens a sheet before it scrolls its list. A sheet moves without animations when the device asks for that.
- Added `DismissibleSheetStyle`, the size and look of a sheet, to share between all sheets of an app.
- Added `DismissibleSheet.keyboardInsetOf`, how much the keyboard lifts the sheet around a widget, for content that needs less room while the user types.
- Added `DismissibleSheetVisibleArea`, which keeps a footer or a centered child visible at every snap point.
- Added `DismissibleSheetDetent.fullPage`, at which a sheet becomes a page that covers the status bar.
- Added `DismissiblePageMotion.scroll`. Outside of iOS and macOS, lists in a page or a sheet now have flings that go further and bounce at the edges. **To keep the old scrolling, set `DismissiblePageScrollMotion.platform()`.**
- Added `DismissiblePageGesture.sheet` and `DismissiblePageMotion.sheet`, which have the defaults of a sheet. Its spring is softer than that of a page: it keeps the speed of a flick, and swings a little past a snap point before it settles.
- Added `DismissibleSheet`, a persistent sheet that is a part of the page. With `collapseOnBack`, the back button makes it small before it leaves the page.
- Added `DismissibleSheetPage` and `TransparentPage` for a `Navigator` with pages, such as with `go_router`.
- Fixed a button in the page merging into the page's own semantics node, which made it as large as the page for screen readers ([#83](https://github.com/Tkko/Flutter_dismissible_page/issues/83)). The page no longer takes a name from its content either, so set `semanticLabel` to give it one.
- Rebuilt the [demo](https://tkko.github.io/Flutter_dismissible_page) around screens everybody knows: a map with a sheet, a music player that grows from its mini player, a video that shrinks for its comments, stories, a photo viewer, cards that become pages, and stacked share sheets. The README shows recordings of them, with links to their code.

## 3.0.1

- Fixed a pull being ignored while a list that uses the page's controller is still bouncing at its edge (`BouncingScrollPhysics`). The page now follows the finger, and the list settles at its edge under it.
- A drag that grabs a list during a bounce, with any controller, dismisses the page by distance only (`dismissThresholds`), not by `flingVelocity`, so flicking to the top repeatedly doesn't close the page by speed.
- Fixed a list that uses the page's controller scrolling away when a finger that could not move the page lifts, because the page waits for `onWillDismiss` or another finger holds it.
- Fixed a second route being popped when `onWillDismiss` answers, or `DismissiblePage.dismiss` is called, while the page's route is already being popped.
- Fixed the page flying away when the thumb of an interactive scrollbar is dragged past the edge. A scrollbar now only scrolls its list. A drag that your code starts with `ScrollPosition.drag` has to pass a `kind` or `sourceTimeStamp` in its `DragStartDetails` to move the page, otherwise it counts as a scrollbar.
- Fixed a list no longer moving the page after its `DismissiblePageScrollController` is replaced by another one.
- Fixed the page staying displaced after the finger lifts when the controller of the page or its list is replaced, or `direction` becomes `none`, during a drag.
- `DismissiblePage.of(context)` now notifies its listeners when a drag ends without the page moving, so `isDragging` doesn't look stuck.
- Fixed a page that is still displaced sideways being dismissed when a list is pushed back up under the finger.
- Fixed the page staying where it was released when `onWillDismiss` throws synchronously.
- Thresholds and `progress` are now measured on the page itself instead of on the space around it, which matters for a page smaller than its parent. A page without a height or width limit can be dismissed too.
- A spring rebound with a `dampingRatio` of 1 or more no longer overshoots after a fast flick back, and a page grabbed while it overshoots no longer jumps.
- With `DismissiblePageDismissDirection.all`, moving back along an axis that is past its threshold cancels the dismissal, also when the page moved further along the other axis.
- With nested pages, a list with its own `ScrollController` no longer dismisses the outer page together with the inner one.
- Fixed a held page going back when the system cancels another finger that doesn't hold it.

## 3.0.0

### Breaking Changes

- Removed the imports of `package:flutter/material.dart` and `package:flutter/cupertino.dart`, which are deprecated after Flutter 3.47. The package now depends only on the widgets layer, with no new dependencies and the same minimum SDK versions.
- `TransparentRoute` no longer mixes in `CupertinoRouteTransitionMixin`. Its default transition remains, but:
  - `route is CupertinoRouteTransitionMixin` is now false, and the `previousTitle` getter is gone.
  - The `title` parameter and field are removed. A `CupertinoNavigationBar` inside the route, and the back button of a following Cupertino page, can no longer take a title from the route.
  - The `buildContent` method is removed. The route builds its content with `builder`.
  - With `fullscreenDialog: false`, the back button inside the route no longer has a label, such as the previous page's title.
  - With `fullscreenDialog: false`, a Cupertino page below no longer runs its outgoing transition for this route.
  - It now uses `PageRoute`'s default rule when deciding whether to react to a route opened on top, and with `fullscreenDialog: true` (the default) it stops the route below from reacting on every supported Flutter version. A custom `transitionBuilder` that uses `secondaryAnimation` may behave differently.
- The configuration and detail classes, such as `DismissiblePageGesture`, `DismissiblePageMotion` and `DismissiblePageDragUpdateDetails`, are now `final`: they can't be extended, implemented or mocked. Create instances of them instead.
- For Cupertino route features such as navigation bar titles, push `DismissiblePage` inside a `CupertinoPageRoute` or your own route instead.

### Enhancements

- `pushTransparentRoute` takes `settings`, so the pushed route can have a name and arguments, for example for `Navigator.popUntil` or navigator observers.
- Documented `TransparentRoute`, its `builder` and `backgroundColor`, and fixed the doc comment of `maintainState`.

### Fixes

- Fixed the page taking a drag that starts across its dismiss axis and then turns along it. With a single-axis `direction` such as `down`, starting such a drag on a list moved or dismissed the page although the list was scrolled away from its edge, or kept the list from scrolling. The page now claims a drag only for movement along its own axis, and never with `DismissiblePageDismissDirection.none`. `DismissiblePageDismissDirection.all` still claims a drag in any direction.
- Fixed a page that leaves from one side only (`up`, `down`, `startToEnd` or `endToStart`) taking a drag that starts the other way. Neither the page nor a list across its axis moved for the rest of that drag.
- Fixed the page being released, and possibly dismissed, while a finger still holds it, when another scrollable moves: a gallery that is still settling after a swipe, or a carousel that advances by itself. When code scrolls the list that is dragging the page (`jumpTo`, `animateTo`), the page now goes back and `onDragCancel` is called.
- Fixed a page that is pulled through a list going back while a finger still holds it, and calling `onDragCancel`, once its background has faded out (at 40% of the page by default) or a custom background returns null.
- Fixed a list that changes while it drags the page. When it gets too short to scroll, the page goes back instead of being dismissed under the finger. When its scroll physics change, the page stays with the finger. When it is removed, the page no longer stays displaced after the finger lifts.
- Fixed `onDismissed` being called during a drag that is interrupted. Popping the page or opening a dialog while a finger held the page past its threshold closed a second route. An interrupted drag now calls `onDragCancel` instead of `onDragEnd`.
- Fixed `DismissiblePage.dismiss` during a drag calling `onDismissed` twice. It now cancels the drag, and a page that is leaving ignores the finger.
- Fixed a second finger releasing, and possibly dismissing, a page that the first one still holds, or sending it back. The page is released when the finger that holds it lifts and no other finger drags on it. Until then another finger that lifts, or that the system cancels, does not affect it.
- Fixed `dragRegion` being smaller than configured over a list. It was tested where the list recognized the drag, past the touch slop, instead of where the finger went down.
- Fixed `flingVelocity` and `cancelVelocity` ignoring `dragSensitivity` for a list that uses the page's controller. They are measured in page pixels, as documented, so with the default sensitivity of 0.7 a flick on a list needs about 43% more finger speed than before, the same as on the rest of the page. To keep the previous feel on lists, set `flingVelocity` to 700, which also applies to the rest of the page.
- Fixed the page jumping when a fling of a list with its own `ScrollController` and clamping physics hits the edge.
- Fixed a `DismissiblePageScrollController` losing its page when another page takes it over.
- `thresholdHaptics` plays a light impact, as documented, instead of a medium one.

## 2.1.1

- Added "Fade on dismiss" example to the demo app and README showing how to smoothly fade out page content as it is dismissed using `DismissiblePage.of(context)` with `ListenableBuilder`.
- Added `DismissibleInteractiveViewer` example in the demo app and README showing how to coordinate `DismissiblePage` with Flutter's `InteractiveViewer` for pinch-to-zoom, pan, and pull-down-to-dismiss via overscroll notifications.

## 2.1.0

### Scroll Coordination & Performance
- Fixed `BouncingScrollPhysics` dismissing the page while scrolling with a `DismissiblePageScrollController`. The page also handled the scroll notifications of its own controller, so a drag could move it twice, and pushing back after crossing the top edge could lift the page past its origin and dismiss it.
- Fixed the page being dismissed while scrolling a list that is not driven by the page's controller, with any scroll physics. A scroll back towards the origin now stops the page there instead of carrying it through to the other side, and pushing a list out of its overscroll no longer moves the page.
- A list that bounces no longer overscrolls under a displaced page: it stops at the edge and the page takes the rest of the drag. Grabbing a list during a bounce now stays with the bounce, and the next pull moves the page.

## 2.0.0

### Breaking Changes
- Require `child` on `DismissiblePage` and move builder content to `DismissiblePage.builder`.
- Rename `DismissiblePageDismissDirection.multi` to `DismissiblePageDismissDirection.all`. `direction` now defaults to `all` (was `vertical`); pass `direction: DismissiblePageDismissDirection.vertical` to keep the previous behavior.
- Rename `overallDragValue` to `progress` in `DismissiblePageDragUpdateDetails` (including `toMap()`).
- Key `dismissThresholds` by directional destination sides (`DismissiblePageSide.up`, `down`, `start`, `end`) instead of directions. Missing sides default to `0.18` of the page dimension.
  - Expand a vertical threshold into `up` and `down`, a horizontal one into `start` and `end`, and `multi` into all four. Map `startToEnd` to `end`, and `endToStart` to `start`.
  - Values now measure how far the page moved, not the visual progress. To keep an old distance, multiply its value by the old `maxTransformValue`. The old default was `0.15 * 0.4 = 0.06`.
- Group `dragSensitivity`, `minScale` and `maxTransformValue` into `transform: DismissiblePageTransform`, and `dismissThresholds` into `gesture: DismissiblePageGesture`. The range checks live in these classes.
- Remove `reverseDuration`; use `DismissiblePageRebound.curve(duration: ...)`.
- Remove `GlobalKeyExtension.globalPaintBounds`.
- `DismissiblePageDragUpdateDetails` now compares and hashes all of its fields instead of only `offset`.
- Updated minimum SDK constraints to Flutter `>=3.27.0` and Dart `^3.6.0`, to match Flutter's modernized `Color` APIs (`Color.withValues()`, `Color.a`).

### New Features & Enhancements
- **`DismissiblePage.of(context)` / `maybeOf`**: A `DismissiblePageHandle` with `isDragging`, `isDismissing`, `progress`, `offset` and `dismiss()`. It is a `Listenable`, so UI can follow the drag.
- **`onWillDismiss`**: Confirm or veto a dismissal, synchronously or with a future that holds the page while it is pending. Applies to released drags and `DismissiblePage.dismiss`.
- **`onDismissStart`**: Called right before `onDismissed`, after the confirmation.
- **`onDragEvent`**: One callback over the sealed `DismissiblePageEvent` for the whole drag lifecycle.
- **`DismissiblePageGesture`**: Decides what counts as a dismissing drag: `dismissThresholds`, `flingVelocity` and `flingMinDistance` (how fast, and from how far, a fling dismisses the page), and `cancelVelocity` (default 300, how little speed back towards the origin cancels a release that is past the threshold, so cancelling needs only a hint while dismissing needs intent).
- **`DismissiblePageGesture.lockAxis`**: With `DismissiblePageDismissDirection.all`, a drag sticks to the axis it started along.
- **`DismissiblePageGesture.dragRegion`**: Limit where a drag may start (`.edge`, `.custom`), for example a top strip only. Each finger is judged on its own, trackpad gestures included, and a page that is displaced by a drag or rebound is hit where it is seen.
- **`DismissiblePageMotion`**: New `motion` parameter that tunes released drags. `rebound` picks `DismissiblePageRebound.spring()` (default, seeded with the release velocity), `.bouncy()` or `.curve(curve:, duration:)`. `continueOnDismiss` keeps the page moving off-screen from the finger while `onDismissed` runs, and `thresholdHaptics` fires a light haptic when the dismiss threshold is crossed (Android needs the `VIBRATE` permission in its manifest).
- **`DismissiblePageExit`**: `motion.exit` chooses how the page leaves the screen: `.momentum()` (default) carries the release velocity, and `.curve(curve, duration)` always leaves along that curve and duration. It applies to a swipe exit (with `continueOnDismiss`) and to `DismissiblePage.dismiss`. `DismissiblePageRebound` and `DismissiblePageExit` are sealed classes, so a `switch` over their variants is exhaustive.
- **`DismissiblePage.dismiss(context, {side})`**: Dismiss from code with the same motion as a swipe. The page winds up slightly, then accelerates off-screen towards `side` (by default the side `direction` dismisses towards) while `onDismissed` runs, so close buttons no longer only fade.
- **`DismissiblePageDragUpdateDetails.willDismiss`**: True while letting go would dismiss by distance, for "release to close" hints.
- **Safer scroll hand-off**: A pull on a scrollable only dismisses the page when the gesture began at that edge. Scrolling quickly to the top and carrying on is a scroll, not a dismissal, and a new pull from the top dismisses as before.
- **Accessibility**: Screen readers get a dismiss action, and `semanticLabel` names the page.
- **`TransparentRoute` options**: `barrierDismissible`, `opaque` and `transitionBuilder` (also on `pushTransparentRoute`).
- **`DismissiblePageBackground.custom` / `DismissiblePageRadius.custom`**: Compute the value from the drag progress.
- **`DismissiblePageBackground`**: Introduced a structured class with `.color()`, `.widget()`, and `.custom()` factories for animated background rendering and opacity blending.
- **`DismissiblePageRadius`**: Introduced a dedicated model (`.circular()`, `.all()`, etc.) for managing corner radius transformations during drag interactions.
- **`onDragCancel` callback**: Added callback invoked when a drag gesture is cancelled or released without triggering a dismissal.
- **`maxTransformValue: 0` support**: Allows scaling and opacity effects without spatial translation.
- **Trackpad gesture support**: Added trackpad support as a pointer drag device alongside touch and stylus.
- **Discrete mouse wheel filtering**: Pointer wheel scrolls no longer trigger dismiss gestures on desktop and web.
- **Configuration assertions**: Added runtime assertions for scalar configuration parameters (`minScale`, `maxRadius`, `minRadius`, `maxTransformValue`, and dismiss thresholds) for faster bug detection during development.
- **`TransparentRoute` updates**: Default transparent background and streamlined 250 ms forward/reverse transition durations.

### Scroll Coordination & Performance
- **Universal scroll arbiter**: Introduced `DismissiblePageArbiter` to smoothly coordinate nested scrollables (`ListView`, `GridView`, `CustomScrollView`, `SingleChildScrollView`) without requiring explicit listeners.
- **Edge cases & RTL support**: Resolved scroll-edge deltas in screen coordinates so directional dismiss thresholds work correctly with reverse axes and RTL text directions.
- **Optimized drag rendering**: Reduced unnecessary widget rebuilds during drag gestures by isolating visual updates (transform, opacity, border radius).
- **Controller lifecycle**: Properly preserve and dispose internally owned scroll controllers for disabled builder content.

### Tooling, Tests & CI/CD
- Added comprehensive integration test suite (`dismissible_flow_test.dart`).
- Added performance benchmarking suite (`run_perf_benchmarks.sh`, `perf_driver.dart`, `benchmarks.yml`) measuring raster and frame build times.
- Automated CI testing across platforms and pub.dev OIDC publishing workflow.
- Updated example app with cross-platform support (Android, iOS, macOS, Windows, Linux, Web).
- Modernized codebase to `very_good_analysis ^11.0.0` and Flutter's `Color.withValues()` API.

### Closed Issues
- [#14](https://github.com/Tkko/Flutter_dismissible_page/issues/14) Not working with `CustomScrollView`
- [#32](https://github.com/Tkko/Flutter_dismissible_page/issues/32) `ListView` behaviour while being dismissed
- [#33](https://github.com/Tkko/Flutter_dismissible_page/issues/33) `BouncingScrollPhysics` mode does not work inside `DismissiblePage`
- [#36](https://github.com/Tkko/Flutter_dismissible_page/issues/36) Inner scrollable also scrolls while reversing the dismissal
- [#37](https://github.com/Tkko/Flutter_dismissible_page/issues/37) Add `onDragCancel` callback

### Pull Requests
[#41](https://github.com/Tkko/Flutter_dismissible_page/pull/41), [#42](https://github.com/Tkko/Flutter_dismissible_page/pull/42), [#43](https://github.com/Tkko/Flutter_dismissible_page/pull/43), [#44](https://github.com/Tkko/Flutter_dismissible_page/pull/44), [#46](https://github.com/Tkko/Flutter_dismissible_page/pull/46), [#52](https://github.com/Tkko/Flutter_dismissible_page/pull/52), [#53](https://github.com/Tkko/Flutter_dismissible_page/pull/53), [#54](https://github.com/Tkko/Flutter_dismissible_page/pull/54)

## 1.0.3
- Fixed unexpected behavior of dismissing the page when user is scrolling the opposite direction [Issue](https://github.com/Tkko/Flutter_dismissible_page/issues/14#issuecomment-1599097053)

## 1.0.2
- Merged Fix mixins of _MultiAxisDismissiblePageState (PR)[https://github.com/Tkko/Flutter_dismissible_page/pull/25]
- Fixed main example
- Fixed package title in README.md
- Bumped version

## 1.0.1
- Nothing special, the formatter, messed up the readme, so I had to update it

## 1.0.0
- From now on you can use Dismissible page with scrollable content
- Added pub screenshots


## 0.7.3
- Implemented [onDragUpdate](https://github.com/Tkko/Flutter_dismissible_page/issues/15) 


## 0.7.2
- rootNavigator [PR](https://github.com/Tkko/Flutter_dismissible_page/pull/13)


## 0.7.1
- Fixed disabled Dismissible
- Improved readme


## 0.7.0 -02/03/2022
- Added Multi direction dismiss
- Improved example
- Improved readme


## 0.6.5 -19/02/2022
- Removed media from pub
- Merged [PR 9](https://github.com/Tkko/Flutter_dismissible_page/pull/9)
    - Added
        | Property  | Default |
        | ------------- | ------------- |
        | transitionDuration  |  Duration(milliseconds: 250) |
        | reverseTransitionDuration  |  Duration(milliseconds: 250) |
- Improved Example App


## 0.6.4 -27/10/2021
Closed issues:

 - [Disabled background](https://github.com/Tkko/Flutter_dismissible_page/issues/5#issue-964593191)
 - [Animation speed](https://github.com/Tkko/Flutter_dismissible_page/issues/6#issue-1037569113)


🔥🚀
Added
| Property  | Default |
| ------------- | ------------- |
| dragSensitivity  |  Duration(milliseconds: 500) |

## 0.6.3 -29/05/2021
🔥🚀
Quick fix


## 0.6.2 -29/05/2021
🔥🚀
Migrated to Null safety


0.6.1 -14/02/2021
🔥🚀
Added
| Property  | Default |
| ------------- | ------------- |
| reverseDuration  |  Duration(milliseconds: 500) |


## 0.6.0 -14/02/2021
🔥🚀
Added
| Property  | Default |
| ------------- | ------------- |
| minScale  | .85 |
| minRadius  | 7 |
| maxRadius  | 30 |
| maxTransformValue  | .4 |


## 0.5.5 -14/02/2021
🔥🚀
Removed unused code
Added Demos

## 0.5.0 -14/02/2021
🔥🚀
Initial version of package. base functionality works properly
