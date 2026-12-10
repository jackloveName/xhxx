import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/mall_api.dart';

enum BorrowVerificationState { unavailable, loading, pending, verified, failed }

class BorrowStore extends ChangeNotifier {
  BorrowStore({MallApi? api}) : _api = api ?? MallApi();

  final MallApi _api;
  BorrowVerificationState state = BorrowVerificationState.unavailable;
  bool verified = false;
  BorrowCopy copy = BorrowCopy.fallback;
  List<BorrowVerificationStep> steps = const [];

  int? get quotaAmount {
    if (!verified) return null;
    return copy.verified.quotaAmount ?? 80000;
  }

  Future<void> refresh(UserProfile? profile) async {
    if (profile?.borrowFlag != 1) {
      reset();
      return;
    }
    if (state == BorrowVerificationState.loading) return;
    state = BorrowVerificationState.loading;
    notifyListeners();
    copy = await _fetchCopy();
    try {
      steps = await _api.borrowVerification();
      verified = steps.isNotEmpty && steps.every((step) => step.verified);
      state = verified
          ? BorrowVerificationState.verified
          : BorrowVerificationState.pending;
    } catch (_) {
      steps = const [];
      verified = false;
      state = BorrowVerificationState.failed;
    }
    notifyListeners();
  }

  void reset() {
    state = BorrowVerificationState.unavailable;
    verified = false;
    steps = const [];
    copy = BorrowCopy.fallback;
    notifyListeners();
  }

  Future<BorrowCopy> _fetchCopy() async {
    try {
      return await _api.borrowCopy();
    } catch (_) {
      return copy.serviceBadgeText.isEmpty ? BorrowCopy.fallback : copy;
    }
  }
}
