import 'dart:convert';

import '../data/verdict_reply.dart';
import '../setup/court_identity.dart';
import 'crown_store.dart';
import 'masked_http.dart';

// ============================================================
// VERDICT CALL — posts the merged body, reads the outcome
// ============================================================
// On success the returned link + ttl are cached so returning
// launches can fall back to them if the network later fails. A
// missing endpoint or any error yields a failure reply which
// routes the user to the native arena game.
// ============================================================

class VerdictCall {
  VerdictCall(this._store);

  final CrownStore _store;

  Future<VerdictReply> ask(Map<String, dynamic> body) async {
    final String endpoint = CourtIdentity.verdictEndpoint;
    if (endpoint.isEmpty) {
      return VerdictReply.failure('no-endpoint');
    }

    try {
      final dynamic response = await foolHttp
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return VerdictReply.failure('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final VerdictReply reply = VerdictReply.fromMap(map);

      if (reply.allowed && reply.hasPortal) {
        await _store.writePortal(reply.portal!);
        if (reply.expiresAt != null) {
          await _store.writePortalTtl(reply.expiresAt!);
        }
      }
      return reply;
    } catch (e) {
      return VerdictReply.failure(e.toString());
    }
  }

  Future<String?> cachedPortal() => _store.readPortal();
}
