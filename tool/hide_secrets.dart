// ignore_for_file: avoid_print
// ============================================================
// HIDE SECRETS — encodes plaintext secrets into byte lists
// ============================================================
// Mirrors lib/cipher/cloak_codec.dart exactly. Run with:
//   dart run tool/hide_secrets.dart
// then paste the printed arrays into lib/setup/vault_strings.dart.
//
// ⚠️ ALWAYS use `dart run` (native 64-bit ints). A PowerShell port
// overflows at 32 bits and corrupts bytes. See
// gray_part_pitfalls.md Common Errors quick reference.
//
// The seed + span below MUST stay in sync with `_cloakSeed` and
// `_streamSpan` in lib/cipher/cloak_codec.dart.
// ============================================================

const String seedPhrase = 'jStR!prnkK7v9Zq_';
const int streamSpan = 33;

List<int> buildStream() {
  int hash = 0x811C9DC5;
  for (final int c in seedPhrase.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> stream = List<int>.filled(streamSpan, 0);
  for (int i = 0; i < streamSpan; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    stream[i] = (state >> 16) & 0xFF;
  }
  return stream;
}

final List<int> stream = buildStream();

List<int> pack(String plain) {
  final List<int> bytes = plain.codeUnits;
  final List<int> out = List<int>.filled(bytes.length, 0);
  for (int i = 0; i < bytes.length; i++) {
    out[i] = (bytes[i] ^ stream[i % streamSpan] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, populate later)');
    print('const <int>[];\n');
    return;
  }
  final List<int> packed = pack(plain);
  print('// $label  <= "$plain"');
  print('const <int>[${packed.join(', ')}],\n');
}

void main() {
  const String verdictEndpoint = 'https://royalprankster.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  const String chromeVersion = '149.0.7712.181';
  const String webkitVersion = '537.36';

  const String appsflyerKey = 'YaKbM7jsRPhvAWyVHRFpQ3';
  const String firebaseProject = '206176803168';

  print('=== Royal Prankster hide_secrets ===\n');
  emit('verdictEndpoint', verdictEndpoint);
  emit('gcdBase', gcdBase);
  emit('chromeVersion', chromeVersion);
  emit('webkitVersion', webkitVersion);
  emit('appsflyerKey', appsflyerKey);
  emit('firebaseProject', firebaseProject);
}
