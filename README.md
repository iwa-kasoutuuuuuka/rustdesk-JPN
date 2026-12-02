<p align="center">
  <img src="res/logo-header.svg" alt="RustDesk-JPN"><br>
  <strong>日本語に完全対応・Google アカウントでログインできる、簡単＆軽量リモートデスクトップ</strong>
</p>

> [!CAUTION]
> **不正利用の禁止に関する免責事項**  
> 本ソフトウェアを無断アクセス・不正操作・プライバシー侵害・サポート詐欺などの違法または非倫理的な目的で使用することを固く禁じます。開発者は本アプリケーションの悪用について一切の責任を負いません。

---

## 概要

**RustDesk-JPN**（[`iwa-kasoutuuuuuka/rustdesk-JPN`](https://github.com/iwa-kasoutuuuuuka/rustdesk-JPN)）は、オープンソースのリモートデスクトップ [RustDesk](https://github.com/rustdesk/rustdesk) をベースに、**Google Chrome リモートデスクトップのような直感的な操作感・軽快さ**と**日本の PC 環境への完全対応**を実現するために設計された日本語特化エディションです。

| 特徴 | 内容 |
| :--- | :--- |
| **日本語に完全対応** | UI 文言を専門用語や不自然な直訳のない自然な日本語へ全面刷新。さらに Windows ↔ Windows 間での **JIS 106/109 配列特殊キー（`半角/全角`・`変換`・`無変換`・`カタカナ/ひらがな`・`ろ (\ / _)`・`¥ (\|)`）の物理スキャンコード透過**と、操作中の **ローカル Windows IME 自動抑制（二重変換防止）** を実装しています。 |
| **Google アカウントにてログイン** | 従来の複雑な ID・パスワード管理を廃し、**Google アカウント（OAuth 2.0 / OIDC）でのワンクリックログイン**に統一。ログインするだけで自宅や職場の「マイパソコン」一覧が自動同期されます。 |
| **迷わない 2 モード画面** | 起動直後のホーム画面を **「マイパソコン（常時アクセス）」** と **「リモートサポート（ワンタイム共有）」** の 2 タブに集約。LINE やチャットにそのまま貼れる「ID とパスワードをまとめてコピー」や **Wake-on-LAN（「電源オン」）**、画面下部への接続サーバー状態バッジを備えています（右上から従来の詳細画面へも切り替え可能）。 |
| **iPad・ブラウザ対応（アプリ不要）** | ヘッダー右上の **「QR コード（iPad / ブラウザ接続）」** ボタンから `/webclient/` URL と QR コードを表示でき、iPad の **Google Chrome / Safari** 等でカメラ読取するだけでアプリなし接続が可能です。 |
| **操作中ツールバーの日本語最適化** | 接続中のツールバーに **ワンクリック画面拡大プリセット（`画面に合わせる` / `100%` / `125%` / `150%`）**、日本語向けのわかりやすい **画質メニュー（文字くっきり / バランス / 動きなめらか・省データ）**、および **「ローカル IME 自動オフ（JIS 最適化）」の即時切替** を搭載しています。 |
| **軽量ビルド ＆ 国内回線最適化** | 既定有効の `jpn-slim` フィーチャにより、未使用の **51 言語の翻訳データ**や**リモートプリンタードライバ**等をバイナリから削減。また日本の光回線（v6プラス / transix 等の IPoE：MAP-E・DS-Lite）で P2P 直結率を高める **IPv6 ダイレクト接続優先設定**を標準適用しています。 |

---

## 画面モード・追加機能と使用方法

### 1. マイパソコン（自分の PC へ常時アクセス）
1. アクセスされる側の PC で **「固定パスワードを設定」** から常時アクセス用パスワードを設定します。
2. 右上または画面中央の **「Google でログイン」** をクリックし、ブラウザで Google アカウント認証を行います。
3. 同じ Google アカウントでログインした他の PC から、**「同期されたマイパソコン」** 一覧をクリックするだけで即座にリモート接続できます。
4. 画面下部のステータスバーでは、現在接続中の自宅サーバー方式（`WebSocket` / `直接接続`）とホスト名を一目で確認できます。

### 2. リモートサポート（家族・顧客・チームメンバーの画面共有）
- **サポートを受ける側**: 「リモートサポート」タブを開き、**「ID とパスワードをまとめてコピー」** を押して相手に伝えるだけです（ワンタイムパスワードの再発行ボタンも備えています）。
- **サポートする側**: 教えてもらった 9〜10 桁のサポート ID を入力し、**「画面に接続する」**（または「ファイル送受信」、スリープ・電源オフ端末への **「電源オン (Wake-on-LAN)」**）をクリックします。

### 3. iPad・ブラウザからのアプリ不要接続（Google Chrome / Safari）
1. Windows 版アプリの右上にある **QR コードアイコン（`iPad / ブラウザ接続`）** をクリックすると、接続先 URL（`https://<ドメイン>/webclient/`）と QR コードが表示されます。
2. iPad のカメラで読み取り、**Google Chrome**（または Safari）で開くだけでアプリをインストールせずに Google ログイン＆操作が行えます（iPadOS 16.4 以降推奨。映像が出ない場合は H.264 または `/webclient2/` をご利用ください）。

### 4. リモート操作中ツールバーの使い方
- **画面拡大プリセット**: 表示メニューから `画面に合わせる` / `100%` / `125%` / `150%` をワンクリックで切り替えられます。
- **画質プリセット**: 表示メニュー内の「画質」から `文字くっきり（高画質）` / `バランス（標準）` / `動きなめらか・省データ` を選択できます。
- **ローカル IME 自動オフ切替**: キーボード設定メニューから「ローカル IME 自動オフ（JIS 最適化）」をセッション中にオン／オフできます。

---

## Google アカウントログイン ＆ サーバー構築ガイド

本アプリはオープンソースの `rustdesk-server`（`hbbs` / `hbbr`）および OIDC 対応 API サーバーと連携します。  
**VPS を借りずに「常時起動している自宅の Windows 11 PC」を使ってランニングコスト完全 0 円（ドメイン購入不要・ルーターのポート開放不要）で構築する方法**と、**独自ドメイン＋VPS（Caddy 自動 HTTPS）で構築する方法**の両方に対応しています。

---

### 方法A【おすすめ・完全 0 円】：常時起動の自宅 Windows 11 PC をサーバーにする
日本の家庭用光回線（v6プラス / transix 等の MAP-E・DS-Lite やマンション回線）ではルーターのポート開放ができないことが多いですが、**Tailscale Funnel（無料）＋ WebSocket (`wss://`) モード ＋ Caddy 経路振り分け**を使うことで、**ポート開放なし・固定IPなし・ドメイン代 0 円**で本物の HTTPS ドメイン（`https://<PC名>.<tailnet>.ts.net`）を取得して全機能を公開できます。  
（※ 接続する側の PC や相手の PC に Tailscale をインストールする必要はありません。）

#### 手順 1: 自宅 Windows 11 PC の下準備（初回のみ）
1. 自宅 Windows 11 PC に [Docker Desktop](https://www.docker.com/products/docker-desktop/) と [Tailscale](https://tailscale.com/download)（無料プラン）をインストールしてログインします。
2. Tailscale 管理コンソール（[DNS 設定](https://login.tailscale.com/admin/dns) → **HTTPS Certificates** を有効化、[Access Controls](https://login.tailscale.com/admin/acls) で Funnel を有効化）をオンにし、割り当てられたドメイン名（例: `home-pc.tail12345.ts.net`）を確認します。

#### 手順 2: Google Cloud Console で OAuth クライアントを作成（無料）
1. [Google Cloud Console](https://console.cloud.google.com/) の「API とサービス」→「OAuth 同意画面」を作成し（スコープは `openid`, `email`, `profile` のみ）、ステータスを **「アプリを公開（本番環境）」** に切り替えます。
2. 「認証情報」→「認証情報を作成」→ **「OAuth クライアント ID」**（ウェブ アプリケーション）を作成し、**承認済みのリダイレクト URI** に以下を登録します：
   ```text
   https://<あなたのPC名>.<tailnet名>.ts.net/api/oidc/callback
   ```
3. 発行された `Client ID` と `Client Secret` を控えます。

#### 手順 3: ワンクリックスクリプトで起動 ＆ `rustdesk-jpn.json` 自動生成
詳しい手順はビジュアル版マニュアル（[`HOME_WIN11_SETUP.html`](HOME_WIN11_SETUP.html) / [`HOME_WIN11_SETUP.txt`](HOME_WIN11_SETUP.txt)）も参照できます。  
PowerShell で以下を実行します（[`deploy/start-home-win11.ps1`](deploy/start-home-win11.ps1)）：

```powershell
Copy-Item .\deploy\.env.example .\deploy\.env
notepad .\deploy\.env   # PUBLIC_DOMAIN, GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET を記入して保存
.\deploy\start-home-win11.ps1
```

これだけで以下がすべて自動実行されます：
- `hbbs` / `hbbr`（`-k _` 公開鍵認証必須）の先行起動と公開鍵専用ディレクトリ（`deploy/data-pub/`）への鍵分離コピー
- `rustdesk-api`（`RUSTDESK_API_APP_WEB_CLIENT=1` 有効）と `Caddy`（`/ws/id`, `/ws/relay`, `/api/*` の単一ポート統合プロキシ・`encode zstd gzip` 圧縮）の起動
- `tailscale funnel --bg 8080` によるインターネット向け自動 HTTPS（443 番）公開
- 配布用 **`deploy/rustdesk-jpn.json`（`"use_websocket": true` 設定済み・UTF-8 BOM なし）の自動生成**

#### 自宅 Windows 11 サーバー運用スクリプト一覧
| スクリプト | 用途・使用方法 |
| :--- | :--- |
| [`deploy/start-home-win11.ps1`](deploy/start-home-win11.ps1) | 初回起動・`.env` 検証・鍵分離・Funnel 公開・`rustdesk-jpn.json` 生成（`-WaitForDockerSeconds` 対応） |
| [`deploy/install-autostart-win11.ps1`](deploy/install-autostart-win11.ps1) | Windows 再起動 / ログオン時にサーバーを自動起動するタスクスケジューラ登録（解除は `-Uninstall`） |
| [`deploy/check-home-win11.ps1`](deploy/check-home-win11.ps1) | コンテナ稼働・公開鍵分離・Tailscale Funnel・HTTPS ヘッダー・`0.0.0.0` 待受・AC スリープ無効の一括診断 |
| [`deploy/backup-home-win11.ps1`](deploy/backup-home-win11.ps1) | `deploy/data`（鍵）と `deploy/api-data`（端末一覧 DB）を `deploy/backups/` へ ZIP 退避（`-IncludeEnv` で `.env` 同梱可） |

---

### セキュリティ・高速化設計の概要
- **リバースプロキシ防御（[`deploy/Caddyfile`](deploy/Caddyfile)）**: `admin off` により管理 API を無効化し、`trusted_proxies static 127.0.0.1/8 ::1 100.64.0.0/10` で Tailscale Funnel / ローカル以外からの `X-Forwarded-*` 偽装を防止。`X-Content-Type-Options` / `X-Frame-Options` / `Referrer-Policy` / `-Server` 付与と `encode zstd gzip` による Web クライアント高速化を実施。
- **コンテナ最小権限・公開鍵分離（[`deploy/docker-compose.jpn-server.yml`](deploy/docker-compose.jpn-server.yml)）**: 既定ポートを `127.0.0.1` に限定し、全コンテナへ `cap_drop: [ALL]`・`no-new-privileges:true`・メモリ／PID 上限を適用。`rustdesk-api` には `./data-pub` の公開鍵のみを読み取り専用マウントし、`hbbs` の秘密鍵を隔離しています。
- **クライアント安全ガード**: OIDC 外部ブラウザ起動時の `http`/`https` スキーム検証（`isSafeHttpUrl`）、ポーリング多重実行防止、`rustdesk-jpn.json` の BOM 除去と 64KB サイズ上限チェック、IME 制御時の自プロセス PID 確認を組み込んでいます。

---

### 方法B：独自ドメイン ＋ 国内 VPS で構築する（Caddy 自動 HTTPS 対応）
さくら VPS や ConoHa、AWS 東京リージョン等で独自ドメイン（例: `rd.your-domain.jp`）を使う場合も、同梱の **Caddy** が Let's Encrypt SSL 証明書を自動取得・自動更新します（Nginx 等の手動証明書設定は不要です）。

1. ドメインの A / AAAA レコードをサーバー IP に向け、ファイアウォールで `80/tcp`, `443/tcp`, `21115-21119/tcp`, `21116/udp` を開放します。
2. `deploy/.env` を作成して起動します：
   ```bash
   cp deploy/.env.example deploy/.env
   # PUBLIC_DOMAIN=rd.your-domain.jp
   # CADDY_SITE=rd.your-domain.jp
   # CADDY_HTTP_PORT=80
   # CADDY_TLS_PORT=443
   # GOOGLE_CLIENT_ID=... / GOOGLE_CLIENT_SECRET=...
   docker compose --env-file deploy/.env -f deploy/docker-compose.jpn-server.yml up -d
   ```

---

### クライアントへの設定反映（`rustdesk-jpn.json`）
生成された `rustdesk-jpn.json` を実行ファイル（`rustdesk.exe`）と同じフォルダ、または `%APPDATA%\RustDesk\config\` に配置すると、起動時に自動適用され、ユーザー側のサーバー設定作業がゼロになります（ひな形: [`rustdesk-jpn.example.json`](rustdesk-jpn.example.json)）。

```json
{
  "app_name": "RustDesk JPN",
  "id_server": "home-pc.tail12345.ts.net",
  "relay_server": "home-pc.tail12345.ts.net",
  "api_server": "https://home-pc.tail12345.ts.net",
  "key": "あなたのhbbs公開鍵(id_ed25519.pubの内容)",
  "lock_server": true,
  "use_websocket": true,
  "classic_ui": false
}
```

> [!TIP]
> - 自宅 PC（Tailscale Funnel / Cloudflare Tunnel）の場合は `"use_websocket": true`、VPS で UDP 21116 を直接開けている場合は `"use_websocket": false` にします。
> - GitHub Actions の `RustDesk-JPN Windows Slim Build` を手動実行（`Run workflow`）する際、フォームにこれらの値を入力すると **設定が最初から埋め込まれた単一 `.exe` ファイル** をビルドできます。

---

## 日本語キーボード（JIS 106/109）・IME 仕様

Windows 同士のリモートデスクトップで発生しやすい日本語入力トラブルを以下の仕組みで解消しています（実装: [`libs/base/src/jpn_ime.rs`](libs/base/src/jpn_ime.rs)、[`src/keyboard.rs`](src/keyboard.rs)）。

- **ローカル IME の自動一時停止（二重変換の防止）**  
  リモート画面にフォーカスが当たっている間、`imm32.dll`（`ImmAssociateContextEx`）により手元側 Windows の IME コンテキストを自動的に切り離します。入力したキーはすべて接続先 PC の日本語 IME に直接届くため、手元と接続先で二重にかな漢字変換される現象が起きません。リモート画面からフォーカスが外れると即座に元の IME 状態へ復帰します。
- **`半角/全角`・`カタカナ/ひらがな` のオートトグル正規化**  
  Windows の JIS ドライバ特有の `VK_OEM_AUTO (0xF3)` / `VK_OEM_ENLW (0xF4)` / `VK_OEM_COPY (0xF2)` の片側イベント欠落をタップイベント（Press + Release 対）へ正規化し、「2回押さないと切り替わらない」「キーが押しっぱなしになる」不具合を防ぎます。
- **JIS 固有スキャンコードの完全保持**  
  `変換 (0x79)`・`無変換 (0x7B)`・バックスラッシュ/アンダースコア `ろ (0x73)`・円記号 `¥ (0x7D)`、および `VK_PROCESSKEY (0xE5)` 経由の物理スキャンコードを欠落なく転送します。

---

## ビルドとテスト手順

### 1. 単体テストの実行（Windows / vcpkg 不要）
```powershell
# Rust コア（日本向け設定解決・JIS/IME キー正規化・キー定義検査）
cargo test -p base --lib
cargo test -p enigo --lib

# Flutter UI ロジック（Google OIDC プロバイダ選択・サポート共有テキスト整形・UI切替）
cd flutter
flutter pub get
flutter test test/jpn_simple_home_test.dart test/id_formatter_test.dart
```

### 2. GitHub Actions による Windows クライアントビルド ＆ Release 公開（推奨）
ローカルへの C++ コーデック環境構築なしで、GitHub Actions 上でパッケージビルドを実行できます。
- コア検証 ＆ Windows スリムビルド: [`.github/workflows/jpn-windows-build.yml`](.github/workflows/jpn-windows-build.yml)
- フル Flutter クライアントビルド: [`.github/workflows/flutter-build.yml`](.github/workflows/flutter-build.yml)
- **GitHub Releases への `.exe` 自動公開**: `v*-jpn*` 形式のタグをプッシュすると、`.exe` と `rustdesk-jpn.example.json` を添付した Release が自動作成されます。
  ```bash
  git tag v1.5.3-jpn.1
  git push origin v1.5.3-jpn.1
  ```

### 3. ローカル Windows 環境でのフルビルド
映像・音声コーデック（`libs/scrap`）をローカルでリンクする場合は、[vcpkg](https://github.com/microsoft/vcpkg) をセットアップした上でビルドします。

```powershell
git clone https://github.com/microsoft/vcpkg C:\vcpkg
C:\vcpkg\bootstrap-vcpkg.bat
C:\vcpkg\vcpkg.exe install libvpx:x64-windows-static libyuv:x64-windows-static opus:x64-windows-static aom:x64-windows-static

$env:VCPKG_ROOT = "C:\vcpkg"
python build.py --flutter --hwcodec
```

---

## MCP（AI エージェント連携：自宅サーバー運用・Wake-on-LAN）

Antigravity や Claude Desktop などの MCP クライアントから、自宅サーバーの状態確認・診断・バックアップ・Wake-on-LAN を実行できるローカル専用（`stdio`）のゼロ依存 Python MCP サーバーを同梱しています（[`deploy/mcp/rustdesk_jpn_mcp.py`](deploy/mcp/rustdesk_jpn_mcp.py)）。

| 提供ツール | 機能 | 安全設計 |
| :--- | :--- | :--- |
| `get_server_info` | 公開ドメイン・WebClient URL・鍵分離・OAuth 設定有無の確認 | `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` 等は絶対に返却しない |
| `check_server_health` | [`deploy/check-home-win11.ps1`](deploy/check-home-win11.ps1) によるヘルス＆セキュリティ診断 | `shell=False` 固定、読み取り専用診断 |
| `list_containers` | `rustdesk-jpn-*` コンテナの稼働一覧取得 | 固定引数 `docker ps` のみ実行 |
| `run_backup` | `deploy/data`（鍵）と `deploy/api-data`（DB）の ZIP 退避 | `.env` シークレットを含む `-IncludeEnv` はあえて付与しない |
| `send_wol` | 指定 MAC アドレスへの Wake-on-LAN マジックパケット送信 | MAC アドレス（16 進 12 桁）と IPv4 アドレスを厳格検証 |

### 登録例（[`deploy/mcp/mcp_config.example.json`](deploy/mcp/mcp_config.example.json)）
お使いの MCP 設定ファイル（例: `~/.gemini/config/mcp_config.json`）に以下を追記します（Python 3 のみで動作し、追加パッケージ不要です）：

```json
{
  "mcpServers": {
    "rustdesk-jpn-ops": {
      "command": "python",
      "args": ["e:/RustDeckJPN/deploy/mcp/rustdesk_jpn_mcp.py"]
    }
  }
}
```

---

## ディレクトリ構成（主要箇所）

- `src/` — Rust クライアント本体・セッション制御・キーボードフック（`src/keyboard.rs`）・日本語辞書（`src/lang/ja.rs`）
- `libs/base/src/jpn.rs` — 日本語版プリセット・設定ローダー（`rustdesk-jpn.json` BOM 除去・64KB 上限ガード・環境変数上書き）
- `libs/base/src/jpn_ime.rs` — JIS 106/109 特殊キー正規化 ＆ Windows `imm32` ローカル IME 自動抑制（自プロセス PID ガード付き）
- `flutter/lib/desktop/pages/jpn_simple_home_page.dart` / `jpn_simple_home_helpers.dart` — 2 モード UI・Google OAuth ログイン・WebClient QR コード・Wake-on-LAN・サーバー状態表示
- `flutter/lib/desktop/widgets/remote_toolbar.dart` — 接続中ツールバー（ワンクリック画面拡大プリセット・日本語画質メニュー・ローカル IME 自動オフ切替）
- `deploy/docker-compose.jpn-server.yml` / `deploy/Caddyfile` — 自宅 Windows 11 ＆ VPS 両対応サーバー構成（Tailscale Funnel + WebClient + Caddy セキュリティヘッダー/圧縮）
- `deploy/start-home-win11.ps1` / `install-autostart-win11.ps1` / `check-home-win11.ps1` / `backup-home-win11.ps1` — 自宅 Windows 11 向け起動・自動起動登録・診断・バックアップスクリプト
- `deploy/mcp/rustdesk_jpn_mcp.py` — 自宅サーバー運用・Wake-on-LAN 対応ローカル MCP サーバー（`stdio`）
- `HOME_WIN11_SETUP.html` / `HOME_WIN11_SETUP.txt` — 自宅 Windows 11 ゼロコスト構築＆ iPad Chrome 操作ガイド

---

## ライセンス

本プロジェクトはフォーク元である [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk) と同じく **[GNU Affero General Public License v3.0 (AGPL-3.0)](LICENCE)** の下で公開・提供されます。
