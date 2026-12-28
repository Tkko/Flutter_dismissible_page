import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/models/demo_settings.dart';
import 'package:dismissible_page_example/demo/models/models.dart';
import 'package:material_ui/material_ui.dart';

/// A [DismissiblePage] configured from the shared demo settings, so the
/// Properties sheet and the Motion Lab apply to every screen that uses it.
///
/// A screen overrides only what is intrinsic to it: a bottom sheet leaves
/// downwards and a chat swipes back, whatever the direction chip says.
class DismissibleDemo extends StatelessWidget {
  /// Defaults to the demo-wide settings from [DemoSettings].
  final DismissiblePageModel? pageModel;
  final Widget child;
  final DismissiblePageBackground? background;
  final DismissiblePageDismissDirection? direction;
  final DismissiblePageRadius? borderRadius;
  final double? minScale;
  final ValueChanged<DismissiblePageDragUpdateDetails>? onDragUpdate;

  /// Turns the gestures off for a while, for example while a photo is zoomed.
  final bool enabled;

  /// Whether a Hero flight is this screen's exit. The page then stays where it
  /// was released instead of also sliding away.
  final bool exitsThroughHero;

  const DismissibleDemo({
    super.key,
    this.pageModel,
    required this.child,
    this.background,
    this.direction,
    this.borderRadius,
    this.minScale,
    this.onDragUpdate,
    this.enabled = true,
    this.exitsThroughHero = false,
  });

  @override
  Widget build(BuildContext context) {
    final model = pageModel ?? DemoSettings.of(context);
    return DismissiblePage(
      onDismissed: () => Navigator.of(context).pop(),
      onDragUpdate: onDragUpdate,
      isFullScreen: model.isFullScreen,
      borderRadius: borderRadius ?? model.borderRadius,
      transform: model.transformWith(minScale: minScale),
      direction: direction ?? model.direction,
      enabled: enabled && model.enabled,
      background: background ?? model.background,
      gesture: model.gesture,
      dragStartBehavior: model.dragStartBehavior,
      hitTestBehavior: model.behavior,
      motion: exitsThroughHero
          ? model.motionWith(continueOnDismiss: false)
          : model.motion,
      child: child,
    );
  }
}
