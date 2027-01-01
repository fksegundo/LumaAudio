import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Embedded audio metadata tags extracted directly from local audio files.
class AudioTags {
  final String? title;
  final String? artist;
  final String? album;

  const AudioTags({this.title, this.artist, this.album});

  bool get isEmpty =>
      (title == null || title!.isEmpty) &&
      (artist == null || artist!.isEmpty) &&
      (album == null || album!.isEmpty);
}

/// Pure-Dart audio metadata reader supporting MP3 (ID3v2.3/2.4 & ID3v1),
/// FLAC (Vorbis comments), OGG/Opus (Vorbis comments), and M4A/MP4 (iTunes atoms).
class AudioTagReader {
  static const int _maxHeaderBytes = 256 * 1024;

  static Future<AudioTags> readFromFile(File file) async {
    try {
      if (!await file.exists()) return const AudioTags();
      final length = await file.length();
      if (length < 12) return const AudioTags();

      final raf = await file.open(mode: FileMode.read);
      try {
        final headLen = length < _maxHeaderBytes ? length : _maxHeaderBytes;
        final head = await raf.read(headLen);

        // 1. ID3v2 (typically MP3 / AAC)
        if (head.length >= 10 &&
            head[0] == 0x49 && // I
            head[1] == 0x44 && // D
            head[2] == 0x33) {
          // 3
          final tags = _parseId3v2(head);
          if (!tags.isEmpty) return tags;
        }

        // 2. FLAC
        if (head.length >= 8 &&
            head[0] == 0x66 && // f
            head[1] == 0x4C && // L
            head[2] == 0x61 && // a
            head[3] == 0x43) {
          // C
          final tags = _parseFlac(head);
          if (!tags.isEmpty) return tags;
        }

        // 3. OGG / Opus
        if (head.length >= 28 &&
            head[0] == 0x4F && // O
            head[1] == 0x67 && // g
            head[2] == 0x67 && // g
            head[3] == 0x53) {
          // S
          final tags = _parseOgg(head);
          if (!tags.isEmpty) return tags;
        }

        // 4. MP4 / M4A ('ftyp' at bytes 4..7)
        if (head.length >= 12 &&
            head[4] == 0x66 && // f
            head[5] == 0x74 && // t
            head[6] == 0x79 && // y
            head[7] == 0x70) {
          // p
          var tags = _parseMp4(head);
          if (!tags.isEmpty) return tags;
          // Some MP4 files place 'moov' at the end of the file.
          if (length > _maxHeaderBytes) {
            final tailLen = length < _maxHeaderBytes ? length : _maxHeaderBytes;
            await raf.setPosition(length - tailLen);
            final tail = await raf.read(tailLen);
            tags = _parseMp4(tail);
            if (!tags.isEmpty) return tags;
          }
        }

        // 5. ID3v1 fallback (last 128 bytes)
        if (length >= 128) {
          await raf.setPosition(length - 128);
          final tail = await raf.read(128);
          final tags = _parseId3v1(tail);
          if (!tags.isEmpty) return tags;
        }
      } finally {
        await raf.close();
      }
    } catch (_) {
      // Never fail import on unreadable/malformed tags.
    }
    return const AudioTags();
  }

  static AudioTags _parseId3v2(Uint8List bytes) {
    final majorVersion = bytes[3];
    if (majorVersion != 3 && majorVersion != 4) return const AudioTags();

    final flags = bytes[5];
    final tagSize = _synchsafeInt(bytes, 6);
    var offset = 10;

    // Skip extended header if present (bit 6).
    if ((flags & 0x40) != 0 && offset + 4 <= bytes.length) {
      final extSize = majorVersion == 4
          ? _synchsafeInt(bytes, offset)
          : _uint32BE(bytes, offset);
      offset += majorVersion == 4 ? extSize : extSize + 4;
    }

    final limit = (10 + tagSize) < bytes.length ? (10 + tagSize) : bytes.length;
    String? title;
    String? artist;
    String? album;

    while (offset + 10 <= limit) {
      if (bytes[offset] == 0) break; // padding
      final frameId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final frameSize = majorVersion == 4
          ? _synchsafeInt(bytes, offset + 4)
          : _uint32BE(bytes, offset + 4);
      offset += 10;
      if (frameSize <= 0 || offset + frameSize > limit) break;

      if (frameId == 'TIT2' || frameId == 'TPE1' || frameId == 'TALB') {
        final value = _decodeId3Text(bytes.sublist(offset, offset + frameSize));
        if (value != null && value.isNotEmpty) {
          switch (frameId) {
            case 'TIT2':
              title ??= value;
            case 'TPE1':
              artist ??= value;
            case 'TALB':
              album ??= value;
          }
        }
      }
      offset += frameSize;
    }

    return AudioTags(title: title, artist: artist, album: album);
  }

