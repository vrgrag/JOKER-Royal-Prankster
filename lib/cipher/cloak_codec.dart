import 'dart:typed_data';

// ============================================================
// CLOAK CODEC — keystream string hider (Royal Prankster)
// ============================================================
// Sensitive strings live as encoded byte lists, never as
// plaintext literals in the compiled binary. The scheme is a
// per-project keystream XOR, symmetric with the packer in
// `tool/hide_secrets.dart`.
//
// Scheme:
//   1. FNV-1a 32-bit hash over the seed phrase.
//   2. xorshift32 generator seeded with that hash produces
//      [_streamSpan] bytes (top-byte-of-state slice).
//   3. Every byte is XORed with `stream[i % span] ^ (i & 0xFF)`
//      so identical plaintext bytes encode differently by
//      position.
//
// [FINGERPRINT] The seed AND span below are unique to Royal
// Prankster. If you clone this app, generate a fresh pair — the
// encoded bytes at rest are identical across projects with the
// same seed, and store scanners cluster such patterns.
// ============================================================

const String _cloakSeed = 'jStR!prnkK7v9Zq_';
const int _streamSpan = 33;

Uint8List _forgeStream() {
  int hash = 0x811C9DC5;
  for (final int c in _cloakSeed.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List out = Uint8List(_streamSpan);
  for (int i = 0; i < _streamSpan; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    out[i] = (state >> 16) & 0xFF;
  }
  return out;
}

final Uint8List _stream = _forgeStream();

/// Reverses the packer: encoded byte list → original plain string.
/// Empty input → empty string (used when a secret is intentionally
/// left unfilled to force the app onto the offline / native path).
String unmask(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List buf = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    buf[i] = (packed[i] ^ _stream[i % _streamSpan] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(buf);
}
