
import 'package:material_ui/material_ui.dart';

class NoteColorPicker extends StatelessWidget {
  final int selectedColor;
  final ValueChanged<int> onColorSelected;

  const NoteColorPicker({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  static const List<int> colors = [
    0xFFFFF1B8,
    0xFFFFD9D9,
    0xFFD8F3DC,
    0xFFDDEBFF,
    0xFFE9DDFB,
    0xFFFFE0BD,
    0xFFE0E0E0,
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      children: colors.map((value) {
        final selected = selectedColor == value;

        return GestureDetector(
          onTap: () => onColorSelected(value),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Color(value),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey.withValues(alpha: 0.35),
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? const Icon(
                    Icons.check,
                    size: 18,
                    color: Colors.black87,
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }
}
