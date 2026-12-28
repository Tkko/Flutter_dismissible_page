# Dismissible Page examples

- [`lib/main.dart`](lib/main.dart): the smallest example of a page and of a sheet.
- [`lib/demo`](lib/demo): the [live demo](https://tkko.github.io/Flutter_dismissible_page).

```bash
flutter run                              # the small example
flutter run --target=lib/demo/demo.dart  # the demo
```

## Showcase

| Screen | What to look at |
| :--- | :--- |
| [Maps](lib/demo/showcase/maps.dart) | A persistent sheet with three snap points, and buttons that ride on it |
| [Music player](lib/demo/showcase/music_player.dart) | One sheet from mini player to full page, without a route or a hero |
| [Short video](lib/demo/showcase/short_video.dart) | A page that makes room for its sheet, and a field above the keyboard |
| [Stories](lib/demo/showcase/stories.dart) | A cube of pages, and a hero back to another avatar than it came from |
| [Photos](lib/demo/showcase/photos.dart) | Paging, zooming and dragging away on the same photo |
| [Today](lib/demo/scenarios/today.dart) | Cards that expand into pages |
| [Share sheet](lib/demo/showcase/share_sheet.dart) | A sheet on top of a sheet that returns a result |

The photos in [`assets/photos`](assets/photos) are from Unsplash, under its [license](https://unsplash.com/license).

## Recordings

`../scripts/record_demos.sh` renders the recordings of the README into [`media`](media), without a device. It needs `ffmpeg`.
