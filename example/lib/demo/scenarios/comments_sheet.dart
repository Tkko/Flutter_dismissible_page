import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a bottom sheet with a long list and a text field. Pull the list down
/// from its top, drag the header or tap outside to close it.
Future<void> showCommentsSheet(BuildContext context) =>
    context.showDismissibleSheet<void>(
      semanticLabel: 'Comments',
      style: const DismissibleSheetStyle(
        barrierLabel: 'Close comments',
        edgeColor: Colors.white,
      ),
      builder: (context, controller) => CommentsSheet(controller: controller),
    );

class CommentsSheet extends StatelessWidget {
  const CommentsSheet({required this.controller, super.key});

  final ScrollController controller;

  static const _comments = [
    ('Nino', 'The list hands over to the sheet without lifting the finger.'),
    ('Luka', 'Scroll down first, then pull: the sheet stays where it is.'),
    ('Ana', 'A quick flick from the top closes it too.'),
    ('Giorgi', 'Open the keyboard, the sheet moves above it.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: Column(
        children: [
          Container(
            width: 42,
            height: 5,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const Text('Comments', style: DemoText.heading),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              controller: controller,
              padding: EdgeInsets.zero,
              itemCount: 40,
              itemBuilder: (context, index) {
                final (name, text) = _comments[index % _comments.length];
                return ListTile(
                  leading: CircleAvatar(child: Text(name[0])),
                  title: Text(name, style: DemoText.plainSemiBold),
                  subtitle: Text(text, style: DemoText.caption),
                );
              },
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: InputDecoration(hintText: 'Add a comment'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
