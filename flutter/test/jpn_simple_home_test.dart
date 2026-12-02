import 'package:flutter_hbb/desktop/pages/jpn_simple_home_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatJpnSupportShareText', () {
    test('formats ID and one-time password for Japanese chat sharing', () {
      expect(
        formatJpnSupportShareText(id: ' 123 456 789 ', password: ' abcd12 '),
        'サポートID: 123 456 789\nワンタイムパスワード: abcd12',
      );
    });

    test('omits password line when click-approval mode has no password', () {
      expect(
        formatJpnSupportShareText(id: '123 456 789', password: ''),
        'サポートID: 123 456 789',
      );
      expect(
        formatJpnSupportShareText(id: '123 456 789', password: '-'),
        'サポートID: 123 456 789',
      );
    });
  });

  group('selectPreferredGoogleProvider', () {
    test('prefers Google OIDC provider when multiple providers exist', () {
      final providers = [
        {'name': 'github'},
        {'name': 'oidc/google'},
        {'name': 'azure'},
      ];
      expect(selectPreferredGoogleProvider(providers), 'oidc/google');
    });

    test('falls back to first valid OIDC provider if Google is named custom', () {
      final providers = [
        {'name': 'company-sso'},
      ];
      expect(selectPreferredGoogleProvider(providers), 'company-sso');
    });

    test('returns null when no OIDC providers are configured', () {
      expect(selectPreferredGoogleProvider(const []), isNull);
    });
  });

  group('shouldUseJpnClassicUi', () {
    test('defaults to simple Chrome-Remote-Desktop style UI', () {
      expect(
        shouldUseJpnClassicUi(
          isIncomingOnly: false,
          builtinClassicOpt: '',
          localClassicOpt: '',
        ),
        isFalse,
      );
    });

    test('allows local user toggle to override builtin preset', () {
      expect(
        shouldUseJpnClassicUi(
          isIncomingOnly: false,
          builtinClassicOpt: '',
          localClassicOpt: 'Y',
        ),
        isTrue,
      );
      expect(
        shouldUseJpnClassicUi(
          isIncomingOnly: false,
          builtinClassicOpt: 'Y',
          localClassicOpt: 'N',
        ),
        isFalse,
      );
    });

    test('keeps incoming-only compact host window intact', () {
      expect(
        shouldUseJpnClassicUi(
          isIncomingOnly: true,
          builtinClassicOpt: '',
          localClassicOpt: 'N',
        ),
        isTrue,
      );
    });
  });

  group('Home Windows 11 tunnel URL helpers', () {
    test('detects Tailscale Funnel and Cloudflare Tunnel domains', () {
      expect(isTunnelDomain('https://home-win11.tail1234.ts.net'), isTrue);
      expect(isTunnelDomain('https://rd.example.jp'), isFalse);
    });

    test('extracts clean host for automatic WebSocket ID/Relay setup', () {
      expect(
        extractHostFromApiUrl('https://home-win11.tail1234.ts.net/'),
        'home-win11.tail1234.ts.net',
      );
      expect(
        extractHostFromApiUrl('https://home-win11.tail1234.ts.net:8443'),
        'home-win11.tail1234.ts.net:8443',
      );
    });

    test('isSafeHttpUrl allows http/https hosts and rejects dangerous schemes',
        () {
      expect(isSafeHttpUrl('https://rd.example.jp/oidc/auth'), isTrue);
      expect(isSafeHttpUrl('  http://localhost:21114  '), isTrue);
      expect(isSafeHttpUrl('file:///C:/Windows/System32/calc.exe'), isFalse);
      expect(isSafeHttpUrl('javascript:alert(1)'), isFalse);
      expect(isSafeHttpUrl('ms-msdt:/id'), isFalse);
      expect(isSafeHttpUrl('https://'), isFalse);
      expect(isSafeHttpUrl(''), isFalse);
    });

    test('buildWebClientUrl normalizes origin and rejects unsafe URLs', () {
      expect(
        buildWebClientUrl('https://home-pc.tail1234.ts.net/api/'),
        'https://home-pc.tail1234.ts.net/webclient/',
      );
      expect(
        buildWebClientUrl('https://rd.example.jp:8443'),
        'https://rd.example.jp:8443/webclient/',
      );
      expect(buildWebClientUrl('file:///etc/passwd'), isNull);
      expect(buildWebClientUrl(''), isNull);
    });

    test('formatJpnServerStatusLabel summarizes configured server mode', () {
      expect(
        formatJpnServerStatusLabel(
          apiServer: 'https://home-pc.tail1234.ts.net',
          useWebsocket: true,
        ),
        '自宅サーバー (WebSocket): home-pc.tail1234.ts.net',
      );
      expect(
        formatJpnServerStatusLabel(
          apiServer: 'https://rd.example.jp',
          useWebsocket: false,
        ),
        '自宅サーバー (直接接続): rd.example.jp',
      );
      expect(
        formatJpnServerStatusLabel(apiServer: '', useWebsocket: false),
        '公開サーバー（未設定）',
      );
    });
  });
}
