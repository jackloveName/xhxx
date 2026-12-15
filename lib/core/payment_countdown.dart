const paymentTimeout = Duration(minutes: 30);

DateTime? parsePaymentTime(String? value) {
  final text = value?.trim();
  if (text == null || text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

DateTime? resolvePaymentDeadline({
  required int status,
  String? createTime,
  String? autoCancelTime,
}) {
  if (status != 1) return null;
  final autoCancelAt = parsePaymentTime(autoCancelTime);
  if (autoCancelAt != null) return autoCancelAt;
  return parsePaymentTime(createTime)?.add(paymentTimeout);
}

Duration paymentRemaining(DateTime deadline, {DateTime? now}) {
  final remaining = deadline.difference(now ?? DateTime.now());
  return remaining.isNegative ? Duration.zero : remaining;
}

String formatPaymentCountdown(Duration remaining) {
  final seconds = remaining.isNegative
      ? 0
      : (remaining.inMilliseconds + 999) ~/ 1000;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${secs.toString().padLeft(2, '0')}';
}
