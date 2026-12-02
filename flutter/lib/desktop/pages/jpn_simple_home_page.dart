import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/address_book.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/common/widgets/peers_view.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/ab_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/models/user_model.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'jpn_simple_home_helpers.dart';
export 'jpn_simple_home_helpers.dart';

class JpnSimpleHomeView extends StatefulWidget {
  final VoidCallback onSwitchToClassicUi;
  final Widget helpCards;

  const JpnSimpleHomeView({
    Key? key,
    required this.onSwitchToClassicUi,
    required this.helpCards,
  }) : super(key: key);

  @override
  State<JpnSimpleHomeView> createState() => _JpnSimpleHomeViewState();
}

class _JpnSimpleHomeViewState extends State<JpnSimpleHomeView> {
  JpnHomeMode _mode = JpnHomeMode.remoteAccess;
  int _localListTab = 0; // 0: recent, 1: LAN
  bool _permanentPasswordSet = false;

  final IDTextEditingController _remoteIdController = IDTextEditingController();
  final FocusNode _remoteIdFocus = FocusNode();

  bool _googleAuthPending = false;
  bool _googleAuthPolling = false;
  String _googleAuthStatus = '';
  String _googleAuthUrl = '';
  String _serverStatusLabel = '公開サーバー（未設定）';
  Timer? _oidcPollTimer;

  @override
  void initState() {
    super.initState();
    hideAbTagsPanel.value = true;
    _refreshPermanentPasswordStatus();
    _refreshServerStatusLabel();
  }

  @override
  void dispose() {
    _oidcPollTimer?.cancel();
    _remoteIdController.dispose();
    _remoteIdFocus.dispose();
    super.dispose();
  }

  Future<void> _refreshPermanentPasswordStatus() async {
    final res = await bind.mainGetCommon(key: 'permanent-password-set');
    if (mounted) {
      setState(() {
        _permanentPasswordSet = res == 'true';
      });
    }
  }

  Future<void> _refreshServerStatusLabel() async {
    final api = await bind.mainGetOption(key: 'api-server');
    final ws = await bind.mainGetOption(key: 'allow-websocket');
    if (!mounted) return;
    setState(() {
      _serverStatusLabel = formatJpnServerStatusLabel(
        apiServer: api,
        useWebsocket: ws == 'Y',
      );
    });
  }

