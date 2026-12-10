import 'package:flutter/widgets.dart';

/// Detects whether [text] is predominantly right-to-left by checking for Arabic
/// script characters. Used to align Arabic question content correctly even when
/// the interface language is English (and vice versa).
TextDirection detectTextDirection(String text) {
  final RegExp arabic = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');
  return arabic.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
}

/// A [Text] wrapper that chooses its base direction from the content itself,
/// leaving mixed-script runs to Flutter's bidirectional layout.
class BidiText extends StatelessWidget {
  const BidiText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: detectTextDirection(text),
      child: Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign ?? TextAlign.start,
      ),
    );
  }
}
