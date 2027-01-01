import 'dart:convert';

/// Single deterministic SHA-256 content fingerprint implementation used for
/// source text extraction, page caches, knowledge-map caches and PDF
/// replacement detection. It uses no external dependency and is safe for
/// arbitrary binary PDF bytes.
class ContentFingerprint {
  const ContentFingerprint._();

  static const List<int> _k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  static const List<int> _initial = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];

  /// Lowercase hexadecimal SHA-256 digest of [bytes].
  static String sha256Hex(List<int> bytes) {
    final int bitLength = bytes.length * 8;
    final int paddedLength = ((bytes.length + 9 + 63) ~/ 64) * 64;
    final List<int> data = List<int>.filled(paddedLength, 0);
    for (int i = 0; i < bytes.length; i++) {
      data[i] = bytes[i] & 0xff;
    }
    data[bytes.length] = 0x80;
    final int lengthOffset = paddedLength - 8;
    final int highBits = bytes.length >> 29;
    final int lowBits = bitLength & 0xffffffff;
    data[lengthOffset] = (highBits >> 24) & 0xff;
    data[lengthOffset + 1] = (highBits >> 16) & 0xff;
    data[lengthOffset + 2] = (highBits >> 8) & 0xff;
    data[lengthOffset + 3] = highBits & 0xff;
    data[lengthOffset + 4] = (lowBits >> 24) & 0xff;
    data[lengthOffset + 5] = (lowBits >> 16) & 0xff;
    data[lengthOffset + 6] = (lowBits >> 8) & 0xff;
    data[lengthOffset + 7] = lowBits & 0xff;

    final List<int> hash = List<int>.of(_initial);
    final List<int> words = List<int>.filled(64, 0);
    for (int offset = 0; offset < paddedLength; offset += 64) {
      for (int i = 0; i < 16; i++) {
        final int index = offset + i * 4;
        words[i] = ((data[index] << 24) |
                (data[index + 1] << 16) |
                (data[index + 2] << 8) |
                data[index + 3]) &
            0xffffffff;
      }
      for (int i = 16; i < 64; i++) {
        final int s0 = _rotr(words[i - 15], 7) ^
            _rotr(words[i - 15], 18) ^
            (words[i - 15] >> 3);
        final int s1 = _rotr(words[i - 2], 17) ^
            _rotr(words[i - 2], 19) ^
            (words[i - 2] >> 10);
        words[i] = (words[i - 16] + s0 + words[i - 7] + s1) & 0xffffffff;
      }
      int a = hash[0];
      int b = hash[1];
      int c = hash[2];
      int d = hash[3];
      int e = hash[4];
      int f = hash[5];
      int g = hash[6];
      int h = hash[7];
      for (int i = 0; i < 64; i++) {
        final int s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final int temp1 = (h + s1 + ch + _k[i] + words[i]) & 0xffffffff;
        final int s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final int maj = (a & b) ^ (a & c) ^ (b & c);
        final int temp2 = (s0 + maj) & 0xffffffff;
        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }
      hash[0] = (hash[0] + a) & 0xffffffff;
      hash[1] = (hash[1] + b) & 0xffffffff;
      hash[2] = (hash[2] + c) & 0xffffffff;
      hash[3] = (hash[3] + d) & 0xffffffff;
      hash[4] = (hash[4] + e) & 0xffffffff;
      hash[5] = (hash[5] + f) & 0xffffffff;
      hash[6] = (hash[6] + g) & 0xffffffff;
      hash[7] = (hash[7] + h) & 0xffffffff;
    }
    final StringBuffer out = StringBuffer();
    for (final int word in hash) {
      out.write(word.toRadixString(16).padLeft(8, '0'));
    }
    return out.toString();
  }

  static int _rotr(int value, int bits) {
    final int v = value & 0xffffffff;
    return ((v >> bits) | ((v << (32 - bits)) & 0xffffffff)) & 0xffffffff;
  }

  /// Consistent PDF source fingerprint: `pdf:<byte length>:<sha256>`.
  static String forPdfBytes(List<int> bytes) =>
      'pdf:${bytes.length}:${sha256Hex(bytes)}';

  /// Consistent text source fingerprint: `text:<utf8 byte length>:<sha256>`.
  static String forText(String text) {
    final List<int> bytes = utf8.encode(text);
    return 'text:${bytes.length}:${sha256Hex(bytes)}';
  }

  /// Stable cache-file key hash for arbitrary keys.
  static String cacheKeyHash(String value) => sha256Hex(utf8.encode(value));
}