  static String? _decodeId3Text(Uint8List payload) {
    if (payload.isEmpty) return null;
    final encoding = payload[0];
    final data = payload.sublist(1);
    if (data.isEmpty) return null;

    String raw;
    switch (encoding) {
      case 0: // ISO-8859-1
        raw = latin1.decode(data, allowInvalid: true);
      case 1: // UTF-16 with BOM
        raw = _decodeUtf16WithBom(data);
      case 2: // UTF-16BE without BOM
        raw = _decodeUtf16(data, bigEndian: true);
      case 3: // UTF-8
        raw = utf8.decode(data, allowMalformed: true);
      default:
        raw = utf8.decode(data, allowMalformed: true);
    }
    final cleaned = raw.replaceAll('\x00', '').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static String _decodeUtf16WithBom(Uint8List data) {
    if (data.length >= 2) {
      if (data[0] == 0xFE && data[1] == 0xFF) {
        return _decodeUtf16(data.sublist(2), bigEndian: true);
      }
      if (data[0] == 0xFF && data[1] == 0xFE) {
        return _decodeUtf16(data.sublist(2), bigEndian: false);
      }
    }
    return _decodeUtf16(data, bigEndian: false);
  }

  static String _decodeUtf16(Uint8List data, {required bool bigEndian}) {
    final codeUnits = <int>[];
    for (var i = 0; i + 1 < data.length; i += 2) {
      final unit = bigEndian
          ? ((data[i] << 8) | data[i + 1])
          : (data[i] | (data[i + 1] << 8));
      if (unit == 0) break;
      codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
  }

  static AudioTags _parseId3v1(Uint8List tail) {
    if (tail.length < 128 ||
        tail[0] != 0x54 || // T
        tail[1] != 0x41 || // A
        tail[2] != 0x47) {
      // G
      return const AudioTags();
    }
    String? readField(int start, int length) {
      final s = latin1
          .decode(tail.sublist(start, start + length), allowInvalid: true)
          .replaceAll('\x00', '')
          .trim();
      return s.isEmpty ? null : s;
    }

    return AudioTags(
      title: readField(3, 30),
      artist: readField(33, 30),
      album: readField(63, 30),
    );
  }

  static AudioTags _parseFlac(Uint8List bytes) {
    var offset = 4;
    while (offset + 4 <= bytes.length) {
      final header = bytes[offset];
      final isLast = (header & 0x80) != 0;
      final blockType = header & 0x7F;
      final blockLen =
          (bytes[offset + 1] << 16) |
          (bytes[offset + 2] << 8) |
          bytes[offset + 3];
      offset += 4;
      if (offset + blockLen > bytes.length) break;

      if (blockType == 4) {
        return _parseVorbisComments(bytes, offset, offset + blockLen);
      }
      offset += blockLen;
      if (isLast) break;
    }
    return const AudioTags();
  }

  static AudioTags _parseOgg(Uint8List bytes) {
    // Look for "OpusTags" or "\x03vorbis" marker inside header pages.
    final opusIdx = _indexOfBytes(bytes, const [
      0x4F, 0x70, 0x75, 0x73, 0x54, 0x61, 0x67, 0x73, // OpusTags
    ]);
    if (opusIdx >= 0) {
      return _parseVorbisComments(bytes, opusIdx + 8, bytes.length);
    }

    final vorbisIdx = _indexOfBytes(bytes, const [
      0x03, 0x76, 0x6F, 0x72, 0x62, 0x69, 0x73, // \x03vorbis
    ]);
    if (vorbisIdx >= 0) {
      return _parseVorbisComments(bytes, vorbisIdx + 7, bytes.length);
    }

    return const AudioTags();
  }

  static AudioTags _parseVorbisComments(Uint8List bytes, int start, int end) {
    var offset = start;
    if (offset + 4 > end) return const AudioTags();
    final vendorLen = _uint32LE(bytes, offset);
    offset += 4 + vendorLen;
    if (offset + 4 > end) return const AudioTags();

    final count = _uint32LE(bytes, offset);
    offset += 4;

    String? title;
    String? artist;
    String? album;

    for (var i = 0; i < count && offset + 4 <= end; i++) {
      final len = _uint32LE(bytes, offset);
      offset += 4;
      if (len <= 0 || offset + len > end) break;
      final comment = utf8.decode(
        bytes.sublist(offset, offset + len),
        allowMalformed: true,
      );
      offset += len;

      final eq = comment.indexOf('=');
      if (eq <= 0) continue;
      final key = comment.substring(0, eq).trim().toUpperCase();
      final value = comment.substring(eq + 1).trim();
      if (value.isEmpty) continue;

      switch (key) {
        case 'TITLE':
          title ??= value;
        case 'ARTIST':
          artist ??= value;
        case 'ALBUM':
          album ??= value;
      }
    }

    return AudioTags(title: title, artist: artist, album: album);
  }

  static AudioTags _parseMp4(Uint8List bytes) {
    final ilstIndex = _indexOfBytes(bytes, const [
      0x69, 0x6C, 0x73, 0x74, // ilst
    ]);
    if (ilstIndex < 4) return const AudioTags();

    final ilstSize = _uint32BE(bytes, ilstIndex - 4);
    final ilstEnd = (ilstIndex - 4 + ilstSize) < bytes.length
        ? (ilstIndex - 4 + ilstSize)
        : bytes.length;

    String? title;
    String? artist;
    String? album;

    var offset = ilstIndex + 4;
    while (offset + 8 <= ilstEnd) {
      final atomSize = _uint32BE(bytes, offset);
      if (atomSize < 8 || offset + atomSize > ilstEnd) break;
      final b0 = bytes[offset + 4];
      final b1 = bytes[offset + 5];
      final b2 = bytes[offset + 6];
      final b3 = bytes[offset + 7];

      // ©nam = [0xA9, 'n', 'a', 'm'], ©ART = [0xA9, 'A', 'R', 'T'], ©alb = [0xA9, 'a', 'l', 'b']
      final isTitle = b0 == 0xA9 && b1 == 0x6E && b2 == 0x61 && b3 == 0x6D;
      final isArtist = b0 == 0xA9 && b1 == 0x41 && b2 == 0x52 && b3 == 0x54;
      final isAlbum = b0 == 0xA9 && b1 == 0x61 && b2 == 0x6C && b3 == 0x62;

      if (isTitle || isArtist || isAlbum) {
        final value = _extractMp4DataText(bytes, offset + 8, offset + atomSize);
        if (value != null && value.isNotEmpty) {
          if (isTitle) title ??= value;
          if (isArtist) artist ??= value;
          if (isAlbum) album ??= value;
        }
      }

      offset += atomSize;
    }

    return AudioTags(title: title, artist: artist, album: album);
  }

  static String? _extractMp4DataText(Uint8List bytes, int start, int end) {
    var offset = start;
    while (offset + 16 <= end) {
      final size = _uint32BE(bytes, offset);
      if (size < 16 || offset + size > end) break;
      if (bytes[offset + 4] == 0x64 && // d
          bytes[offset + 5] == 0x61 && // a
          bytes[offset + 6] == 0x74 && // t
          bytes[offset + 7] == 0x61) {
        // a
        final textBytes = bytes.sublist(offset + 16, offset + size);
        final text = utf8
            .decode(textBytes, allowMalformed: true)
            .replaceAll('\x00', '')
            .trim();
        return text.isEmpty ? null : text;
      }
      offset += size;
    }
    return null;
  }

  static int _synchsafeInt(Uint8List b, int offset) =>
      ((b[offset] & 0x7F) << 21) |
      ((b[offset + 1] & 0x7F) << 14) |
      ((b[offset + 2] & 0x7F) << 7) |
      (b[offset + 3] & 0x7F);

  static int _uint32BE(Uint8List b, int offset) =>
      (b[offset] << 24) |
      (b[offset + 1] << 16) |
      (b[offset + 2] << 8) |
      b[offset + 3];

  static int _uint32LE(Uint8List b, int offset) =>
      b[offset] |
      (b[offset + 1] << 8) |
      (b[offset + 2] << 16) |
      (b[offset + 3] << 24);

  static int _indexOfBytes(Uint8List haystack, List<int> needle) {
    final limit = haystack.length - needle.length;
    for (var i = 0; i <= limit; i++) {
      var matched = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          matched = false;
          break;
        }
      }
      if (matched) return i;
    }
    return -1;
  }
}