  Future<void> _showWebClientQrDialog() async {
    final api = await bind.mainGetOption(key: 'api-server');
    if (!mounted) return;
    final webUrl = buildWebClientUrl(api);
    if (webUrl == null) {
      showToast('先に同期サーバーを設定してください');
      await _showGoogleServerSetupGuide();
      return;
    }

    await gFFI.dialogManager.show((setDialogState, close, context) {
      return CustomAlertDialog(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_2_rounded, size: 22),
            SizedBox(width: 8),
            Text('iPad / ブラウザから接続 (Web クライアント)'),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 340, maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'iPad のカメラで下の QR コードを読み取ると、アプリを入れずに Chrome / Safari から接続できます。',
                style: TextStyle(fontSize: 13, height: 1.45),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: QrImageView(
                  data: webUrl,
                  version: QrVersions.auto,
                  size: 200,
                  gapless: false,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                webUrl,
                style: TextStyle(
                  fontSize: 12.5,
                  color: MyTheme.accent,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          dialogButton(
            'Close',
            onPressed: close,
            isOutline: true,
          ),
          dialogButton(
            'URL をコピー',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: webUrl));
              showToast(translate('Copied'));
            },
            isOutline: true,
          ),
          dialogButton(
            'ブラウザで開く',
            onPressed: () {
              final parsed = Uri.tryParse(webUrl);
              if (parsed != null && isSafeHttpUrl(webUrl)) {
                unawaited(
                    launchUrl(parsed, mode: LaunchMode.externalApplication));
              }
            },
          ),
        ],
        onCancel: close,
      );
    });
  }

  Future<void> _startGoogleLogin() async {
    if (_googleAuthPending) return;
    setState(() {
      _googleAuthPending = true;
      _googleAuthStatus = '認証サーバーを確認しています...';
      _googleAuthUrl = '';
    });

    String? providerOp;
    try {
      final opts = await UserModel.queryOidcLoginOptions();
      providerOp = selectPreferredGoogleProvider(opts);
    } catch (_) {
      providerOp = null;
    }

    if (!mounted) return;

    if (providerOp == null) {
      setState(() {
        _googleAuthPending = false;
        _googleAuthStatus = '';
      });
      _showGoogleServerSetupGuide();
      return;
    }

    try {
      await bind.mainAccountAuthCancel();
      await bind.mainAccountAuth(op: providerOp, rememberMe: true);
      if (!mounted) return;
      setState(() {
        _googleAuthStatus = translate('Waiting account auth');
      });
      _oidcPollTimer?.cancel();
      _oidcPollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
        await _pollGoogleAuth();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _googleAuthPending = false;
        _googleAuthStatus = '';
      });
      showToast('Google ログインの開始に失敗しました: $e');
    }
  }

  Future<void> _pollGoogleAuth() async {
    if (!mounted || !_googleAuthPending) {
      _oidcPollTimer?.cancel();
      return;
    }
    if (_googleAuthPolling) return;
    _googleAuthPolling = true;
    try {
      final raw = await bind.mainAccountAuthResult();
      if (raw.isEmpty || !mounted) return;
      final map = jsonDecode(raw) as Map<String, dynamic>?;
      if (map == null) return;

      final failedMsg = (map['failed_msg'] ?? '').toString();
      final url = (map['url'] ?? '').toString();
      final urlLaunched = (map['url_launched'] as bool?) ?? false;
      final authBody = map['auth_body'];

      if (authBody is Map<String, dynamic>) {
        _oidcPollTimer?.cancel();
        try {
          gFFI.userModel.getLoginResponseFromAuthBody(authBody);
        } catch (e) {
          debugPrint('OIDC parse error: $e');
        }
        await gFFI.abModel.pullAb(
          force: ForcePullAb.listAndCurrent,
          quiet: true,
        );
        if (!mounted) return;
        setState(() {
          _googleAuthPending = false;
          _googleAuthStatus = '';
          _googleAuthUrl = '';
        });
        showToast('Google アカウントでログインしました');
        return;
      }

      if (failedMsg.isNotEmpty) {
        _oidcPollTimer?.cancel();
        await bind.mainAccountAuthCancel();
        if (!mounted) return;
        setState(() {
          _googleAuthPending = false;
          _googleAuthStatus = '';
          _googleAuthUrl = '';
        });
        showToast(translate(failedMsg));
        return;
      }

      if (url.isNotEmpty && _googleAuthUrl.isEmpty && isSafeHttpUrl(url)) {
        final safeUrl = url.trim();
        setState(() {
          _googleAuthUrl = safeUrl;
        });
        if (!urlLaunched) {
          final parsed = Uri.tryParse(safeUrl);
          if (parsed != null) {
            unawaited(
                launchUrl(parsed, mode: LaunchMode.externalApplication));
          }
        }
      }
    } catch (_) {
    } finally {
      _googleAuthPolling = false;
    }
  }

  Future<void> _cancelGoogleAuth() async {
    _oidcPollTimer?.cancel();
    await bind.mainAccountAuthCancel();
    if (!mounted) return;
    setState(() {
      _googleAuthPending = false;
      _googleAuthStatus = '';
      _googleAuthUrl = '';
    });
  }

  Future<void> _showGoogleServerSetupGuide() async {
    final currentApi = await bind.mainGetOption(key: 'api-server');
    final currentId = await bind.mainGetOption(key: 'custom-rendezvous-server');
    final currentKey = await bind.mainGetOption(key: 'key');
    final currentWs = await bind.mainGetOption(key: 'allow-websocket');
    if (!mounted) return;

    final apiCtrl = TextEditingController(text: currentApi);
    final idCtrl = TextEditingController(text: currentId);
    final keyCtrl = TextEditingController(text: currentKey);
    bool useWs = currentWs == 'Y' || isTunnelDomain(currentApi);
    String? errText;

    await gFFI.dialogManager.show((setDialogState, close, context) {
      Future<void> saveAndSignIn() async {
        final api = apiCtrl.text.trim();
        if (!isSafeHttpUrl(api)) {
          setDialogState(() {
            errText = 'http:// または https:// から始まる有効な同期サーバー URL を入力してください';
          });
          return;
        }
        await bind.mainSetOption(key: 'api-server', value: api);
        final resolvedId = idCtrl.text.trim().isNotEmpty
            ? idCtrl.text.trim()
            : (useWs ? (extractHostFromApiUrl(api) ?? '') : '');
        if (resolvedId.isNotEmpty) {
          await bind.mainSetOption(
            key: 'custom-rendezvous-server',
            value: resolvedId,
          );
          if (useWs) {
            await bind.mainSetOption(key: 'relay-server', value: resolvedId);
          }
        }
        await bind.mainSetOption(
          key: 'allow-websocket',
          value: useWs ? 'Y' : 'N',
        );
        if (keyCtrl.text.trim().isNotEmpty) {
          await bind.mainSetOption(key: 'key', value: keyCtrl.text.trim());
        }
        unawaited(_refreshServerStatusLabel());
        close();
        await _startGoogleLogin();
      }

      return CustomAlertDialog(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/auth-google.svg', width: 20),
            const SizedBox(width: 8),
            const Text('Google アカウント同期サーバーの設定'),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 460, maxWidth: 500),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Google アカウントでログインしてマイパソコン一覧を同期するため、Google OAuth 対応の同期サーバー（API サーバー）を指定してください。',
                style: TextStyle(fontSize: 13.5, height: 1.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: apiCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '同期サーバー URL（必須）',
                  hintText: 'https://rd.example.jp',
                  errorText: errText,
                ),
                onChanged: (val) {
                  setDialogState(() {
                    errText = null;
                    if (isTunnelDomain(val)) {
                      useWs = true;
                    }
                  });
                },
                onSubmitted: (_) => saveAndSignIn(),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: useWs,
                onChanged: (v) {
                  if (v != null) {
                    setDialogState(() => useWs = v);
                  }
                },
                title: const Text(
                  'WebSocket (wss://) モードを使用（自宅PC / Tailscale Funnel / Cloudflare Tunnel 向け）',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                  labelText: '接続仲介サーバー（ID サーバー・任意）',
                  hintText: 'hbbs.example.jp:21116',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'サーバー公開鍵（Key・任意）',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '※ 配布時は実行ファイルと同じフォルダに rustdesk-jpn.json を配置することで、この入力画面を省略して最初からワンクリックで Google ログインできます。',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
        ),
        actions: [
          dialogButton(
            'Cancel',
            onPressed: close,
            isOutline: true,
          ),
          dialogButton(
            '詳細ネットワーク設定',
            onPressed: () {
              close();
              DesktopSettingPage.switch2page(SettingsTabKey.network);
            },
            isOutline: true,
          ),
          dialogButton(
            '保存して Google でログイン',
            onPressed: saveAndSignIn,
          ),
        ],
        onSubmit: saveAndSignIn,
        onCancel: close,
      );
    });

    apiCtrl.dispose();
    idCtrl.dispose();
    keyCtrl.dispose();
  }

  void _connectToSupportPeer({bool isFileTransfer = false}) {
    final id = _remoteIdController.id.trim();
    if (id.isEmpty) {
      _remoteIdFocus.requestFocus();
      showToast('相手のサポート ID を入力してください');
      return;
    }
    connect(context, id, isFileTransfer: isFileTransfer);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? const Color(0xFF1E222A) : Colors.white;
    final bgColor =
        isDark ? const Color(0xFF14171D) : const Color(0xFFF5F7FA);

    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Container(
        color: bgColor,
        child: Column(
          children: [
            _buildTopNavigation(context, surfaceColor, isDark),
            const Divider(height: 1),
            widget.helpCards,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                child: _mode == JpnHomeMode.remoteAccess
                    ? _buildRemoteAccessBody(context, surfaceColor, isDark)
                    : _buildRemoteSupportBody(context, surfaceColor, isDark),
              ),
            ),
            const Divider(height: 1),
            Container(
              color: surfaceColor,
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  const Expanded(child: OnlineStatusWidget()),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: MyTheme.accent.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _serverStatusLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: MyTheme.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopNavigation(
      BuildContext context, Color surfaceColor, bool isDark) {
    return Container(
      color: surfaceColor,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          _buildModeTabButton(
            context: context,
            icon: Icons.devices_rounded,
            label: 'マイパソコン',
            selected: _mode == JpnHomeMode.remoteAccess,
            onTap: () => setState(() => _mode = JpnHomeMode.remoteAccess),
          ),
          const SizedBox(width: 10),
          _buildModeTabButton(
            context: context,
            icon: Icons.support_agent_rounded,
            label: 'リモートサポート',
            selected: _mode == JpnHomeMode.remoteSupport,
            onTap: () => setState(() => _mode = JpnHomeMode.remoteSupport),
          ),
          const Spacer(),
          if (!bind.isDisableAccount()) _buildAccountHeaderAction(context),
          const SizedBox(width: 8),
          Tooltip(
            message: 'iPad / ブラウザ接続 (QRコード)',
            child: IconButton(
              icon: const Icon(Icons.qr_code_2_rounded, size: 20),
              onPressed: _showWebClientQrDialog,
            ),
          ),
          Tooltip(
            message: '従来の詳細画面に切り替え',
            child: IconButton(
              icon: const Icon(Icons.dashboard_customize_outlined, size: 20),
              onPressed: widget.onSwitchToClassicUi,
            ),
          ),
          if (!bind.isDisableSettings())
            Tooltip(
              message: translate('Settings'),
              child: IconButton(
                icon: const Icon(Icons.settings_outlined, size: 20),
                onPressed: DesktopTabPage.onAddSetting,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildModeTabButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final accent = MyTheme.accent;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withOpacity(0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? accent : Colors.grey.withOpacity(0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: selected ? accent : null),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? accent : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountHeaderAction(BuildContext context) {
    return Obx(() {
      if (gFFI.userModel.isLogin) {
        final name = gFFI.userModel.displayNameOrUserName;
        return PopupMenuButton<String>(
          tooltip: 'アカウント管理',
          onSelected: (v) async {
            if (v == 'refresh') {
              await gFFI.abModel.pullAb(
                force: ForcePullAb.listAndCurrent,
                quiet: false,
              );
            } else if (v == 'logout') {
              logOutConfirmDialog();
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'refresh',
              child: Text('マイパソコン一覧を更新'),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Text('ログアウト'),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_circle_outlined, size: 18),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return OutlinedButton.icon(
        onPressed: _googleAuthPending ? null : _startGoogleLogin,
        icon: SvgPicture.asset('assets/auth-google.svg', width: 16),
        label: const Text(
          'Google でログイン',
          style: TextStyle(fontSize: 13),
        ),
      );
    });
  }

  Widget _buildRemoteAccessBody(
      BuildContext context, Color surfaceColor, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildThisComputerAccessCard(context, surfaceColor),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withOpacity(0.18)),
            ),
            child: Obx(() {
              if (gFFI.userModel.isLogin) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.computer_rounded, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          '同期されたマイパソコン',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () {
                            hideAbTagsPanel.value = !hideAbTagsPanel.value;
                          },
                          icon: const Icon(Icons.label_outline, size: 16),
                          label: Text(
                            hideAbTagsPanel.value ? 'タグを表示' : 'タグを隠す',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Expanded(child: AddressBook()),
                  ],
                );
              }
              return _buildLoggedOutAccessSection(context);
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildThisComputerAccessCard(
      BuildContext context, Color surfaceColor) {
    return Selector<ServerModel, String>(
      selector: (_, model) => model.serverId.text,
      builder: (context, idText, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.18)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: MyTheme.accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.desktop_windows_rounded,
                    color: MyTheme.accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'このパソコン（常時アクセス設定）',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _permanentPasswordSet
                                ? const Color(0xFF0A9471).withOpacity(0.14)
                                : Colors.orange.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _permanentPasswordSet ? '固定パスワード設定済' : '固定パスワード未設定',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _permanentPasswordSet
                                  ? const Color(0xFF0A9471)
                                  : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      'このパソコンの ID: ${idText.isEmpty ? "取得中..." : idText}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (!bind.isDisableSettings())
                ElevatedButton.icon(
                  onPressed: () {
                    setPasswordDialog(
                      notEmptyCallback: _refreshPermanentPasswordStatus,
                    );
                  },
                  icon: const Icon(Icons.pin_outlined, size: 18),
                  label: Text(
                    _permanentPasswordSet ? '固定パスワード変更' : '固定パスワードを設定',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoggedOutAccessSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!bind.isDisableAccount())
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: MyTheme.accent.withOpacity(0.07),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MyTheme.accent.withOpacity(0.22)),
            ),
            child: Row(
              children: [
                SvgPicture.asset('assets/auth-google.svg', width: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Google アカウントで自分のパソコンを自動同期',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _googleAuthPending
                            ? _googleAuthStatus
                            : 'ログインすると自宅や職場のパソコンが一覧に表示され、ワンクリックで接続できます。',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      if (_googleAuthPending && _googleAuthUrl.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: InkWell(
                            onTap: () {
                              Clipboard.setData(
                                  ClipboardData(text: _googleAuthUrl));
                              showToast(translate('Copied'));
                            },
                            child: Text(
                              'ブラウザが開かない場合はこちらをクリックしてURLをコピー',
                              style: TextStyle(
                                fontSize: 12,
                                color: MyTheme.accent,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (_googleAuthPending)
                  OutlinedButton(
                    onPressed: _cancelGoogleAuth,
                    child: Text(translate('Cancel')),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _startGoogleLogin,
                    icon: const Icon(Icons.login_rounded, size: 17),
                    label: const Text('Google でログイン'),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            ChoiceChip(
              label: const Text('最近の接続先'),
              selected: _localListTab == 0,
              onSelected: (_) => setState(() => _localListTab = 0),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('同じネットワーク内のPC'),
              selected: _localListTab == 1,
              onSelected: (_) => setState(() => _localListTab = 1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _localListTab == 0
              ? RecentPeersView(menuPadding: kDesktopMenuPadding)
              : DiscoveredPeersView(menuPadding: kDesktopMenuPadding),
        ),
      ],
    );
  }

  Widget _buildRemoteSupportBody(
      BuildContext context, Color surfaceColor, bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        final shareCard = _buildShareThisScreenCard(context, surfaceColor);
        final connectCard = _buildConnectToPeerCard(context, surfaceColor);

        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: shareCard),
              const SizedBox(width: 20),
              Expanded(child: connectCard),
            ],
          );
        }
        return SingleChildScrollView(
          child: Column(
            children: [
              shareCard,
              const SizedBox(height: 16),
              connectCard,
            ],
          ),
        );
      },
    );
  }

  Widget _buildShareThisScreenCard(BuildContext context, Color surfaceColor) {
    return Selector<ServerModel, ({bool showOneTime, String idText, String pwText})>(
      selector: (_, model) {
        final showOneTime = model.approveMode != 'click' &&
            model.verificationMethod != kUsePermanentPassword;
        final idText = model.serverId.text;
        final pwText = showOneTime ? model.serverPasswd.text : '（承認クリック方式）';
        return (showOneTime: showOneTime, idText: idText, pwText: pwText);
      },
      builder: (context, state, _) {
        final showOneTime = state.showOneTime;
        final idText = state.idText;
        final pwText = state.pwText;

        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.withOpacity(0.18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.screen_share_outlined,
                      color: MyTheme.accent, size: 24),
                  const SizedBox(width: 10),
                  const Text(
                    'この画面を共有（サポートを受ける）',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '信頼できる相手に下のサポート ID とワンタイムパスワードを伝えてください。',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'サポート ID',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              SelectableText(
                idText.isEmpty ? '--- --- ---' : idText,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text(
                    'ワンタイムパスワード',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                  if (showOneTime) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: '新しいワンタイムパスワードを再発行',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => bind.mainUpdateTemporaryPassword(),
                        child: const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Icon(Icons.refresh_rounded, size: 18),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                pwText,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: ElevatedButton.icon(
                  onPressed: () {
                    if (idText.trim().isEmpty) {
                      showToast('サポート ID の取得を待っています');
                      return;
                    }
                    final text = formatJpnSupportShareText(
                      id: idText,
                      password: showOneTime ? pwText : '',
                    );
                    Clipboard.setData(ClipboardData(text: text));
                    showToast('ID とパスワードをコピーしました');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('ID とパスワードをまとめてコピー'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildConnectToPeerCard(BuildContext context, Color surfaceColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withOpacity(0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.laptop_windows_rounded,
                  color: MyTheme.accent, size: 24),
              const SizedBox(width: 10),
              const Text(
                '相手のパソコンを操作（サポートする）',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '相手から教えてもらったサポート ID を入力して接続します。',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '相手のサポート ID',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _remoteIdController,
            focusNode: _remoteIdFocus,
            inputFormatters: [IDTextInputFormatter()],
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
            ),
            decoration: InputDecoration(
              hintText: '例: 123 456 789',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onSubmitted: (_) => _connectToSupportPeer(),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: () => _connectToSupportPeer(),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('画面に接続する'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => _connectToSupportPeer(isFileTransfer: true),
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: const Text('ファイル送受信'),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: '相手のパソコンに Wake-on-LAN (電源オン) 信号を送信',
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final id = _remoteIdController.id.trim();
                      if (id.isEmpty) {
                        _remoteIdFocus.requestFocus();
                        showToast('電源オンする相手の ID を入力してください');
                        return;
                      }
                      bind.mainWol(id: id);
                      showToast('Wake-on-LAN 信号（電源オン）を送信しました');
                    },
                    icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                    label: const Text('電源オン'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
