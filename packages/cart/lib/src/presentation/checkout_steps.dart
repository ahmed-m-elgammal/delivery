import 'package:flutter/foundation.dart';

/// The three steps of a checkout, in the order the customer walks them.
enum CheckoutStep {
  /// What the customer is buying.
  cart,

  /// Where it goes, and when.
  address,

  /// What they pay, and the button that places the order.
  payment,
}

/// Which step of the checkout is in hand, and which ones may be entered.
///
/// One object beside the cart's other state objects ([CheckoutScheduling],
/// [CartClear], [CartPromoFlow]) rather than a fourth view model: the three
/// steps share one quote, one promo, one chosen time, one address and one
/// checkout key, so a view model per step would have to hand all of that
/// through a parent and would be the same object with more ways to get out of
/// step.
///
/// Validity is asked of the state that already exists, never copied in: each
/// step gets a callback that answers from the cart, the address book, the quote
/// and the placement, so there is one answer per question.
class CheckoutSteps extends ChangeNotifier {
  CheckoutSteps({
    required bool Function() cartValid,
    required bool Function() addressValid,
    required bool Function() paymentValid,
  }) : _valid = [cartValid, addressValid, paymentValid];

  final List<bool Function()> _valid;

  int _index = 0;
  int _furthest = 0;
  bool _disposed = false;

  /// The step in hand.
  CheckoutStep get step => CheckoutStep.values[_index];

  int get index => _index;

  /// The furthest step the customer has reached. A step past it draws as a
  /// plain ring and is not tappable: the ring is the whole statement, and
  /// there is no toast or shake to explain a control that looks dead.
  int get furthest => _furthest;

  /// Steps the strip may jump to, 0-based: everything reached, and no more.
  Set<int> get reachable => {for (var i = 0; i <= _furthest; i++) i};

  /// Whether the step in hand may be left by its Continue button.
  bool get canContinue => valid(step);

  /// Whether [step] is filled in enough to leave it.
  bool valid(CheckoutStep step) => _valid[step.index]();

  /// Whether the strip may take the customer to [step].
  bool canEnter(CheckoutStep step) => step.index <= _furthest;

  bool get isLast => _index == CheckoutStep.values.length - 1;

  /// Forward, only from a step that is filled in. The button is what gates the
  /// flow; a disabled button always has its reason drawn above it.
  void next() {
    if (!canContinue || isLast) return;
    _index++;
    if (_index > _furthest) _furthest = _index;
    _emit();
  }

  /// One step back, never past the first: on the first step the screen's own
  /// back closes the checkout instead.
  void back() {
    if (_index == 0) return;
    _index--;
    _emit();
  }

  /// The strip's tap. A step ahead of the furthest reached is refused here, so
  /// a tap on it changes nothing at all.
  void goTo(CheckoutStep step) {
    if (!canEnter(step) || step.index == _index) return;
    _index = step.index;
    _emit();
  }

  /// The cart emptied under the flow: there is nothing to be on but the first
  /// step, and nothing reached beyond it.
  void clampToCart() {
    if (_index == 0 && _furthest == 0) return;
    _index = 0;
    _furthest = 0;
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
