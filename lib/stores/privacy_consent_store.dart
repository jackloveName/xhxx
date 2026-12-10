import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrivacyConsentStore extends ChangeNotifier {
  static const _acceptedKey = 'privacy.consent.accepted.v1';

  bool _accepted = false;

  bool get accepted => _accepted;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _accepted = prefs.getBool(_acceptedKey) ?? false;
  }

  Future<void> accept() async {
    if (_accepted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_acceptedKey, true);
    _accepted = true;
    notifyListeners();
  }
}
