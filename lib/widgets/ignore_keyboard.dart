import 'package:material_ui/material_ui.dart';

class IgnoreKeyboard extends StatelessWidget {
  final Widget child;
  const IgnoreKeyboard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        viewInsets: media.viewInsets.copyWith(bottom: 0),
        padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
      ),
      child: child,
    );
  }
}
