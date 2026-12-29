import 'package:mdora/src/core/asset_uri_resolver.dart';
import 'package:test/test.dart';

void main() {
  group('isAssetUri', () {
    test('recognises asset URI', () {
      expect(isAssetUri('jiezi://asset/abc-123'), isTrue);
    });

    test('rejects http URI', () {
      expect(isAssetUri('https://example.com/file'), isFalse);
    });

    test('rejects partial scheme', () {
      expect(isAssetUri('jiezi://asse'), isFalse);
    });
  });

  group('extractFileId', () {
    test('extracts ID from valid URI', () {
      expect(extractFileId('jiezi://asset/abc-123'), 'abc-123');
    });

    test('returns null for non-asset URI', () {
      expect(extractFileId('https://example.com'), isNull);
    });

    test('returns null for empty ID', () {
      expect(extractFileId('jiezi://asset/'), isNull);
    });
  });

  group('createHttpResolver', () {
    test('maps asset URI to HTTP URL', () {
      final resolve = createHttpResolver('https://cloud.example.com');
      expect(
        resolve('jiezi://asset/file-42'),
        'https://cloud.example.com/api/v1/files/file-42',
      );
    });

    test('strips trailing slash from base URL', () {
      final resolve = createHttpResolver('https://cloud.example.com/');
      expect(
        resolve('jiezi://asset/file-42'),
        'https://cloud.example.com/api/v1/files/file-42',
      );
    });

    test('passes through non-asset URIs unchanged', () {
      final resolve = createHttpResolver('https://cloud.example.com');
      expect(resolve('https://other.com/img.png'), 'https://other.com/img.png');
    });
  });

  group('resolveAssetUrisInLine', () {
    final resolver = createHttpResolver('https://host.io');

    test('resolves image URI', () {
      const line = '![photo](jiezi://asset/img-1)';
      expect(
        resolveAssetUrisInLine(line, resolver),
        '![photo](https://host.io/api/v1/files/img-1)',
      );
    });

    test('resolves link URI', () {
      const line = '[doc](jiezi://asset/doc-2)';
      expect(
        resolveAssetUrisInLine(line, resolver),
        '[doc](https://host.io/api/v1/files/doc-2)',
      );
    });

    test('does not touch non-asset links', () {
      const line = '[google](https://google.com)';
      expect(resolveAssetUrisInLine(line, resolver), line);
    });

    test('resolves multiple URIs on one line', () {
      const line = '![a](jiezi://asset/1) and [b](jiezi://asset/2)';
      final result = resolveAssetUrisInLine(line, resolver);
      expect(result, contains('https://host.io/api/v1/files/1'));
      expect(result, contains('https://host.io/api/v1/files/2'));
    });

    test('leaves plain text unchanged', () {
      const line = 'No links here.';
      expect(resolveAssetUrisInLine(line, resolver), line);
    });
  });
}
