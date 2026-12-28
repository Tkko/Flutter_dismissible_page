<div align="center">

# Dismissible Page

**Pages and sheets that follow the finger, for Flutter.**

Drag a page away in any direction, pull a sheet up until it becomes a page, and change your mind halfway.

[![Pub](https://img.shields.io/pub/v/dismissible_page.svg)](https://pub.dev/packages/dismissible_page)
[![CI](https://github.com/Tkko/Flutter_dismissible_page/actions/workflows/ci.yml/badge.svg)](https://github.com/Tkko/Flutter_dismissible_page/actions/workflows/ci.yml)
[![Stars](https://img.shields.io/github/stars/Tkko/Flutter_dismissible_page.svg?style=flat&logo=github&colorB=deeppink&label=stars)](https://github.com/Tkko/Flutter_dismissible_page)
[![Style](https://img.shields.io/badge/style-effective_dart-40c4ff.svg)](https://github.com/tenhobi/effective_dart)
[![License: MIT](https://img.shields.io/badge/license-MIT-purple.svg)](LICENSE)

[Live demo](https://tkko.github.io/Flutter_dismissible_page) · [Install](#install) · [Pages](#pages) · [Sheets](#sheets) · [Guides](#guides) · [Migration](#migration) · [pub.dev](https://pub.dev/packages/dismissible_page) · [Changelog](CHANGELOG.md)

<b>🚀 Have a project in mind? <a href="https://www.linkedin.com/in/thornike/">Let's work together on LinkedIn</a>.</b>

<b>Enjoying this package? Help keep it maintained.</b>

<a href="https://ko-fi.com/tornike_dev"><img width="100" height="56" src="https://user-images.githubusercontent.com/26390946/161375565-e7d64410-bbcf-4a28-896b-7514e106478e.png" alt="Support on Ko-fi"></a>
<a href="https://www.buymeacoffee.com/tornike.dev"><img width="100" height="56" src="https://user-images.githubusercontent.com/26390946/161375563-69c634fd-89d2-45ac-addd-931b03996b34.png" alt="Buy Me a Coffee"></a>

</div>

<br>

## Showcase

Every recording is a screen of the [live demo](https://tkko.github.io/Flutter_dismissible_page). Tap a name for its code.

| [Maps](example/lib/demo/showcase/maps.dart) | [Music player](example/lib/demo/showcase/music_player.dart) | [Short video](example/lib/demo/showcase/short_video.dart) | [Stories](example/lib/demo/showcase/stories.dart) |
| :---: | :---: | :---: | :---: |
| <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/maps.webp" alt="A sheet with three snap points over a map that stays usable"/> | <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/music.webp" alt="A mini player that grows into the full player under the finger"/> | <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/video.webp" alt="A video that shrinks to make room for its comments"/> | <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/stories.webp" alt="Stories that turn like a cube and fly back into their avatar"/> |

| [Photos](example/lib/demo/showcase/photos.dart) | [Today](example/lib/demo/scenarios/today.dart) | [Share sheet](example/lib/demo/showcase/share_sheet.dart) |
| :---: | :---: | :---: |
| <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/photos.webp" alt="A photo that is swiped, zoomed and dragged back into the grid"/> | <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/today.webp" alt="A card that expands into a page and shrinks back"/> | <img width="160" src="https://raw.githubusercontent.com/Tkko/Flutter_dismissible_page/main/example/media/share.webp" alt="A sheet on top of a sheet, with the page behind stepping back"/> |

## Features

**The parts that are hard to get right**

- **One finger, two jobs.** A pull scrolls the list, and from its edge it moves the page or the sheet instead. This works with `ListView`, `CustomScrollView` and `PageView`, and with the scroll physics of iOS and Android.
- **A sheet that becomes a page.** It covers the status bar, loses its corners and turns back into a sheet, as one route that keeps its state.
- **Everything can follow the sheet.** Its position is a `Listenable`, so a map button, a video or an artwork moves with it, on every frame.
- **It keeps your speed.** Springs start with the speed you let go with, and a page can be caught again while it is still moving back.
- **It knows what you meant.** A quick flick closes, a drag back cancels, and scrolling fast to the top of a list doesn't close the page by accident.

**Also included**

- Pages that leave in any direction, or only in the ones you allow
- Modal and persistent sheets, at any side of the screen, with snap points
- Sheets on top of sheets, floating sheets, and a blurred or smaller page behind them
- Heroes that fly back from wherever the finger let go
- Keyboard, `PopScope` and Android's back gesture are handled in sheets
- Pages for `Navigator` 2.0 and `go_router`
- Confirm or cancel a dismissal, or dismiss from code
- Screen reader actions, right-to-left layouts, and no animations in sheets when the device asks for that
- No dependencies except Flutter

**Platforms:** Android, iOS, web, macOS, Windows and Linux. Threshold haptics are a no-op on web and desktop.

### Which one do I need?

| You want | Use |
| :--- | :--- |
| A page that is dragged away | [`DismissiblePage`](#pages) with `context.pushTransparentRoute` |
| A sheet for a choice, a form or comments | [`context.showDismissibleSheet`](#sheets) |
| A sheet with several sizes | [`detents`](#snap-points) |
| A sheet that opens into a page | [`DismissibleSheetDetent.fullPage()`](#from-a-sheet-to-a-page) |
| A sheet over a map, or a mini player | [`DismissibleSheet`](#persistent-sheets) |
| Any of them with `go_router` | [`DismissibleSheetPage` and `TransparentPage`](#router-packages) |

## Install

```bash
flutter pub add dismissible_page
```

```dart
import 'package:dismissible_page/dismissible_page.dart';
```

## Pages

Push the page with a transparent route, and wrap it in a `DismissiblePage`:

```dart
const imageUrl =
    'https://user-images.githubusercontent.com/26390946/155666045-aa93bf48-f8e7-407c-bb19-bc247d9e12bd.png';

class FirstPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromRGBO(228, 217, 236, 1),
      body: GestureDetector(
        onTap: () {
          // Pushes the page without a route background
          context.pushTransparentRoute(SecondPage());
        },
        child: Center(
          child: SizedBox(
            width: 200,
            // Hero is needed to animate the page transition
            child: Hero(
              tag: 'Unique tag',
              child: Image.network(imageUrl, fit: BoxFit.cover),
            ),
          ),
        ),
      ),
    );
  }
}

class SecondPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DismissiblePage(
      onDismissed: () => Navigator.of(context).pop(),
      direction: DismissiblePageDismissDirection.all,
      isFullScreen: false,
      child: Hero(
        tag: 'Unique tag',
        child: Image.network(imageUrl, fit: BoxFit.cover),
      ),
    );
  }
}
```

### Scrollables

`DismissiblePage` coordinates with inner scrollables and keeps native iOS `BouncingScrollPhysics` and Android `ClampingScrollPhysics` behavior.

- **Implicit**: eligible primary scrollables inherit the controller via `PrimaryScrollController`. Flutter's automatic inheritance depends on platform and scroll axis, and explicit controllers and `PageView` don't use it automatically.
- **Explicit**: use `DismissiblePage.builder` to attach the provided controller yourself.

```dart
DismissiblePage.builder(
  onDismissed: () => Navigator.of(context).pop(),
  builder: (context, controller) => ListView.builder(
    controller: controller,
    itemCount: 50,
    itemBuilder: (context, index) => ListTile(title: Text('Item $index')),
  ),
)
```

For reliable edge dismissal with `BouncingScrollPhysics`, use the coordinated controller (inherited or supplied by `DismissiblePage.builder`). With an ordinary external `ScrollController`, the notification-only fallback keeps its existing limitation: a bounce can return the page to its origin before the scroll ends, preventing distance-based dismissal.

A `NestedScrollView` can't be pulled down to dismiss the page: its inner list reports the pull, and the page only follows scrollables that are not nested in another one. Use a `CustomScrollView` with slivers instead, or offer another way out, such as a close button that calls `DismissiblePage.dismiss(context)`.

### Transparent routes

`TransparentRoute` and `pushTransparentRoute` default to a transparent background and 250 ms forward and reverse transitions.

```dart
Navigator.of(context).push(
  TransparentRoute<void>(
    builder: (_) => SecondPage(),
  ),
);
```

They also take `barrierDismissible` (default `true`), `opaque` (default `false`) and a `transitionBuilder` (a fade by default). `onDismissed` stays explicit: `DismissiblePage` doesn't pop a route itself.

### Properties

| Property | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `onDismissed` | `VoidCallback` | required | Called when the page has been dismissed |
| `child` | `Widget` | required | Content, or use `DismissiblePage.builder` |
| `controller` | `DismissiblePageScrollController?` | `null` | Coordinates scrollables |
| `direction` | `DismissiblePageDismissDirection` | `all` | Directions the page can be dismissed in |
| `enabled` | `bool` | `true` | If false, dismiss gestures are disabled |
| `isFullScreen` | `bool` | `true` | If true, ignores device padding (`MediaQuery.padding`) |
| `background` | `DismissiblePageBackground` | `transition(from: black, to: transparent)` | Scrim behind the dismissing page |
| `borderRadius` | `DismissiblePageRadius` | `transition()` | Corner radius applied during the drag |
| `gesture` | `DismissiblePageGesture` | `DismissiblePageGesture()` | Thresholds, flings, axis lock and drag region |
| `transform` | `DismissiblePageTransform` | `DismissiblePageTransform()` | Sensitivity, minimum scale and extent of visual effects |
| `motion` | `DismissiblePageMotion` | `DismissiblePageMotion()` | Rebound, exit, scrolling of lists, dismiss continuation and haptics |
| `onWillDismiss` | `FutureOr<bool> Function()?` | `null` | Asked before dismissing. `false` keeps the page |
| `onDismissStart` | `VoidCallback?` | `null` | Called right before `onDismissed` |
| `onDragStart` / `onDragEnd` / `onDragCancel` | `VoidCallback?` | `null` | Drag lifecycle callbacks |
| `onDragUpdate` | `ValueChanged<DismissiblePageDragUpdateDetails>?` | `null` | Progress, offset, radius, scale and opacity |
| `onDragEvent` | `ValueChanged<DismissiblePageEvent>?` | `null` | One callback for the whole drag lifecycle |
| `dragStartBehavior` | `DragStartBehavior` | `down` | How drag start is handled |
| `hitTestBehavior` | `HitTestBehavior` | `opaque` | How to behave during hit tests |
| `semanticLabel` | `String?` | `null` | Label announced by assistive technologies |

## Sheets

`showDismissibleSheet` opens a modal bottom sheet that closes with a drag, also when the pull starts in a list at its top. Give the `controller` to that list:

```dart
final picked = await context.showDismissibleSheet<int>(
  builder: (context, controller) => Material(
    child: ListView.builder(
      controller: controller,
      itemCount: 50,
      itemBuilder: (context, index) => ListTile(
        title: Text('Item $index'),
        onTap: () => Navigator.of(context).pop(index),
      ),
    ),
  ),
);
```

- It paints nothing itself: no surface, handle or header. Wrap the content in a `Material` or a `ColoredBox`. `borderRadius` clips it, and its shadow. For a shadow, use `BorderRadius.zero`, which doesn't clip, and a `Material` with its own shape and elevation.
- It is as tall as its content, up to `maxExtentFactor` (0.9) of the screen, and stays above the keyboard. For a short list, use `shrinkWrap: true` or a `Column` with `MainAxisSize.min`.
- `MediaQuery.viewInsets` is empty in it. To give the content less room while the user types, ask `DismissibleSheet.keyboardInsetOf(context)`. A keyboard for a route on top of the sheet doesn't move it.
- Close it with `context.closeDismissibleSheet(result)` in the sheet. Unlike `Navigator.pop`, it never closes the page below, such as when a button is tapped twice, or when the user closes the sheet while a form is being sent. It returns whether it closed the sheet. For a close button that respects a `PopScope`, use `context.maybeCloseDismissibleSheet()`.
- A swipe and a tap outside respect a `PopScope` in the sheet, like the back button, so you can ask before closing.
- It follows Android's back gesture. Below Android 16 the app has to turn that on with `android:enableOnBackInvokedCallback="true"` in the `<application>` of its manifest.
- Always pass the `controller` to the list. Only a list with it moves the sheet. Any other scrollable, such as a list with its own `ScrollController` or a multi-line `TextField`, just scrolls.
- A `NestedScrollView` doesn't move the sheet, not even from its header. Use a `CustomScrollView` with slivers.
- A signature pad, a slider or an `InteractiveViewer` keeps its own drags, without any setup.
- Without a controller of its own, a vertical list in a sheet picks this one up by itself.
- Pull-to-refresh and a pull that moves the sheet are the same gesture, so a list can only have one of them. For a `RefreshIndicator`, give the list `primary: false` or a `ScrollController` of its own. The sheet then moves by its header.
- For steps, put a `Navigator` in a `NavigatorPopHandler` in the sheet. The back button goes back a step, a swipe or a tap outside closes the whole sheet. A `PopScope` around the steps, or in the current one, can block both.
- With a nested `Navigator` in the sheet, the lists of two pages can use the `controller` at once. Dragging works, but `controller.offset` then throws.

| Parameter | Default | What it does |
| --- | --- | --- |
| `side` | `down` | Where the sheet is: `down`, `up`, `start` or `end` (these two follow the text direction) |
| `detents`, `initialDetent` | none | Sizes at which the sheet rests, see below |
| `sheetController` | none | Moves the sheet from code and follows it |
| `style` | | How large the sheet gets, and how it looks, see below |
| `transitionDuration`, `reverseTransitionDuration` | 300 ms, 250 ms | How long it takes to open, and to close from code. A swipe keeps the speed of the finger, and a tap outside always takes 250 ms |
| `enableDrag` | `true` | Whether it can be dragged. The barrier and code still close it. With `detents`, what a small one hides is then added to `MediaQuery.padding`, so a list without a `padding` of its own can still show its end |
| `dismissKeyboardOnDrag` | `false` | Closes the keyboard when a drag starts. A bottom sheet stays with the finger meanwhile. Set the `edgeColor`, which then shows where the keyboard was |
| `enableHeroes` | `false` | Lets a `Hero` fly between the page and the sheet. The sheet is then a `PageRoute`, so a `RouteObserver<PageRoute>`, as in analytics packages, counts it as a page |
| `gesture`, `motion` | | As for `DismissiblePage`. Thresholds are fractions of the sheet's size. Use `DismissiblePageGesture.sheet(...)` and `DismissiblePageMotion.sheet(...)` to change some values and keep a sheet's defaults for the others |

### Style

A `DismissibleSheetStyle` holds the size and the look. Make one for all sheets of your app:

```dart
const appSheetStyle = DismissibleSheetStyle(
  barrierLabel: 'Close',
  edgeColor: Colors.white,
  barrierBlur: 8,
);

context.showDismissibleSheet<void>(style: appSheetStyle, builder: ...);
DismissibleSheetPage<void>(style: appSheetStyle, builder: ...);
```

Use `copyWith` for a sheet that differs in a few values.

| Value | Default | What it does |
| --- | --- | --- |
| `maxExtentFactor`, `maxWidth` | 0.9, 640 | The largest size. A full page ignores both |
| `margin` | zero | Space around the sheet, for a floating look |
| `borderRadius` | round, facing the screen | Clips the sheet and its shadow |
| `edgeColor` | none | Continues the sheet behind the keyboard, which has round corners on iOS, and below it while it is pulled up. Use the color of your content |
| `barrierColor`, `barrierBlur` | black 54%, 0 | What covers the page behind. Both fade with the drag. A blur is slow on weak devices |
| `barrierLabel` | none | What screen readers call the barrier. Without it, they can't tap it to close the sheet |
| `scaleBackground` | `false` | Makes the page behind smaller, like on iOS. Flutter leaves it out over a route with its own result type, such as `MaterialPageRoute<String>` |
| `enableStretch` | `true` | Whether it follows a pull a little past its largest size. A sheet with a full page doesn't. Set the `edgeColor` too, or the page behind can show below it |

### Growing with its content

A sheet without `detents` follows the size of its content. Put an `AnimatedSize` in it to animate that, for example when items are added:

```dart
context.showDismissibleSheet<void>(
  builder: (context, controller) => Material(
    child: AnimatedSize(
      duration: const Duration(milliseconds: 300),
      alignment: Alignment.topCenter,
      child: ValueListenableBuilder(
        valueListenable: items,
        builder: (context, items, _) => ListView(
          controller: controller,
          shrinkWrap: true,
          children: [for (final item in items) ListTile(title: Text(item))],
        ),
      ),
    ),
  ),
);
```

It grows up to `maxExtentFactor`, and the list scrolls from there. Keep the `Material` outside, so that it covers the whole sheet during the animation.

### Snap points

```dart
final sheet = DismissibleSheetController();

context.showDismissibleSheet<void>(
  sheetController: sheet,
  detents: const [
    DismissibleSheetDetent.pixels(200),
    DismissibleSheetDetent.fraction(0.5),
    DismissibleSheetDetent.fraction(0.9),
  ],
  builder: (context, controller) => Places(controller: controller),
);

// Later, such as in a button of the sheet. It has to be on screen first.
sheet.animateTo(const DismissibleSheetDetent.fraction(0.9));
```

- The sheet opens at the smallest detent, or at `initialDetent`.
- A pull up first opens it fully, and then scrolls the list. The list has to use the `controller`.
- A pull down scrolls a scrolled list back to its start first. The next pull then moves the sheet.
- A mouse wheel opens it by one detent at a time, and then scrolls the list.
- A flick moves it by one detent, and a slow release goes to the nearest one. It closes only from the smallest.
- `fraction` is of the whole screen height, with the status bar.
- It is always laid out at its largest detent and moved out of the screen to show less, so the end of its content is only visible when it is fully open. For a footer, a spinner or an empty state, use `DismissibleSheetVisibleArea`, see below.
- It opens fully for the keyboard, and goes back afterwards.
- Set a `semanticLabel`, so that screen readers can step through the detents.
- The controller is a `Listenable` with `detent`, `extent` (visible pixels, also while a modal sheet opens and closes), `expansion` (0 at the smallest detent, 1 at the largest, such as to fade a mini player into the full one), `animateTo` and `dismiss`. Dispose of it yourself, for a modal sheet right after the `await` of its result.

A `DismissibleSheetVisibleArea` is as large as what is visible of the sheet. This button stays at the bottom of the screen at every detent, and leaves with the sheet:

```dart
builder: (context, controller) => Material(
  child: Stack(
    children: [
      Places(controller: controller),
      const DismissibleSheetVisibleArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(child: DirectionsButton()),
        ),
      ),
    ],
  ),
),
```

### From a sheet to a page

`DismissibleSheetDetent.fullPage()` covers the whole screen, also the status bar. The sheet opens small and becomes a page when it is pulled up:

```dart
context.showDismissibleSheet<void>(
  detents: const [
    DismissibleSheetDetent.fraction(0.4),
    DismissibleSheetDetent.fullPage(),
  ],
  builder: (context, controller) => Material(
    child: SafeArea(
      bottom: false,
      child: Places(controller: controller),
    ),
  ),
);
```

- On the way it loses its corners, and on a wide screen it grows from `maxWidth` to the full width.
- The height of the status bar is added to `MediaQuery.padding` little by little on the way up, so an `AppBar` or a `SafeArea` keeps its content clear of it without a jolt.
- It stays the same route, so its state and scroll position are kept. A pull down from the top of the list makes it a sheet again.
- A `margin` stays around the page.
- Detents have fixed sizes, so such a sheet can't start at the size of its content.

### Persistent sheets

`DismissibleSheet` is a widget that stays on the page, such as over a map. What is behind it stays usable:

```dart
Stack(
  children: [
    const MapView(),
    DismissibleSheet(
      detents: const [
        DismissibleSheetDetent.pixels(120),
        DismissibleSheetDetent.fraction(0.9),
      ],
      builder: (context, controller) => Places(controller: controller),
    ),
  ],
)
```

It can't be dragged away, unless you set `onDismissed` and remove it there. It has no barrier, and the back button ignores it. Set `collapseOnBack: true` to make the back button first take it to its smallest detent.

### Router packages

`DismissibleSheetPage` and `TransparentPage` are for a `Navigator` with pages:

```dart
GoRoute(
  path: '/comments',
  pageBuilder: (context, state) => DismissibleSheetPage<void>(
    key: state.pageKey,
    builder: (context, controller) => Comments(controller: controller),
  ),
)
```

## Guides

<details>
<summary><b>Directional dismissal thresholds</b></summary>

`direction` determines which gestures are allowed. `gesture.dismissThresholds` determines the page displacement required toward each destination side:

```dart
DismissiblePage(
  direction: DismissiblePageDismissDirection.all,
  gesture: const DismissiblePageGesture(
    dismissThresholds: {
      DismissiblePageSide.up: 0.10,
      DismissiblePageSide.down: 0.20,
      DismissiblePageSide.start: 0.30,
      DismissiblePageSide.end: 0.40,
    },
  ),
  onDismissed: () => Navigator.of(context).pop(),
  child: const SizedBox.expand(),
)
```

- Up/down values are fractions of page height, start/end values are fractions of page width, measured on the page itself, also when it is smaller than its parent. For a 600 px tall page, `down: 0.20` requires 120 px of downward displacement.
- `transform.dragSensitivity` still determines how finger movement translates into page displacement.
- `start` means left in LTR and right in RTL, `end` the opposite. So `startToEnd` uses the `end` threshold and `endToStart` uses the `start` threshold.
- With `all`, a diagonal drag dismisses when either axis reaches its threshold.
- Threshold entries never enable directions excluded by `direction`. Missing sides use `0.18`, and values must be between 0 and 1.
- Fast outward flings can dismiss before a distance threshold is reached, see Motion and haptics under [Guides](#guides).
- Thresholds are independent of `transform.maxTransformValue`, which controls only visual effect progress. `onDragUpdate` exposes that progress as `details.progress` (0 to 1), along with offset, scale, radius and opacity.

</details>

<details>
<summary><b>Gesture</b></summary>

`gesture` decides what counts as a dismissing drag:

```dart
DismissiblePage(
  direction: DismissiblePageDismissDirection.all,
  gesture: const DismissiblePageGesture(
    // Page pixels per second, and the fraction of the page that must already
    // have moved, for an outward fling to dismiss before the threshold.
    flingVelocity: 1000,
    flingMinDistance: 0.1,
    // How little speed back towards the origin cancels a release that is past
    // the threshold. Much lower than flingVelocity: changing your mind needs a
    // hint, dismissing needs intent.
    cancelVelocity: 300,
    // With `all`, stick to the axis the drag started along.
    lockAxis: true,
    // Only start a drag within the top 80 px, like a sheet's grab handle.
    dragRegion: DismissiblePageDragRegion.edge(DismissiblePageSide.up, 80),
  ),
  onDismissed: () => Navigator.of(context).pop(),
  child: const SizedBox.expand(),
)
```

`dragRegion` limits both the page's own drag and the pull of a scrollable resting at its edge. The scrollable keeps scrolling normally outside of it. Use `DismissiblePageDragRegion.custom((position, size) => ...)` for any other shape.

</details>

<details>
<summary><b>Transform</b></summary>

`transform` shapes how a drag translates into movement and visual effects:

- `dragSensitivity`: finger to page movement
- `minScale`: scale at maximum drag
- `maxTransformValue`: the fraction of the page at which effects finish

</details>

<details>
<summary><b>Motion and haptics</b></summary>

`motion` tunes how a released drag animates:

```dart
DismissiblePage(
  motion: const DismissiblePageMotion(
    // Spring seeded with the release velocity (the default).
    rebound: DismissiblePageRebound.spring(stiffness: 900, dampingRatio: 1),
    // Keep moving off-screen from the finger while onDismissed runs...
    continueOnDismiss: true,
    // ...carrying the release velocity (default), or along a curve of your
    // own: DismissiblePageExit.curve(Curves.easeInOutCubic, duration: ...).
    exit: DismissiblePageExit.momentum(),
    // A light haptic each time the dismiss threshold is crossed.
    thresholdHaptics: true,
  ),
  onDismissed: () => Navigator.of(context).pop(),
  child: const SizedBox.expand(),
)
```

- `DismissiblePageRebound.bouncy()` overshoots the origin slightly, and `DismissiblePageRebound.curve(curve:, duration:)` is the time-based easing. `DismissiblePageRebound` and `DismissiblePageExit` are sealed, so a `switch` over them is exhaustive.
- `exit` applies to a swipe that slides away (`continueOnDismiss`) and to `DismissiblePage.dismiss`. `.momentum()` keeps the release speed, `.curve(curve, duration)` always leaves the same way.
- `scroll` is how lists in the page or sheet move. By default they scroll natively on iOS and macOS, and elsewhere a fling goes a little further and bounces at the edges. `DismissiblePageScrollMotion.fling(friction:, bounceStiffness:)` tunes that and uses it on every platform, and `.platform()` keeps the scrolling of the rest of the app everywhere. A list with `physics` of its own that decide this, such as `ClampingScrollPhysics`, keeps them.
- Sheets have a softer spring, `DismissiblePageMotion.sheet()`: it keeps the speed of a flick and swings a little past a snap point before it settles. At its largest size, or as a full page, a sheet stops exactly.
- `continueOnDismiss` leaves the page off-screen, so `onDismissed` is expected to remove it.

**Haptics.** `thresholdHaptics: true` plays a light impact (`HapticFeedback.lightImpact`) each time a drag crosses the dismiss threshold, in either direction.

- **Android** needs the vibrate permission, otherwise the haptic may not play on some devices. Add it to `android/app/src/main/AndroidManifest.xml`, outside the `<application>` element:

  ```xml
  <manifest xmlns:android="http://schemas.android.com/apk/res/android">
      <uses-permission android:name="android.permission.VIBRATE"/>
      <application ...>
  ```

- **iOS** needs no configuration. On web and desktop the call is a no-op, and devices without a haptic engine, or with system haptics turned off, stay silent.

</details>

<details>
<summary><b>Confirming a dismissal</b></summary>

`onWillDismiss` is asked before a release or `DismissiblePage.dismiss` dismisses the page. Return `false` (or a future completing with `false`) to keep it. While a future is pending, the page is held where it is and ignores further drags.

```dart
DismissiblePage(
  onWillDismiss: () async => await confirmDiscardChanges(context) ?? false,
  onDismissStart: () => debugPrint('leaving'),
  onDismissed: () => Navigator.of(context).pop(),
  child: const SizedBox.expand(),
)
```

`onDismissStart` fires right before `onDismissed`, after the confirmation. If the page's route is popped while a future is pending, for example with the back button, the answer is ignored.

</details>

<details>
<summary><b>Following the page</b></summary>

`DismissiblePage.of(context)` (or `maybeOf`) returns a handle with `isDragging`, `isDismissing`, `progress`, `offset` and `dismiss()`. It is a `Listenable`, so a `ListenableBuilder` can follow the drag without wiring `onDragUpdate`:

```dart
ListenableBuilder(
  listenable: DismissiblePage.of(context),
  builder: (context, _) =>
      LinearProgressIndicator(value: DismissiblePage.of(context).progress),
)
```

`onDragEvent` reports the same lifecycle as `onDragStart`, `onDragUpdate`, `onDragEnd` and `onDragCancel` through one callback over the sealed `DismissiblePageEvent`.

</details>

<details>
<summary><b>Fading the page on dismiss</b></summary>

To fade out the page content as it is dragged away, wrap your content in a `ListenableBuilder` driven by `DismissiblePage.of(context)`. Pass your page content to `child` so it is cached and never rebuilt during drag updates:

```dart
DismissiblePage(
  onDismissed: () => Navigator.of(context).pop(),
  child: Builder(
    builder: (context) {
      final handle = DismissiblePage.of(context);
      return ListenableBuilder(
        listenable: handle,
        builder: (context, child) => Opacity(
          opacity: (1.0 - handle.progress).clamp(0.0, 1.0),
          child: child,
        ),
        child: const MyPageContent(), // Cached: zero rebuilds while dragging!
      );
    },
  ),
)
```

</details>

<details>
<summary><b>Zoomable images with InteractiveViewer</b></summary>

Flutter's `InteractiveViewer` absorbs multi-touch pinches and single-finger pans, and does not emit `ScrollNotification`s.

> [!NOTE]
> `DismissibleInteractiveViewer` is **not part of the core package**—it is an example component provided in the demo app that bridges `InteractiveViewer` with `DismissiblePage` by dispatching standard Flutter scroll notifications.

To coordinate pinch-to-zoom, panning, and pull-down-to-dismiss without gesture arena conflicts, drop [`DismissibleInteractiveViewer`](example/lib/demo/scenarios/dismissible_interactive_viewer.dart) into your project:

```dart
DismissiblePage(
  onDismissed: () => Navigator.of(context).pop(),
  direction: DismissiblePageDismissDirection.down,
  gesture: const DismissiblePageGesture(
    dragRegion: DismissibleInteractiveViewer.dragRegion,
  ),
  child: DismissibleInteractiveViewer(
    child: Image.network(imageUrl),
  ),
)
```

See the full implementation in [dismissible_interactive_viewer.dart](example/lib/demo/scenarios/dismissible_interactive_viewer.dart).

For a gallery that is also swiped sideways, see the [photo viewer](example/lib/demo/showcase/photos.dart) of the demo. It sets `enabled: false` during a pinch and while the photo is zoomed, and makes the `InteractiveViewer` slower to claim the drag of one finger until then.

</details>

<details>
<summary><b>Custom backgrounds and radii</b></summary>

`DismissiblePageBackground.custom((progress) => color)` and `DismissiblePageRadius.custom((progress) => radius)` compute the value from the drag progress (0 to 1), for transitions the presets can't express.

</details>

<details>
<summary><b>Dismissing from code</b></summary>

`DismissiblePage.dismiss(context)` closes the page with the same motion as a swipe: it winds up slightly, then accelerates off-screen towards `side` (by default the side `direction` dismisses towards) while `onDismissed` runs.

```dart
Builder(
  builder: (context) => IconButton(
    onPressed: () => DismissiblePage.dismiss(context),
    icon: const Icon(Icons.close),
  ),
)
```

The context must be inside the page. Use a `Builder` when the button is built by the widget that creates the `DismissiblePage`.

</details>

<details>
<summary><b>Avoiding accidental dismissals</b></summary>

Dismissing needs clear intent, and the defaults lean towards keeping the page:

- A release past the threshold that drifts back towards the origin (faster than `cancelVelocity`) cancels, even though the page was far enough.
- A fling only dismisses before the threshold when it is fast (`flingVelocity`) and the page has already moved `flingMinDistance`.
- A pull on a scrollable only dismisses the page when the gesture began at that edge. Scrolling quickly to the top and carrying on stays a scroll. Lift and pull again to dismiss.
- A pull that grabs a list while it still bounces at its edge moves the page too, but dismisses by distance only (`dismissThresholds`), never by fling speed, so repeated flicks to the top don't close the page by speed.
- Dragging a scrollbar thumb only scrolls the list. A drag that your code forwards with `ScrollPosition.drag` counts as one unless its `DragStartDetails` have a `kind` or `sourceTimeStamp`, so pass on the ones you received.
- `onDragUpdate` reports `details.willDismiss`, true while letting go would dismiss by distance, so you can show a "release to close" hint.

If the page contains something draggable that competes with the dismiss gesture, such as a zoomable image or a slider, set `enabled: false` while it is in use.

</details>

<details>
<summary><b>Accessibility</b></summary>

Screen readers can dismiss the page with their dismiss gesture unless `direction` is `none`. Always set `semanticLabel`: without it, a screen reader can stop on the page without announcing a name.

</details>

## Migration

<details>
<summary><b>Breaking API changes</b></summary>

- Use `DismissiblePage(child: ...)` or `DismissiblePage.builder(builder: ...)`. Content is required and can't be specified both ways.
- Rename `DismissiblePageDismissDirection.multi` to `.all`. `direction` now defaults to `all` (it was `vertical`), so pass `direction: DismissiblePageDismissDirection.vertical` to keep the old behavior.
- Rename `overallDragValue` to `progress`, including constructor arguments and the key returned by `DismissiblePageDragUpdateDetails.toMap()`.
- Replace direction keys in `dismissThresholds` with `DismissiblePageSide` keys. Expand a vertical threshold into up/down entries, horizontal into start/end, and multi into all four sides. Map `startToEnd` to `end` and `endToStart` to `start`.
- Threshold values now measure page displacement rather than visual progress. To preserve an old distance threshold, multiply its effective value by the old `maxTransformValue`. The old default distance was `0.15 * 0.4 = 0.06`, the new default is `0.18` of the page dimension. Diagonal thresholds are evaluated independently for each axis.
- `dragSensitivity`, `minScale` and `maxTransformValue` moved into `transform: DismissiblePageTransform(...)`.
- `dismissThresholds`, `flingVelocity`, `flingMinDistance` and `cancelVelocity` moved into `gesture: DismissiblePageGesture(...)`.
- `reverseDuration` is now `DismissiblePageRebound.curve(duration: ...)`.
- `DismissiblePageRebound` and `DismissiblePageExit` are sealed classes. Test variants with `is DismissiblePageSpringRebound` and so on instead of `isSpring`.
- `DismissiblePageDragUpdateDetails` compares all of its fields, not only `offset`.
- `GlobalKeyExtension.globalPaintBounds` was removed.
- Since 3.0.0 the configuration and detail classes, such as `DismissiblePageGesture` and `DismissiblePageDragUpdateDetails`, are `final` and can't be extended, implemented or mocked.

`background` and `borderRadius` remain widget arguments.

</details>

## Contributing

PRs are welcome. Target `main`: CI and performance benchmarks run for pull requests targeting `main`, and demo deployment runs on pushes to `main`.

Two checks keep sheets smooth:

- `flutter test` looks at every millisecond of a sheet's movements and fails when it jumps (`test/dismissible_sheet_motion_test.dart`).
- `scripts/run_perf_benchmarks.sh` measures real frames in profile mode, for every pull request and before every release. CI runs it on an Android emulator, which has no real GPU, so only build times count there. Before a release, also run it with `--android` on a real phone.

---

<div align="center">

Made by [Tornike](https://www.linkedin.com/in/thornike/) · [MIT License](LICENSE)

If this package helps you, a ⭐ on GitHub means a lot.

</div>
