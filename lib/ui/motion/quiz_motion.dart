import 'package:flutter/widgets.dart';

import 'reveal.dart';

/// Short helper used by the quiz screens for staggered question/option
/// entrance without changing quiz logic or state.
extension QuizMotionX on Widget {
  Widget enter(BuildContext context, {int order = 0}) {
    return Reveal(order: order, child: this);
  }
}
