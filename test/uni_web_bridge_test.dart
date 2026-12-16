import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/services/uni_web_bridge.dart';

void main() {
  test('parses direct uni.postMessage contact payloads', () {
    final payload = UniWebBridge.parseMessage(
      jsonEncode({
        'data': {
          'action': 'needOtherConstact',
          'needOtherConstact': '2',
          'value': 2,
        },
      }),
    );

    expect(payload?['action'], 'needOtherConstact');
    expect(UniWebBridge.contactRequirement(payload!), 2);
  });

  test('parses standard WEB_INVOKE_APPSERVICE envelopes', () {
    final payload = UniWebBridge.parseMessage(
      jsonEncode({
        'type': 'WEB_INVOKE_APPSERVICE',
        'data': {
          'options': {'timestamp': 1},
          'name': 'postMessage',
          'arg': {
            'data': {'action': 'needOtherConstact', 'needOtherConstact': 3},
          },
        },
        'pageId': '',
      }),
    );

    expect(UniWebBridge.contactRequirement(payload!), 3);
  });

  test('parses arrays, nested JSON and H5 force mode value', () {
    final payload = UniWebBridge.parseMessage(
      jsonEncode({
        'data': jsonEncode([
          {'action': 'needOtherConstact', 'value': 999999},
        ]),
      }),
    );

    expect(UniWebBridge.contactRequirement(payload!), 999999);
    expect(UniWebBridge.contactRequirement({'action': 'three'}), isNull);
  });

  test('compatibility script exposes uni-app bridge hooks', () {
    final script = UniWebBridge.compatibilityScript;

    expect(script, contains('__uniapp_x_postMessage'));
    expect(script, contains('WEB_INVOKE_APPSERVICE'));
    expect(script, contains(UniWebBridge.channelName));
  });

  test('extracts H5 third-party jump target', () {
    final payload = UniWebBridge.parseMessage(
      jsonEncode({
        'data': {
          'action': 'three',
          'path': 'https://third-party.example/apply?id=7',
        },
      }),
    );

    expect(
      UniWebBridge.thirdPartyTarget(payload!),
      'https://third-party.example/apply?id=7',
    );
    expect(
      UniWebBridge.thirdPartyTarget({'action': 'needOtherConstact'}),
      isNull,
    );

    final httpPayload = UniWebBridge.parseMessage(
      jsonEncode({
        'data': {
          'action': 'three',
          'path': 'http:192.168.1.20:8080/third-party',
        },
      }),
    );
    expect(
      UniWebBridge.thirdPartyTarget(httpPayload!),
      'http:192.168.1.20:8080/third-party',
    );
  });
}
