// The step state of a three-step checkout.
//
// One route, three bodies: the step index decides what is drawn, the furthest
// reached decides what the strip lets the customer tap, and each step's
// Continue is gated by the state that already exists (the cart, the address
// book, the quote). Nothing here owns any of that state - these tests pin the
// rules, not a copy of the answers.
import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// A checkout whose three steps are all filled in, unless a test says
  /// otherwise.
  CheckoutSteps steps({
    bool cart = true,
    bool address = true,
    bool payment = true,
  }) => CheckoutSteps(
    cartValid: () => cart,
    addressValid: () => address,
    paymentValid: () => payment,
  );

  test('a checkout opens on the cart', () {
    final s = steps();
    expect(s.step, CheckoutStep.cart);
    expect(s.reachable, {0});
  });

  test('Continue moves forward one step and no further', () {
    final s = steps();
    s.next();
    expect(s.step, CheckoutStep.address);
    s.next();
    expect(s.step, CheckoutStep.payment);
    s.next();
    expect(s.step, CheckoutStep.payment,
        reason: 'the last step has no step after it');
  });

  test('a step that is not filled in refuses to be left', () {
    final s = steps(address: false);
    s.next();
    expect(s.step, CheckoutStep.address,
        reason: 'the cart is valid, so it is left: the address step is where '
            'the customer fixes the address');
    expect(s.canContinue, isFalse,
        reason: 'and the address step itself will not be left');
    s.next();
    expect(s.step, CheckoutStep.address, reason: 'Continue is refused there');
  });

  test('a step ahead of the furthest reached cannot be tapped', () {
    final s = steps();
    s.goTo(CheckoutStep.payment);
    expect(s.step, CheckoutStep.cart,
        reason: 'nothing may jump over a step the customer has not reached');
  });

  test('a step already reached can be tapped back to', () {
    final s = steps();
    s.next();
    s.next();
    expect(s.step, CheckoutStep.payment);
    s.goTo(CheckoutStep.cart);
    expect(s.step, CheckoutStep.cart);
    expect(s.reachable, {0, 1, 2},
        reason: 'the furthest reached stays reached after going back');
  });

  test('back from the payment step is the address step', () {
    final s = steps();
    s.next();
    s.next();
    s.back();
    expect(s.step, CheckoutStep.address);
    s.back();
    expect(s.step, CheckoutStep.cart);
    s.back();
    expect(s.step, CheckoutStep.cart,
        reason: 'the first step is where back stops: the screen closes instead');
  });

  test('an emptied cart clamps to the first step and forgets the rest', () {
    final s = steps();
    s.next();
    s.next();
    s.clampToCart();
    expect(s.step, CheckoutStep.cart);
    expect(s.reachable, {0});
    s.next();
    expect(s.step, CheckoutStep.address,
        reason: 'the flow is walkable again from the start');
  });

  test('moving between steps does not touch the state behind them', () {
    // The three things that must not reset - the chosen time, the applied
    // promo, the checkout key - are not reachable from here by design: this
    // object holds an index and a furthest, and asks callbacks for everything
    // else. A test that counted calls proves the asking does not mutate.
    var cartAsks = 0;
    var addressAsks = 0;
    var paymentAsks = 0;
    final s = CheckoutSteps(
      cartValid: () => cartAsks++ >= 0,
      addressValid: () => addressAsks++ >= 0,
      paymentValid: () => paymentAsks++ >= 0,
    );
    s.next();
    s.next();
    s.back();
    s.goTo(CheckoutStep.payment);
    // validity is a question, never a write: one ask per Continue, and the
    // goTo on the step already in hand asks nothing at all
    expect(cartAsks, 1);
    expect(addressAsks, 1);
    expect(paymentAsks, 0);
    expect(s.step, CheckoutStep.payment);
  });
}
