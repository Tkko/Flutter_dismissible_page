import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// A form that is taller than what the keyboard leaves of the screen.
Future<void> openAddressSheet(BuildContext context) async {
  final city = await context.showDismissibleSheet<String>(
    semanticLabel: 'New address',
    style: sheetDemoStyle,
    dismissKeyboardOnDrag: true,
    builder: (_, controller) => _AddressSheet(controller: controller),
  );
  if (city == null || !context.mounted) return;
  showSheetResult(context, 'Address in $city saved');
}

class _AddressSheet extends StatefulWidget {
  const _AddressSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends State<_AddressSheet> {
  static const _fields = [
    ('Full name', TextInputType.name),
    ('Street and number', TextInputType.streetAddress),
    ('Postcode', TextInputType.number),
    ('City', TextInputType.text),
    ('Phone', TextInputType.phone),
    ('Delivery notes (optional)', TextInputType.text),
  ];

  final _form = GlobalKey<FormState>();
  String _city = '';

  void _save() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    Navigator.of(context).pop(_city);
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'New address',
        footer: FilledButton(
          onPressed: _save,
          child: const Text('Save address'),
        ),
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            controller: widget.controller,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            // Without it, "next" goes to the button that covers the next field.
            child: FocusTraversalGroup(
              child: Column(
                children: [
                  for (final (index, (label, type)) in _fields.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextFormField(
                        keyboardType: type,
                        textInputAction: index < _fields.length - 1
                            ? TextInputAction.next
                            : TextInputAction.done,
                        decoration: InputDecoration(labelText: label),
                        validator: (value) =>
                            index < _fields.length - 1 && (value ?? '').isEmpty
                                ? 'Please fill this in'
                                : null,
                        onSaved: (value) {
                          if (label == 'City') _city = value ?? '';
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Asks before it closes, once there is something to lose.
Future<void> openNoteSheet(BuildContext context) async {
  final note = await context.showDismissibleSheet<String>(
    semanticLabel: 'New note',
    style: sheetDemoStyle,
    builder: (_, controller) => _NoteSheet(controller: controller),
  );
  if (note == null || !context.mounted) return;
  showSheetResult(context, 'Note saved');
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _confirmDiscard() async {
    final navigator = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this note?'),
        content: const Text('What you wrote will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep writing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if ((discard ?? false) && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _text,
        builder: (context, value, _) {
          final isEmpty = value.text.trim().isEmpty;
          return PopScope(
            canPop: isEmpty,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _confirmDiscard();
            },
            child: SheetScaffold(
              title: 'New note',
              footer: FilledButton(
                onPressed: isEmpty
                    ? null
                    : () => Navigator.of(context).pop(value.text),
                child: const Text('Save note'),
              ),
              child: SingleChildScrollView(
                controller: widget.controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: TextField(
                  controller: _text,
                  minLines: 4,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Write something, then try to close the sheet',
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// A drawing area with a pan of its own keeps drags in every direction, and the
/// rest of the sheet still moves it.
Future<void> openSignatureSheet(BuildContext context) async {
  final strokes = await context.showDismissibleSheet<int>(
    semanticLabel: 'Sign here',
    style: sheetDemoStyle,
    builder: (_, __) => const _SignatureSheet(),
  );
  if (strokes == null || !context.mounted) return;
  showSheetResult(
    context,
    strokes == 1 ? 'Signed with one stroke' : 'Signed with $strokes strokes',
  );
}

class _SignatureSheet extends StatefulWidget {
  const _SignatureSheet();

  @override
  State<_SignatureSheet> createState() => _SignatureSheetState();
}

class _SignatureSheetState extends State<_SignatureSheet> {
  final _strokes = <List<Offset>>[];

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Sign here',
        actions: [
          IconButton(
            tooltip: 'Clear',
            onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
            icon: const Icon(Icons.undo),
          ),
        ],
        footer: FilledButton(
          onPressed: _strokes.isEmpty
              ? null
              : () => Navigator.of(context).pop(_strokes.length),
          child: const Text('Use signature'),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: const Color(0xfff3f5f4),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (details) => setState(
                    () => _strokes.add([details.localPosition]),
                  ),
                  onPanUpdate: (details) => setState(
                    () => _strokes.last.add(details.localPosition),
                  ),
                  child: CustomPaint(
                    painter: _SignaturePainter(_strokes),
                    child: _strokes.isEmpty
                        ? Center(
                            child: Text(
                              'Draw with your finger',
                              style: DemoText.bodySmall
                                  .copyWith(color: Colors.black45),
                            ),
                          )
                        : const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xff10251a)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      canvas.drawPath(Path()..addPolygon(stroke, false), paint);
    }
  }

  // The strokes are changed in place.
  @override
  bool shouldRepaint(_SignaturePainter oldDelegate) => true;
}
