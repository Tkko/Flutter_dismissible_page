import 'package:material_ui/material_ui.dart';

/// A photo that never leaves a hole: a soft color stands in while it loads,
/// which takes a moment on the web.
class DemoImage extends StatelessWidget {
  const DemoImage(this.asset, {this.fit = BoxFit.cover, super.key});

  final String asset;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        fit: fit,
        frameBuilder: (context, child, frame, wasLoaded) =>
            wasLoaded || frame != null
                ? child
                : const ColoredBox(color: Color(0xffe9edf3)),
      );
}
