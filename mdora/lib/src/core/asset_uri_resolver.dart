/// Resolves `jiezi://asset/{file_id}` URIs to HTTP URLs.
///
/// The resolver is injected with a base URL and rewrites asset URIs
/// that appear in Markdown image/link references. This mirrors the
/// server-side asset URI scheme defined in `jiezi-cloud-kb`.
library;

/// Callback that resolves a `jiezi://` URI to a displayable HTTP URL.
///
/// Implementations may add authentication tokens or other query parameters.
typedef AssetUriResolverFn = String Function(String jieziUri);

/// The URI scheme prefix used for in-document asset references.
const String assetUriScheme = 'jiezi://asset/';

/// Returns `true` if [uri] uses the `jiezi://asset/` scheme.
bool isAssetUri(String uri) => uri.startsWith(assetUriScheme);

/// Extracts the file ID from a `jiezi://asset/{file_id}` URI.
///
/// Returns `null` if the URI doesn't match the expected scheme.
String? extractFileId(String uri) {
  if (!isAssetUri(uri)) return null;
  final id = uri.substring(assetUriScheme.length);
  return id.isEmpty ? null : id;
}

/// Creates a standard [AssetUriResolverFn] that maps
/// `jiezi://asset/{id}` → `{baseUrl}/api/v1/files/{id}`.
AssetUriResolverFn createHttpResolver(String baseUrl) {
  // Normalize: strip trailing slash.
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  return (String jieziUri) {
    final fileId = extractFileId(jieziUri);
    if (fileId == null) return jieziUri; // Pass through unrecognised URIs.
    return '$base/api/v1/files/$fileId';
  };
}

/// Rewrites all `jiezi://asset/` occurrences in a Markdown [line]
/// using the given [resolver].
///
/// Only rewrites URIs inside Markdown image `![alt](uri)` and
/// link `[text](uri)` syntax.
String resolveAssetUrisInLine(String line, AssetUriResolverFn resolver) {
  // Match Markdown link/image patterns: [...](...) or ![...](...).
  return line.replaceAllMapped(
    RegExp(
      r'(!?\[[^\]]*\])\((' + _escapeForRegex(assetUriScheme) + r'[^)]*)\)',
    ),
    (match) {
      final prefix = match.group(1)!; // e.g. `![alt]` or `[text]`
      final uri = match.group(2)!;
      return '$prefix(${resolver(uri)})';
    },
  );
}

String _escapeForRegex(String s) =>
    s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\]'), (m) => '\\${m[0]}');
