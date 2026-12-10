import 'package:flutter/material.dart';

import 'app.dart';
import 'core/app_version.dart';
import 'stores/cart_store.dart';
import 'stores/privacy_consent_store.dart';
import 'stores/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppVersion.load();
  final privacy = PrivacyConsentStore();
  await privacy.initialize();
  final session = SessionStore();
  await session.initialize();
  final cart = CartStore(session: session);
  runApp(XhxxApp(session: session, cart: cart, privacy: privacy));
}
