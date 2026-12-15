import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/models/models.dart';

void main() {
  group('OrderDetail.fromJson', () {
    test('uses nested orderItems orderId when top-level orderId is absent', () {
      final detail = OrderDetail.fromJson({
        'status': 2,
        'actualTotal': 100,
        'total': 100,
        'transfee': 0,
        'orderItems': [
          {'orderId': 987654321},
        ],
      });

      expect(detail.id, 987654321);
    });

    test('prefers top-level orderId over nested orderId', () {
      final detail = OrderDetail.fromJson({
        'orderId': 123456789,
        'orderItems': [
          {'orderId': 987654321},
        ],
      });

      expect(detail.id, 123456789);
    });

    test('uses the requested orderId as the final fallback', () {
      final detail = OrderDetail.fromJson({
        'orderItems': <dynamic>[],
      }, fallbackId: 555666777);

      expect(detail.id, 555666777);
    });
  });
}
