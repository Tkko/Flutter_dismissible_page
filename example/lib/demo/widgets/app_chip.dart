import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

class AppChip extends StatelessWidget {
  final VoidCallback onSelected;
  final bool isSelected;
  final String title;
  final double fontSize;
  final FontWeight fontWeight;
  final EdgeInsetsGeometry? padding;

  const AppChip({
    super.key,
    required this.onSelected,
    required this.isSelected,
    required this.title,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w400,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ChoiceChip(
        onSelected: (_) => onSelected(),
        selected: isSelected,
        padding: padding,
        label: Text(
          title,
          style: DemoText.plain.copyWith(
            color: isSelected ? Colors.white : Colors.black,
            fontSize: fontSize,
            fontWeight: fontWeight,
          ),
        ),
      ),
    );
  }
}
