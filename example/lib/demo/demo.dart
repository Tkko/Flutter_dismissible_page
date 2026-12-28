import 'dart:math';
import 'dart:ui';
import 'package:dismissible_page_example/demo/models/demo_settings.dart';
import 'package:dismissible_page_example/demo/models/models.dart';
import 'package:dismissible_page_example/demo/pages/demo_home.dart';
import 'package:dismissible_page_example/demo/theme/lively_scroll_physics.dart';
import 'package:material_ui/material_ui.dart';

/// Lets a mouse drag lists, like a finger does, and lists bounce everywhere.
class DemoScrollBehavior extends MaterialScrollBehavior {
  const DemoScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const LivelyScrollPhysics(parent: RangeMaintainingScrollPhysics());

  // It would stretch the list on top of the bounce.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

const accentColor = Color(0xff00d573);

void main() => runApp(const AppView());

class AppView extends StatefulWidget {
  const AppView({super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> {
  final _model = DismissiblePageModel();

  @override
  Widget build(BuildContext context) {
    return DemoSettings(model: _model, child: _buildApp());
  }

  Widget _buildApp() => LayoutBuilder(
        builder: (context, constraints) {
          final app = MaterialApp(
            title: 'Dismissible Page',
            debugShowCheckedModeBanner: false,
            // For all routes, so that a mouse can drag every list.
            scrollBehavior: const DemoScrollBehavior(),
            theme: ThemeData(
              primaryColor: accentColor,
              scaffoldBackgroundColor: Colors.white,
              appBarTheme: const AppBarTheme(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
              ),
              chipTheme: const ChipThemeData(selectedColor: accentColor),
              sliderTheme: SliderThemeData(
                activeTrackColor: accentColor,
                activeTickMarkColor: accentColor,
                thumbColor: accentColor,
                inactiveTrackColor: accentColor.withValues(alpha: .2),
              ),
            ),
            home: const DemoHome(),
          );
          return constraints.biggest.shortestSide > 600
              ? _DeviceFrame(space: constraints.biggest, child: app)
              : app;
        },
      );
}

/// A phone in the middle of a large window, such as that of a browser.
class _DeviceFrame extends StatelessWidget {
  const _DeviceFrame({required this.space, required this.child});

  final Size space;
  final Widget child;

  static const _bezel = 12.0;

  @override
  Widget build(BuildContext context) {
    final height = min(900.0, space.height - 48);
    final screen = Size(min(430, height * 0.5), height - _bezel * 2);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xffe9ecf1),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(_bezel),
            decoration: BoxDecoration(
              color: const Color(0xff15171c),
              borderRadius: BorderRadius.circular(48),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 48,
                  offset: Offset(0, 20),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(36),
              child: SizedBox.fromSize(
                size: screen,
                // The app is as large as this screen, not as the window.
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(size: screen),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
