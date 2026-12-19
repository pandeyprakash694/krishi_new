import 'package:flutter_test/flutter_test.dart';
import 'package:krishi_kranti/services/receipt_validator.dart';

void main() {
  group('ReceiptValidator.hasValidAmount', () {
    const validAmounts = [250, 260];

    test('accepts whole and zero-decimal amounts', () {
      expect(
        ReceiptValidator.hasValidAmount('paid Rs 250', validAmounts),
        isTrue,
      );
      expect(
        ReceiptValidator.hasValidAmount('paid NPR 250.00', validAmounts),
        isTrue,
      );
      expect(
        ReceiptValidator.hasValidAmount('total: Rs. 260.00', validAmounts),
        isTrue,
      );
      expect(
        ReceiptValidator.hasValidAmount(
          'transaction amount 250. 00\ntotal amount 250. 00',
          validAmounts,
        ),
        isTrue,
      );
    });

    test('ignores decimals but not larger numbers', () {
      expect(
        ReceiptValidator.hasValidAmount('amount 250.50', validAmounts),
        isTrue,
      );
      expect(
        ReceiptValidator.hasValidAmount('amount 2500.00', validAmounts),
        isFalse,
      );
      expect(
        ReceiptValidator.hasValidAmount('amount 1260.00', validAmounts),
        isFalse,
      );
    });
  });
}
