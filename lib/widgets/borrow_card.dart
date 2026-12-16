import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_theme.dart';
import '../stores/borrow_store.dart';

class BorrowFeatureCard extends StatelessWidget {
  const BorrowFeatureCard({
    super.key,
    required this.store,
    required this.onApply,
    this.busy = false,
  });

  final BorrowStore store;
  final VoidCallback onApply;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final copy = store.copy;
    final verified = store.verified;
    final stateCopy = verified
        ? copy.verified
        : store.state == BorrowVerificationState.loading
        ? copy.loading
        : copy.unverified;
    final quotaAmount = store.quotaAmount;
    final hasQuota = verified && quotaAmount != null;
    final quota = hasQuota
        ? NumberFormat.decimalPattern('zh_CN').format(quotaAmount)
        : stateCopy.amountText;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF4EC), Colors.white],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12C2410C),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFF97316),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                copy.serviceBadgeText,
                style: const TextStyle(
                  color: Color(0xFFEA580C),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  copy.supportingText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink2,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFFEDD5)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1FEA580C),
                  blurRadius: 18,
                  offset: Offset(0, 9),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  copy.taglineText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink3,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 146,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFF6EE), Color(0xFFFFFDFB)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        bottom: 5,
                        child: CustomPaint(
                          size: const Size(238, 112),
                          painter: _GaugePainter(verified: verified),
                        ),
                      ),
                      Positioned(
                        top: 42,
                        child: Column(
                          children: [
                            Text(
                              stateCopy.amountLabel,
                              style: TextStyle(
                                color: verified
                                    ? AppColors.accent
                                    : const Color(0xFF7C4D33),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  quota,
                                  style: TextStyle(
                                    color: AppColors.ink,
                                    fontSize: hasQuota ? 45 : 32,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: hasQuota ? -2 : -1,
                                  ),
                                ),
                                if (hasQuota) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    copy.currencyUnit,
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: Color(0xFFF97316),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        stateCopy.verificationText ?? '',
                        style: const TextStyle(
                          color: Color(0xFF8C583A),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  copy.legalText,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.ink3, fontSize: 9.5),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 13,
                      color: Color(0xFFF97316),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      copy.reassuranceText,
                      style: const TextStyle(
                        color: Color(0xFF7C4D33),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: busy ? null : onApply,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: const StadiumBorder(),
                    ),
                    child: Ink(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.accent, Color(0xFFF97316)],
                        ),
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (busy) ...[
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              busy ? '正在打开' : stateCopy.ctaText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (!busy) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.verified});
  final bool verified;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final center = Offset(rect.center.dx, rect.bottom);
    final radius = math.min(rect.width / 2, rect.height);
    final base = Paint()
      ..color = const Color(0x22F97316)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      base,
    );
    if (verified) {
      final progress = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x88F97316), Color(0xFFF97316), Color(0xFFFBBF24)],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        math.pi,
        math.pi * 0.78,
        false,
        progress,
      );
      final angle = math.pi + math.pi * 0.78;
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawCircle(point, 12, Paint()..color = const Color(0x24C2410C));
      canvas.drawCircle(point, 8, Paint()..color = const Color(0xFFF97316));
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.verified != verified;
}
