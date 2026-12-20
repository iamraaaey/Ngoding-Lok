import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ngecode_juh/core/session/hint_service.dart';

void main() {
  group('HintService.fetchSocraticHint', () {
    test('parses a successful response into a SocraticHint', () async {
      late Map<String, dynamic> requestBody;
      final client = MockClient((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'hintTitle': 'Look closer',
            'hintMessage': 'What happens to your counter each loop?',
          }),
          200,
        );
      });
      final service = HintService(client: client);

      final result = await service.fetchSocraticHint(
        moduleId: 'm1',
        currentCode: 'move.right()',
        attemptCount: 2,
        previousHints: ['Which way is the flag?'],
      );

      expect(result, isNotNull);
      expect(result!.hintTitle, 'Look closer');
      expect(result.hintMessage, 'What happens to your counter each loop?');
      // The objective is not sent: the function looks it up by module ID.
      expect(requestBody, {
        'moduleId': 'm1',
        'currentCode': 'move.right()',
        'attemptCount': 2,
        'previousHints': ['Which way is the flag?'],
      });
    });

    test('returns null when the hourly limit is reached', () async {
      final client = MockClient(
        (request) async => http.Response('{"error":"Too many hints."}', 429),
      );
      final service = HintService(client: client);

      final result = await service.fetchSocraticHint(
        moduleId: 'm1',
        currentCode: 'move.right()',
      );

      expect(result, isNull);
    });

    test('returns null on a malformed body', () async {
      final client = MockClient(
        (request) async => http.Response('not json', 200),
      );
      final service = HintService(client: client);

      final result = await service.fetchSocraticHint(
        moduleId: 'm1',
        currentCode: 'move.right()',
      );

      expect(result, isNull);
    });

    test('returns null when the request throws', () async {
      final client = MockClient(
        (request) async => throw Exception('network down'),
      );
      final service = HintService(client: client);

      final result = await service.fetchSocraticHint(
        moduleId: 'm1',
        currentCode: 'move.right()',
      );

      expect(result, isNull);
    });
  });
}
