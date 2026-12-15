import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/core/payment_countdown.dart';
import 'package:xhxx/models/models.dart';

void main() {
  group('payment countdown', () {
    test('uses the server auto-cancel time for unpaid orders', () {
      final deadline = resolvePaymentDeadline(
        status: 1,
        createTime: '2026-12-15 12:00:00',
        autoCancelTime: '2026-12-15 12:30:00',
      );

      expect(deadline, DateTime(2026, 12, 15, 12, 30));
    });

    test('falls back to 30 minutes after creation', () {
      final deadline = resolvePaymentDeadline(
        status: 1,
        createTime: '2026-12-15 12:00:00',
      );

      expect(deadline, DateTime(2026, 12, 15, 12, 30));
    });

    test('does not create a deadline for paid or cancelled orders', () {
      expect(
        resolvePaymentDeadline(
          status: 2,
          createTime: '2026-12-15 12:00:00',
          autoCancelTime: '2026-12-15 12:30:00',
        ),
        isNull,
      );
      expect(
        resolvePaymentDeadline(status: 6, createTime: '2026-12-15 12:00:00'),
        isNull,
      );
    });

    test('remaining time never goes below zero', () {
      final now = DateTime(2026, 12, 15, 12, 31);

      expect(
        paymentRemaining(DateTime(2026, 12, 15, 12, 30), now: now),
        Duration.zero,
      );
    });

    test('formats countdown as hours, minutes and seconds', () {
      expect(
        formatPaymentCountdown(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '01:02:03',
      );
      expect(formatPaymentCountdown(const Duration(minutes: 30)), '00:30:00');
      expect(formatPaymentCountdown(Duration.zero), '00:00:00');
    });

    test('OrderItem parses createTime and derives its payment deadline', () {
      final order = OrderItem.fromJson({
        'orderId': 123,
        'status': 1,
        'actualTotal': 100,
        'createTime': '2026-12-15 12:00:00',
        'orderItems': <dynamic>[],
      });

      expect(order.createTime, '2026-12-15 12:00:00');
      expect(order.paymentDeadline, DateTime(2026, 12, 15, 12, 30));
    });
  });
}
