/// Text sizes of the display, in cells of a 96 x 31 grid.
library;

enum Sz {
  large(6, 9, 4),
  medium(6, 6, 3),
  tiny(4, 5, 2);

  const Sz(this.adv, this.h, this.axis);

  /// Cells taken by one character, and by one line.
  final int adv, h;

  /// Line of the character that sits on the maths axis.
  final int axis;
}
