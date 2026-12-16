import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xhxx/models/models.dart';
import 'package:xhxx/services/borrow_contact_flow.dart';
import 'package:xhxx/services/contacts_service.dart';
import 'package:xhxx/services/mall_api.dart';
import 'package:xhxx/stores/borrow_store.dart';
import 'package:xhxx/stores/session_store.dart';

class _FakeBorrowApi extends MallApi {
  _FakeBorrowApi({
    required this.redirectMethod,
    required this.needOtherConstact,
    this.contactStored = false,
  });

  final String redirectMethod;
  final int needOtherConstact;
  final bool contactStored;
  int uploadCalls = 0;
  int userId = 0;
  List<Map<String, String>> uploadedContacts = const [];

  @override
  Future<({dynamic raw, Uri? uri})> borrowServiceResult() async {
    final uri = Uri.parse('https://example.com/borrow');
    return (
      raw: {
        'url': uri.toString(),
        'redirectMethod': redirectMethod,
        'needOtherConstact': needOtherConstact,
      },
      uri: uri,
    );
  }

  @override
  Future<bool> getOtherContactStored() async => contactStored;

  @override
  Future<void> uploadOtherContacts({
    required int userId,
    required List<Map<String, String>> contacts,
  }) async {
    uploadCalls++;
    this.userId = userId;
    uploadedContacts = contacts;
  }
}

const _contact = ContactEntry(name: '张三', phone: '13800138000');

Future<({BorrowStore borrow, _FakeBorrowApi api})> _borrowFor({
  required String redirectMethod,
  required int needOtherConstact,
  bool contactStored = false,
}) async {
  final api = _FakeBorrowApi(
    redirectMethod: redirectMethod,
    needOtherConstact: needOtherConstact,
    contactStored: contactStored,
  );
  final borrow = BorrowStore(api: api);
  await borrow.refreshServiceUri(const UserProfile(id: 123, borrowFlag: 1));
  return (borrow: borrow, api: api);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'optional mode uses system permission twice before allowing entry',
    () async {
      final setup = await _borrowFor(
        redirectMethod: 'shop',
        needOtherConstact: 2,
      );
      final session = SessionStore();
      await session.signIn('token', const UserProfile(id: 123, borrowFlag: 1));
      var reads = 0;
      final flow = BorrowContactFlow(
        session: session,
        borrow: setup.borrow,
        showPermissionReminder: () async {},
        api: setup.api,
        readContacts: () async {
          reads++;
          return reads == 1
              ? const ContactsReadResult(
                  status: ContactsPermissionStatus.denied,
                )
              : const ContactsReadResult(
                  status: ContactsPermissionStatus.granted,
                  contacts: [_contact],
                );
        },
      );

      final result = await flow.ensureShopRequirement();

      expect(result, BorrowContactFlowResult.uploaded);
      expect(reads, 2);
      expect(setup.api.uploadCalls, 1);
      expect(setup.api.userId, 123);
      expect(setup.api.uploadedContacts, [
        {'name': '张三', 'phone': '13800138000'},
      ]);
    },
  );

  test('optional mode stops asking after two system denials', () async {
    final setup = await _borrowFor(
      redirectMethod: 'shop',
      needOtherConstact: 2,
    );
    final session = SessionStore();
    await session.signIn('token', const UserProfile(id: 123, borrowFlag: 1));
    var reads = 0;
    final flow = BorrowContactFlow(
      session: session,
      borrow: setup.borrow,
      showPermissionReminder: () async {},
      api: setup.api,
      readContacts: () async {
        reads++;
        return const ContactsReadResult(
          status: ContactsPermissionStatus.denied,
        );
      },
    );

    final result = await flow.ensureShopRequirement();

    expect(result, BorrowContactFlowResult.skipped);
    expect(reads, 2);
    expect(setup.api.uploadCalls, 0);
  });

  test(
    'mandatory mode reminds repeatedly after two denials until granted',
    () async {
      final setup = await _borrowFor(
        redirectMethod: 'shop',
        needOtherConstact: 3,
      );
      final session = SessionStore();
      await session.signIn('token', const UserProfile(id: 123, borrowFlag: 1));
      var reads = 0;
      var reminders = 0;
      var permissionChecks = 0;
      final flow = BorrowContactFlow(
        session: session,
        borrow: setup.borrow,
        showPermissionReminder: () async {
          reminders++;
        },
        api: setup.api,
        readContacts: () async {
          reads++;
          return reads <= 2
              ? const ContactsReadResult(
                  status: ContactsPermissionStatus.denied,
                )
              : const ContactsReadResult(
                  status: ContactsPermissionStatus.granted,
                  contacts: [_contact],
                );
        },
        hasPermission: () async {
          permissionChecks++;
          return permissionChecks >= 2;
        },
      );

      final result = await flow.ensureShopRequirement();

      expect(result, BorrowContactFlowResult.uploaded);
      expect(reminders, 2);
      expect(permissionChecks, 2);
      expect(reads, 3);
      expect(setup.api.uploadCalls, 1);
    },
  );

  test(
    'mandatory mode shows reminder when system permission is blocked',
    () async {
      final setup = await _borrowFor(
        redirectMethod: 'shop',
        needOtherConstact: 3,
      );
      final session = SessionStore();
      await session.signIn('token', const UserProfile(id: 123, borrowFlag: 1));
      var reads = 0;
      var reminders = 0;
      final flow = BorrowContactFlow(
        session: session,
        borrow: setup.borrow,
        showPermissionReminder: () async {
          reminders++;
        },
        api: setup.api,
        readContacts: () async {
          reads++;
          return reads == 1
              ? const ContactsReadResult(
                  status: ContactsPermissionStatus.permanentlyDenied,
                )
              : const ContactsReadResult(
                  status: ContactsPermissionStatus.granted,
                  contacts: [_contact],
                );
        },
        hasPermission: () async => true,
      );

      final result = await flow.ensureShopRequirement();

      expect(result, BorrowContactFlowResult.uploaded);
      expect(reminders, 1);
      expect(reads, 2);
      expect(setup.api.uploadCalls, 1);
    },
  );

  test('non-shop entry never reads contacts before H5', () async {
    final setup = await _borrowFor(
      redirectMethod: 'original',
      needOtherConstact: 3,
    );
    final session = SessionStore();
    await session.signIn('token', const UserProfile(id: 123, borrowFlag: 1));
    var reads = 0;
    final flow = BorrowContactFlow(
      session: session,
      borrow: setup.borrow,
      showPermissionReminder: () async {},
      api: setup.api,
      readContacts: () async {
        reads++;
        return const ContactsReadResult(
          status: ContactsPermissionStatus.granted,
          contacts: [_contact],
        );
      },
    );

    final result = await flow.ensureShopRequirement();

    expect(result, BorrowContactFlowResult.skipped);
    expect(reads, 0);
    expect(setup.api.uploadCalls, 0);
  });
}
