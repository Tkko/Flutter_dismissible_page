<div align="center">

# Dismissible Page

**Pages and sheets that follow the finger, for Flutter.**

Drag a page away in any direction, pull a sheet up until it becomes a page, and change your mind halfway.

[![Pub](https://img.shields.io/pub/v/dismissible_page.svg)](https://pub.dev/packages/dismissible_page)
[![CI](https://github.com/Tkko/Flutter_dismissible_page/actions/workflows/ci.yml/badge.svg)](https://github.com/Tkko/Flutter_dismissible_page/actions/workflows/ci.yml)
[![Stars](https://img.shields.io/github/stars/Tkko/Flutter_dismissible_page.svg?style=flat&logo=github&colorB=deeppink&label=stars)](https://github.com/Tkko/Flutter_dismissible_page)
[![Style](https://img.shields.io/badge/style-effective_dart-40c4ff.svg)](https://github.com/tenhobi/effective_dart)
[![License: MIT](https://img.shields.io/badge/license-MIT-purple.svg)](LICENSE)

[Live demo](https://tkko.github.io/Flutter_dismissible_page) · [Install](#install) · [Page](#page) · [Sheet](#sheet) · [How do I...](#how-do-i) · [Good to know](#good-to-know) · [pub.dev](https://pub.dev/packages/dismissible_page) · [Changelog](CHANGELOG.md)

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

## Install

```bash
flutter pub add dismissible_page
```

```dart
import 'package:dismissible_page/dismissible_page.dart';
```

It works on Android, iOS, web, macOS, Windows and Linux, and has no dependencies except Flutter.

## Which one do I need?

| You want | Use |
| :--- | :--- |
| A page that is dragged away, such as a photo or a story | [`DismissiblePage`](#page) |
| A sheet for a choice, a form or comments | [`context.showDismissibleSheet`](#sheet) |
| A sheet with several sizes, or one that opens into a page | [Snap points](#3-add-snap-points) |
| A sheet that stays on the page, such as over a map | [`DismissibleSheet`](#5-keep-the-sheet-on-the-page-and-move-it-from-code) |
| Any of them with `go_router` | [`TransparentPage` and `DismissibleSheetPage`](#go_router) |

## Page

### 1. Make a page you can drag away

Wrap it in a `DismissiblePage`, and open it with `pushTransparentRoute`, so that the page below shows while you drag:

```dart
class PhotoPage extends StatelessWidget {
  const PhotoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DismissiblePage(
      onDismissed: () => Navigator.of(context).pop(),
      child: Image.network('https://picsum.photos/800'),
    );
  }
}

// In a button of the page below:
context.pushTransparentRoute(const PhotoPage());
```

It can be dragged in any direction. To allow only one, set `direction`, such as `DismissiblePageDismissDirection.down`.

### 2. Let the photo fly

Wrap the photo in a `Hero` on both pages, with the same `tag`. It then flies back from wherever you let go:

```dart
Hero(
  tag: 'photo',
  child: Image.network('https://picsum.photos/800'),
)
```

### 3. Add a list

Use `DismissiblePage.builder`, and give its `controller` to the list. The list scrolls as usual. When it is at the top, pulling down drags the page:

```dart
DismissiblePage.builder(
  onDismissed: () => Navigator.of(context).pop(),
  direction: DismissiblePageDismissDirection.down,
  builder: (context, controller) => Material(
    child: ListView.builder(
      controller: controller,
      itemCount: 50,
      itemBuilder: (context, index) => ListTile(title: Text('Item $index')),
    ),
  ),
)
```

### 4. Add a close button

It moves the page away like a swipe, and then calls `onDismissed`. The `Builder` gives it a `context` from inside the page:

```dart
Builder(
  builder: (context) => IconButton(
    onPressed: () => DismissiblePage.dismiss(context),
    icon: const Icon(Icons.close),
  ),
)
```

## Sheet

### 1. Open a sheet

```dart
context.showDismissibleSheet<void>(
  builder: (context, controller) => const Material(
    child: SizedBox(
      height: 200,
      child: Center(child: Text('Swipe me down')),
    ),
  ),
);
```

A sheet has no background of its own, so wrap the content in a `Material`. It is as tall as its content, up to 90% of the screen, and stays above the keyboard.

### 2. Add a list, and get a result

Give the `controller` to the list, as in a page. `closeDismissibleSheet` closes the sheet and returns a value:

```dart
final picked = await context.showDismissibleSheet<int>(
  builder: (context, controller) => Material(
    child: ListView.builder(
      controller: controller,
      itemCount: 50,
      itemBuilder: (context, index) => ListTile(
        title: Text('Item $index'),
        onTap: () => context.closeDismissibleSheet(index),
      ),
    ),
  ),
);
```

`picked` is null when the user swipes the sheet away or taps outside. For a short list, set `shrinkWrap: true`.

### 3. Add snap points

`detents` are the sizes at which the sheet rests. This one opens at 40% of the screen, and becomes a full page when it is pulled up:

```dart
context.showDismissibleSheet<void>(
  detents: const [
    DismissibleSheetDetent.fraction(0.4),
    DismissibleSheetDetent.fullPage(),
  ],
  builder: (context, controller) => Material(
    child: SafeArea(
      bottom: false,
      child: ListView.builder(
        controller: controller,
        itemCount: 50,
        itemBuilder: (context, index) => ListTile(title: Text('Item $index')),
      ),
    ),
  ),
);
```

### 4. Keep a button at the bottom

With `detents`, the bottom of the content is below the screen until the sheet is fully open. A `DismissibleSheetVisibleArea` is only as large as the part you can see, so put the button in one, on top of the list:

```dart
Stack(
  children: [
    ListView.builder(
      controller: controller,
      padding: const EdgeInsets.only(bottom: 96), // Room for the button
      itemCount: 50,
      itemBuilder: (context, index) => ListTile(title: Text('Item $index')),
    ),
    DismissibleSheetVisibleArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: FilledButton(
            onPressed: () => context.closeDismissibleSheet(),
            child: const Text('Save'),
          ),
        ),
      ),
    ),
  ],
)
```

### 5. Keep the sheet on the page, and move it from code

`DismissibleSheet` is a widget for the top of a `Stack`, such as a mini player or a sheet over a map. What is behind it stays usable. A `DismissibleSheetController` moves it, and also works for the sheets above:

```dart
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  static const small = DismissibleSheetDetent.pixels(120);
  static const large = DismissibleSheetDetent.fraction(0.9);

  final sheet = DismissibleSheetController();

  @override
  void dispose() {
    sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: FilledButton(
              onPressed: () => sheet.animateTo(large),
              child: const Text('Open player'),
            ),
          ),
          DismissibleSheet(
            sheetController: sheet,
            detents: const [small, large],
            builder: (context, controller) => Material(
              child: ListView.builder(
                controller: controller,
                itemCount: 50,
                itemBuilder: (context, index) =>
                    ListTile(title: Text('Song $index')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

## go_router

Return a `TransparentPage` or a `DismissibleSheetPage` from `pageBuilder`, and open it as any other route, such as with `context.push('/photo')`:

```dart
GoRoute(
  path: '/photo',
  pageBuilder: (context, state) => TransparentPage<void>(
    key: state.pageKey,
    child: const PhotoPage(),
  ),
),
GoRoute(
  path: '/hello',
  pageBuilder: (context, state) => DismissibleSheetPage<void>(
    key: state.pageKey,
    builder: (context, controller) => const Material(
      child: SizedBox(height: 200, child: Center(child: Text('Hello'))),
    ),
  ),
),
```

## How do I...

| | Page | Sheet |
| :--- | :--- | :--- |
| Close it from code | `DismissiblePage.dismiss(context)` | `context.closeDismissibleSheet(result)` |
| Ask before it closes | `onWillDismiss`, return `false` to stay | A `PopScope` in the sheet |
| Choose where it goes | `direction: DismissiblePageDismissDirection.down` | `side: DismissiblePageSide.up` |
| Turn dragging off | `enabled: false` | `enableDrag: false` |
| Follow the drag | `DismissiblePage.of(context)`, a `Listenable` | Your `DismissibleSheetController`, a `Listenable` |
| Change the look | `background`, `borderRadius` | `style: DismissibleSheetStyle(...)` |

`onWillDismiss` is for swipes and `DismissiblePage.dismiss`. For the back button, add a `PopScope`.

More to copy:

- [Zoom a photo and drag it away](example/lib/demo/scenarios/dismissible_interactive_viewer.dart)
- [Fade the page while it is dragged](example/lib/demo/scenarios/fade_dismiss.dart)
- [Forms and the keyboard](example/lib/demo/sheets/form_sheets.dart)
- [Steps in a sheet](example/lib/demo/sheets/navigation_sheets.dart)

Every option is explained in the [API reference](https://pub.dev/documentation/dismissible_page/latest/), and in your editor.

## Good to know

If something doesn't work, it is usually one of the first three:

- **The list doesn't move the page or the sheet.** Give it the `controller` from the `builder`.
- **The sheet is see-through.** Wrap its content in a `Material`.
- **The close button does nothing.** Its `context` has to come from inside the page or the sheet. Use the one of the `builder`, or add a `Builder`.
- **`NestedScrollView`** can't drag a page or a sheet. Use a `CustomScrollView` with slivers.
- **`RefreshIndicator`** uses the same pull as the sheet. Give its list a `ScrollController` of its own, and drag the sheet by what is outside of the list, such as a title.
- **`MediaQuery.viewInsets`** is empty in a sheet, because the sheet already moves above the keyboard. For the height, use `DismissibleSheet.keyboardInsetOf(context)`.
- **Screen readers** need a name for the page or the sheet. Set its `semanticLabel`.
- **Android's back gesture** moves the sheet along. Below Android 16, turn that on with `android:enableOnBackInvokedCallback="true"` in the `<application>` of your manifest.

Upgrading? Breaking changes are in the [changelog](CHANGELOG.md).

## Contributing

PRs to `main` are welcome. Run `flutter test` first. If you change how things move, also run `scripts/run_perf_benchmarks.sh`.

---

<div align="center">

Made by [Tornike](https://www.linkedin.com/in/thornike/) · [MIT License](LICENSE)

If this package helps you, a ⭐ on GitHub means a lot.

</div>
