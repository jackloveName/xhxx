import '../stores/borrow_store.dart';
import '../stores/session_store.dart';
import 'api_client.dart';
import 'contacts_service.dart';
import 'mall_api.dart';

enum BorrowContactFlowResult { uploaded, skipped, cancelled }

typedef BorrowContactsReader = Future<ContactsReadResult> Function();
typedef BorrowContactsPermissionChecker = Future<bool> Function();
typedef BorrowContactPermissionReminder = Future<void> Function();

class BorrowContactFlow {
  BorrowContactFlow({
    required this.session,
    required this.borrow,
    required this.showPermissionReminder,
    MallApi? api,
    BorrowContactsReader? readContacts,
    BorrowContactsPermissionChecker? hasPermission,
  }) : _api = api ?? MallApi(),
       _readContacts = readContacts ?? ContactsService.readContacts,
       _hasPermission = hasPermission ?? ContactsService.hasPermission;

  final SessionStore session;
  final BorrowStore borrow;
  final BorrowContactPermissionReminder showPermissionReminder;
  final MallApi _api;
  final BorrowContactsReader _readContacts;
  final BorrowContactsPermissionChecker _hasPermission;

  bool _cancelled = false;

  void cancel() => _cancelled = true;

  Future<BorrowContactFlowResult> ensureShopRequirement() async {
    if (borrow.redirectMethod != 'shop') {
      return BorrowContactFlowResult.skipped;
    }
    final requirement = borrow.needOtherConstact;
    if (requirement == null ||
        requirement == 1 ||
        borrow.otherContactStored == true) {
      return BorrowContactFlowResult.skipped;
    }
    if (requirement == 2) return _optionalContacts();
    if (requirement == 3) return _requiredContacts();
    return BorrowContactFlowResult.skipped;
  }

  Future<BorrowContactFlowResult> handleUniRequirement(int requirement) {
    if (_cancelled) return Future.value(BorrowContactFlowResult.cancelled);
    if (requirement == 1) {
      return Future.value(BorrowContactFlowResult.skipped);
    }
    if (requirement == 2) return _optionalContacts();
    return _requiredContacts();
  }

  Future<BorrowContactFlowResult> _optionalContacts() async {
    for (var attempt = 0; attempt < 2 && !_cancelled; attempt++) {
      final result = await _readContacts();
      if (_cancelled) return BorrowContactFlowResult.cancelled;
      if (result.status == ContactsPermissionStatus.granted) {
        if (result.contacts.isEmpty) return BorrowContactFlowResult.skipped;
        await _uploadContacts(result.contacts);
        return BorrowContactFlowResult.uploaded;
      }
    }
    return _cancelled
        ? BorrowContactFlowResult.cancelled
        : BorrowContactFlowResult.skipped;
  }

  Future<BorrowContactFlowResult> _requiredContacts() async {
    var deniedCount = 0;
    while (!_cancelled) {
      if (deniedCount >= 2) {
        final granted = await _hasPermission();
        if (_cancelled) return BorrowContactFlowResult.cancelled;
        if (!granted) {
          await showPermissionReminder();
          continue;
        }
      }
      final result = await _readContacts();
      if (_cancelled) return BorrowContactFlowResult.cancelled;
      if (result.status == ContactsPermissionStatus.error) {
        throw const ApiException(message: '读取通讯录失败，请稍后重试');
      }
      if (result.status == ContactsPermissionStatus.granted) {
        if (result.contacts.isEmpty) {
          throw const ApiException(message: '未读取到有效通讯录，请先添加联系人');
        }
        await _uploadContacts(result.contacts);
        return BorrowContactFlowResult.uploaded;
      }
      if (result.status == ContactsPermissionStatus.denied) {
        deniedCount++;
        if (deniedCount < 2) continue;
        await showPermissionReminder();
        continue;
      }
      deniedCount = 2;
      await showPermissionReminder();
    }
    return BorrowContactFlowResult.cancelled;
  }

  Future<void> _uploadContacts(List<ContactEntry> contacts) async {
    var userId = session.profile?.id;
    if (userId == null) {
      await session.refreshProfile(fresh: true);
      userId = session.profile?.id;
    }
    if (userId == null) {
      throw const ApiException(message: '当前账号缺少用户标识');
    }
    await _api.uploadOtherContacts(
      userId: userId,
      contacts: contacts.map((contact) => contact.toJson()).toList(),
    );
    borrow.markOtherContactStored();
  }
}
