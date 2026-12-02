enum JpnHomeMode {
  remoteAccess,
  remoteSupport,
}

String formatJpnSupportShareText({
  required String id,
  required String password,
}) {
  final cleanId = id.trim();
  final cleanPw = password.trim();
  if (cleanPw.isEmpty || cleanPw == '-') {
    return 'サポートID: $cleanId';
  }
  return 'サポートID: $cleanId\nワンタイムパスワード: $cleanPw';
}

String? selectPreferredGoogleProvider(List<dynamic> options) {
  for (final item in options) {
    if (item is Map) {
      final name = (item['name'] ?? '').toString();
      if (name.toLowerCase().contains('google')) {
        return name;
      }
    }
  }
  for (final item in options) {
    if (item is Map) {
      final name = (item['name'] ?? '').toString();
      if (name.isNotEmpty) {
        return name;
      }
    }
  }
  return null;
}

bool shouldUseJpnClassicUi({
  required bool isIncomingOnly,
  required String builtinClassicOpt,
  required String localClassicOpt,
}) {
  if (isIncomingOnly) {
    return true;
  }
  if (localClassicOpt == 'Y') {
    return true;
  }
  if (localClassicOpt == 'N') {
    return false;
  }
  return builtinClassicOpt == 'Y';
}

String? extractHostFromApiUrl(String apiUrl) {
  final parsed = Uri.tryParse(apiUrl.trim());
  if (parsed == null || parsed.host.isEmpty) {
    return null;
  }
  if (parsed.hasPort && parsed.port != 443 && parsed.port != 80) {
    return '${parsed.host}:${parsed.port}';
  }
  return parsed.host;
}

bool isTunnelDomain(String apiUrl) {
  final parsed = Uri.tryParse(apiUrl.trim().toLowerCase());
  if (parsed == null) return false;
  return parsed.host.endsWith('.ts.net') ||
      parsed.host.endsWith('.trycloudflare.com');
}

bool isSafeHttpUrl(String raw) {
  final parsed = Uri.tryParse(raw.trim());
  if (parsed == null || parsed.host.isEmpty) {
    return false;
  }
  final scheme = parsed.scheme.toLowerCase();
  return scheme == 'https' || scheme == 'http';
}

String? buildWebClientUrl(String apiServer) {
  final trimmed = apiServer.trim();
  if (!isSafeHttpUrl(trimmed)) {
    return null;
  }
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
    return null;
  }
  return '${parsed.origin}/webclient/';
}

String formatJpnServerStatusLabel({
  required String apiServer,
  required bool useWebsocket,
}) {
  final host = extractHostFromApiUrl(apiServer);
  if (host == null || host.isEmpty) {
    return '公開サーバー（未設定）';
  }
  final mode = useWebsocket ? 'WebSocket' : '直接接続';
  return '自宅サーバー ($mode): $host';
}
