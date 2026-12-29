# RFC 0001: Sheets in `dismissible_page`

- **Status:** released in 3.1.0
- **Date:** 2026-12-28
- **Code:** [#85](https://github.com/Tkko/Flutter_dismissible_page/pull/85)

## Summary

Make `dismissible_page` the one small, dependency-free package for every **surface that is dragged away or snapped into place**: pages, modal and persistent bottom sheets, side and top sheets.

| Part | Content |
| --- | --- |
| **Modal sheets** | From any side, `Page` support for sheets and pages, `enableDrag`, keyboard dismiss on drag, barrier blur, margin |
| **Snap points** | Detents and a controller |
| **Persistent sheets** | A sheet as a part of the page |
| **Motion** | Background scaling, stretching past fully open, opt-in heroes |

All of it ships in one release.

It is an engine without UI: apps bring their own surface, handle and header. We skip multi-page sheets and `NestedScrollView`.

## Why

- A `DismissiblePage` aligned to the bottom already behaves like a good sheet. The hard part, handing a drag over between a list and the page, is done and tested.
- One engine for pages and sheets means one feel, and one place to fix bugs, in every app that uses it.

## Scope

**Goals**
- Closing a sheet from its list works by default, with no setup beyond passing the controller.
- No dependencies, no Material or Cupertino imports, Flutter 3.27+.
- No breaking API change for `DismissiblePage` users in 3.x. The default scrolling of lists in a page does change outside of iOS and macOS, on purpose: one feel for pages and sheets. `DismissiblePageScrollMotion.platform()` keeps the old one.

**Non-goals**

| Not doing | Why |
| --- | --- |
| Multi-page sheets | Animating the size between pages is a large feature of its own. A nested `Navigator` already works in our sheet if its list gets the `controller` |
| `NestedScrollView` | Flutter's position class for it is private. Recommend `CustomScrollView` |
| UI: handles, headers, glass styles, dialog kits | Each app has its own design. The sheet paints no surface, so apps can also put a `BackdropFilter` in their own content |


## Design: modal sheets

### Naming

- `context.showDismissibleSheet`, because `side` puts the sheet anywhere
- `DismissibleSheetPage` holds the options. Its routes are private
- `maxExtentFactor` and `DismissibleSheetDetent.pixels`, because a side sheet has a width

### `Page` support

```dart
GoRoute(
  path: '/comments',
  pageBuilder: (context, state) => DismissibleSheetPage<void>(
    key: state.pageKey,
    builder: (context, controller) => Comments(controller: controller),
  ),
)
```

`DismissibleSheetPage.createRoute` returns a private route that reads every value from `settings`, as Flutter's `MaterialPage` does. The current route stores its values in final fields, so an updated `Page` would not reach an open sheet. One private mixin holds the sheet for both kinds of route, see [Heroes](#heroes).

`TransparentPage` does the same for `TransparentRoute`, so `go_router` users can open a full `DismissiblePage` too.

**Closing rules**, for a swipe, a tap outside and `DismissiblePage.dismiss`:

| Case | Result |
| --- | --- |
| A `PopScope` blocks the pop | It is told about the attempt, and the sheet springs back |
| The sheet has a local history entry | Only that entry is removed, like with the back button |
| The navigator refuses the pop. `go_router` does this for routes with `onExit`, until it has an answer | The sheet comes back |
| A page-based sheet is covered by another route | The sheet stays. Flutter 3.27 asserts when such a route is removed directly |

**Closing from code:** `Navigator.pop` closes the page below when it runs twice, or after an `await` during which the user closed the sheet. Every app had to guard against that itself, so `context.closeDismissibleSheet(result)` only ever closes the sheet around it, together with its local history entries. `context.maybeCloseDismissibleSheet(result)` follows the rules above instead, for a close button.

### Small additions

| Addition | Behaviour |
| --- | --- |
| `enableDrag` (default `true`) | `false` disables the drag and the list pull. The barrier and code can still close the sheet |
| `dismissKeyboardOnDrag` (default `false`) | Unfocuses when a drag starts to move the sheet. The room of the keyboard is kept until the finger lifts, or the sheet would move by both at once |
| `barrierBlur` (default 0) | How strongly to blur what is behind the sheet. A number rather than an `ImageFilter`, so the blur can follow the drag. `BackdropFilter` is in the widgets layer, so it adds no dependency. Off by default, because a full-screen blur is costly on weak devices. It weakens as the sheet is dragged away. Below the weakest blur that is fast, that one fades out instead |
| `margin` (default zero) | Space around the sheet, for a floating look. See below |
| `DismissiblePageGesture.sheet` | The defaults of a sheet, so that changing one value doesn't bring back those of a page |
| `DismissiblePageMotion.sheet` | The same for its motion: a softer spring than that of a page. It overshoots a snap point slightly, but not the largest size: the sheet would have to grow, with a layout for every frame |
| `DismissiblePageMotion.scroll` | How lists in a page or a sheet move. `adaptive()`, the default, is native on iOS and macOS, where a different fling would stand out, and `fling()` elsewhere: it goes further and bounces at the edges. `platform()` changes nothing. Only a list on the page's controller bounces, others would move together with the page |
| `borderRadius` | Clips the content and its shadow. `BorderRadius.zero` doesn't clip, so the content can cast a shadow |

The size and the look (`maxExtentFactor`, `maxWidth`, `borderRadius`, `margin`, `enableStretch`, `barrierColor`, `barrierBlur`, `barrierLabel`, `scaleBackground` and `edgeColor`) are values of `DismissibleSheetStyle`, so that an app sets them once for sheets with and without a router package.

**Margin rules**
- The bottom margin sits above the keyboard, and doesn't collapse when it opens.
- `maxWidth` limits the sheet itself, without the margin.
- The sheet's largest height shrinks so that sheet and margin fit below the status bar.
- The enter and exit distances include the bottom margin. 

### Recipes

Documented and tested, with no new API: tabs, sticky footer, text fields, `AnimatedSize`, nested `Navigator`, and a drag handle that apps can copy.

A list without a controller of its own uses the sheet's on every platform. Flutter shares the primary controller by itself on mobile only, so the sheet turns it on for desktops too. `DismissiblePage` keeps Flutter's default.

Pull-to-refresh and a pull that moves the sheet are the same gesture. A list with `primary: false` or its own controller refreshes, and the sheet moves by its header.

One trap to document, for nested navigators: the page below stays mounted, so after a push the `controller` has **two** lists attached. Pulling the sheet closed still works, but `controller.offset` throws while both are attached. `jumpTo` and `animateTo` would move both lists.

## Design: snap points

### API

```dart
final sheet = DismissibleSheetController();

context.showDismissibleSheet<void>(
  sheetController: sheet,
  detents: const [
    DismissibleSheetDetent.pixels(200),
    DismissibleSheetDetent.fraction(0.5),
    DismissibleSheetDetent.fraction(0.9),
  ],
  initialDetent: const DismissibleSheetDetent.fraction(0.5),
  builder: (context, controller) => Places(controller: controller),
);

sheet.animateTo(const DismissibleSheetDetent.fraction(0.9));
```

- `DismissibleSheetDetent` is a value type. It is not `sealed`, so that a new kind of detent doesn't break a `switch` in an app.
- `DismissibleSheetController` is a `Listenable` with `detent`, `extent` (visible pixels, which follow the transition of a modal sheet too), `expansion` (from 0 at the smallest detent to 1 at the largest), `isAttached`, `animateTo` and `dismiss`. It also notifies when its sheet appears or goes away.
- `animateTo` takes one of the declared detents; another one is an assertion error. It also asserts when no sheet is attached. During a drag, it cancels the drag and then animates. While the sheet is closing, it does nothing. A persistent sheet that left but was not removed comes back.
- Without `detents`, the sheet fits its content. Mixing "fit content" with fixed detents is left out, because one layout can't be both.
- With `detents`, `maxExtentFactor` is not used.

### Model

The sheet is always laid out at its largest detent and moved down to show less. Nothing is laid out again during a drag.

With `H` the height of the largest detent and `h` the height of another one:

| Position | Offset |
| --- | --- |
| Largest detent | `0` |
| Another detent | `H - h` (its *rest offset*) |
| Dismissed | `H` or more |

This suits the engine: a list drag already moves a displaced page back to offset 0 before it scrolls the list. For a sheet, that means "expand first, then scroll".

### Resolving detents

Pixels and fractions can swap order on another screen size, or when the keyboard opens. So detents are resolved at layout:

1. Limit each one to the available height.
2. Sort them by height. Two that end up equal act as one.
3. The largest becomes `H`.

`initialDetent` must be in the list (assertion). Without it, the sheet opens at the lowest detent.

### Full page

`DismissibleSheetDetent.fullPage()` covers all of the space, also the status bar, which every other detent stays clear of.

- **Status bar:** its height is added to `MediaQuery.padding` little by little, over four times that height (at least 192 px) or from the next smaller detent, whichever is closer. The content is only laid out again over that distance. Over the height of the status bar alone, the content would stop while the sheet still grows.
- **Corners** go to 0 over the same distance.
- **Width:** the sheet is laid out as wide as the space, and its content is inset to `maxWidth` until it leaves the next smaller detent. Only a screen wider than `maxWidth` pays for that with a layout per frame.
- **No stretch:** a page has no room above it to be pulled into.

### Release rules

| The sheet is released | Result |
| --- | --- |
| Below the lowest detent, past the dismiss threshold or flung down | Dismiss |
| Below the lowest detent otherwise | Back to the lowest detent |
| Between detents, flung | Next detent in that direction |
| Between detents, slowly | Nearest detent |

- A fling from a higher detent stops at the next one. It never dismisses the sheet.
- The threshold and `progress` are measured from the lowest detent, as a fraction of its height. The barrier stays fully dark until the sheet goes below it.
- With one detent, a sheet behaves as without detents.

### What changes in the code

For a page, "offset is not zero" means two things that detents separate:

| Meaning | New check | Used by |
| --- | --- | --- |
| Moved away from where it rests | `isDisplaced` (offset is not a rest offset) | `endDrag`, `cancelDrag`, denied dismissals, `handOver` |
| Not fully expanded, so the list must not scroll | `isBelowTop` (offset is not 0) | `applyUserOffset`, `_canFollow` |

1. **Arbiter:** `animateToZero` becomes "settle to a rest offset". `reset`, `cancelDrag` and denied dismissals return to the current detent. A plain `DismissiblePage` has one rest offset, 0, so its behaviour must not change.
2. **Hit testing:** the gesture detector sits outside the `Transform` and is opaque over the full height. At a low detent it would swallow taps on the empty area above the sheet, so **a tap outside would not close it**. Using `HitTestBehavior.deferToChild` for sheets fixes this, with no engine change: in a widget test, the tap reached what was behind. The content then needs an opaque wrapper, or a tap on a gap in it would close the sheet.
3. **Enter and exit:** the route slides the sheet by its full height `H`. At a low detent that starts and ends too far below the screen, so the sheet appears late and leaves too fast. It has to slide between `H` and the rest offset.
4. **Keyboard:** when it opens at a low detent, move to the largest one, or the focused field can be off-screen. When it closes, or a field outside the sheet takes it, return to the previous detent, unless the user moved the sheet meanwhile.
5. **Size changes** (rotation, keyboard): keep the current detent and recompute its offset without animating.
   If the app changes the detents during a drag, the sheet stays under the finger.
6. **Lists without our controller:** these only scroll and never move a sheet. Such a list reports a scroll after it happened, so a sheet that followed it would move together with the list. Pages keep the notification fallback, because apps already rely on it.
7. **Lists too short to scroll:** these don't take the drag, so the page's own gesture has to expand the sheet. Both are tested.
8. **Scrolled lists at a small detent:** the list can still be scrolled there, for example after the keyboard closed. A pull towards closing then scrolls it back first, as in a fully open sheet. Moving the sheet instead would close it when the user only wants the top of the list.

### Risks

| Risk | Mitigation |
| --- | --- |
| Regressions in page dismissal | All existing tests pass unchanged. The first commit splits the two checks without changing behaviour |
| Two fingers, where one takes over from the other | Repeat the interruption tests at a low detent |
| A footer is off-screen at low detents | Document it. `extent` lets apps place their own footer |
| No momentum from sheet to list: a fling up stops at the detent | Accepted. Revisit if it feels wrong |

## Design: persistent sheets

A sheet that is part of the page, as in a maps app or a mini player. What is behind it stays usable.

```dart
Stack(
  children: [
    const MapView(),
    DismissibleSheet(
      sheetController: sheet,
      detents: const [
        DismissibleSheetDetent.pixels(120),
        DismissibleSheetDetent.fraction(0.9),
      ],
      builder: (context, controller) => Places(controller: controller),
    ),
  ],
)
```

- It uses the same detents and controller.
- By default it can't be dismissed: a pull below the lowest detent springs back. With `onDismissed`, it can be dragged away, and the app removes it.
- It has no route, so no barrier, no focus trap, and the back button ignores it. An app that wants "back collapses the sheet" adds a `PopScope` and calls the controller.
- Touches outside the visible part reach the page behind, because of `deferToChild`.
- One private widget has the layout (size, keyboard, margin), and both kinds share it.

**Main risks:** two scrollables that both use the primary controller, one in the page and one in the sheet, and keyboard handling inside a `Scaffold` that already resizes for it.

## Design: sides and motion

- **Side and top sheets.** The same view, with the direction in which the sheet leaves as a vector. `start` and `end` follow the text direction.
- **Background scaling** (`scaleBackground`, off by default). It uses `ModalRoute.delegatedTransition`, and follows the drag and the detents. It doesn't run if the page behind is a route with a specific result type, such as `MaterialPageRoute<String>`. That is a limit of the SDK.
- **Stretch** (`enableStretch`, on by default). A pull past fully open follows less and less. The sheet is laid out larger by the gap, so text is not distorted and no gap shows below it. A list scrolls instead. A sheet with an edge margin moves without growing.

### Heroes

`enableHeroes`, off by default. Flutter only flies heroes between `PageRoute`s, so the sheet is one with this option, and a `PopupRoute` without it. The cost of the option: a `RouteObserver<PageRoute>`, as in analytics packages, counts the sheet as a page.

## Design: platform behaviour

| Topic | Behaviour |
| --- | --- |
| **Android's back gesture** | A modal sheet gets up to 48 px narrower, held at its edge, and leaves from there. The scale is uniform, so text is not distorted. A `PopScope`, a local history entry, or a page of a navigator in the sheet goes first, without moving the sheet. For such a page the navigator needs a `NavigatorPopHandler` or predictive page transitions, as anywhere in Flutter. A persistent sheet ignores the gesture |
| **Reduced motion** | With `disableAnimations`, a sheet moves to a detent or off-screen in 5% of the time, as `AnimationController` does for its transition. A drag still follows the finger. iOS reports its setting as `reduceMotion`, which Flutter's own transitions ignore too |
| **Mouse wheel** | It opens the sheet by one detent at a time, and scrolls the list once fully open. It never closes the sheet. Outside the `dragRegion` it only scrolls the list |

**Without `enableDrag`**, the user can't open a sheet to see what a small detent hides. That part is added to `MediaQuery.padding`, so a list without its own `padding`, and a `SafeArea`, end above it.

### Later

A dialog on wide screens, foldables (`anchorPoint`), and a detent of the size of the content.

## Testing

- Every sheet test runs with clamping and bouncing physics.
- Keyboard opening while the sheet is dragged, settling and closing.
- `Page` tests on **Flutter 3.27** as well as the pinned version, because of the `removeRoute` assertion.
- `Page` tests with a refused pop, a local history entry and a covered sheet.
- Detents: every release rule, taps above a low sheet, taps on gaps in the content, short lists, detents that swap order, rotation, two fingers.
- Persistent sheets: taps and scrolls behind the sheet at every detent, and the keyboard inside a `Scaffold`.
- A manual pass on iOS and Android before each release.
- The back gesture on an Essential Phone with Android 15, with edge swipes sent through adb: modal, side, stacked and persistent sheets, detents, `PopScope`, and a navigator in a sheet.

## Alternatives

| Alternative | Why not |
| --- | --- |
| A separate `dismissible_sheet` package | The sheet uses the private arbiter. Splitting makes it public API and doubles the releases |
| Make the current detent the origin and move the route instead | Dismissal code changes less, but every settle has to shift the coordinates, including during an animation or a two-finger drag |

## Settled

- A hard fling from a high detent moves one detent. It never dismisses the sheet.
- Everything ships in one release.
- Heroes are an option, off by default.
- Pulling on after a list reaches its top doesn't move the sheet. The finger has to lift first.

## Not verified

- A field in a sheet with detents, on a real device. The keyboard was tried there in a sheet without detents only.
- A real iPhone. Sheets were tried on a Galaxy S10e (Android 12) and in the iOS 27 simulator.
- Speed on devices weaker than the Essential Phone (2017). `barrierBlur` had three late frames each time there, until it skipped the weakest blurs, which Impeller draws at full resolution. It now fades the weakest fast one instead, which dropped no frame there.
