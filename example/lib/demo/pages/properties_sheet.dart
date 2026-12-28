import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/models/demo_settings.dart';
import 'package:dismissible_page_example/demo/models/models.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/app_chip.dart';
import 'package:material_ui/material_ui.dart';

/// Changes how every page of the demo behaves.
Future<void> showPropertiesSheet(BuildContext context) {
  final model = DemoSettings.of(context);
  return context.showDismissibleSheet<void>(
    semanticLabel: 'Properties',
    style: sheetDemoStyle,
    builder: (_, controller) =>
        PropertiesSheet(model: model, controller: controller),
  );
}

class PropertiesSheet extends StatefulWidget {
  const PropertiesSheet({
    required this.model,
    required this.controller,
    super.key,
  });

  final DismissiblePageModel model;
  final ScrollController controller;

  @override
  State<PropertiesSheet> createState() => _PropertiesSheetState();
}

class _PropertiesSheetState extends State<PropertiesSheet> {
  DismissiblePageModel get _model => widget.model;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Properties',
        child: ListView(
          controller: widget.controller,
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Text(
              'They apply to every page of this demo',
              style: DemoText.caption.copyWith(color: Colors.black54),
            ),
            _Group(
              title: 'Behavior',
              children: [
                _toggle(
                  'enabled',
                  _model.enabled,
                  (value) => _model.enabled = value,
                ),
                _toggle(
                  'isFullScreen',
                  _model.isFullScreen,
                  (value) => _model.isFullScreen = value,
                ),
                _toggle(
                  'continueOnDismiss',
                  _model.continueOnDismiss,
                  (value) => _model.continueOnDismiss = value,
                ),
                _toggle(
                  'thresholdHaptics',
                  _model.thresholdHaptics,
                  (value) => _model.thresholdHaptics = value,
                ),
              ],
            ),
            _Group(
              title: 'Direction',
              children: [
                for (final direction in DismissiblePageDismissDirection.values)
                  AppChip(
                    title: direction.name,
                    isSelected: direction == _model.direction,
                    onSelected: () =>
                        setState(() => _model.direction = direction),
                  ),
              ],
            ),
            _Group(
              title: 'Rebound',
              children: [
                for (final kind in ReboundKind.values)
                  if (kind != ReboundKind.custom)
                    AppChip(
                      title: kind.name,
                      isSelected: kind == _model.reboundKind,
                      onSelected: () =>
                          setState(() => _model.selectRebound(kind)),
                    ),
              ],
            ),
            _Group(
              title: 'Exit',
              children: [
                for (final kind in ExitKind.values)
                  AppChip(
                    title: kind.label,
                    isSelected: kind == _model.exitKind,
                    onSelected: () => setState(() => _model.exitKind = kind),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) =>
      AppChip(
        title: title,
        isSelected: value,
        onSelected: () => setState(() => onChanged(!value)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: DemoText.bodyStrong),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: children),
          ],
        ),
      );
}
