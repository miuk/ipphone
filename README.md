# IP Phone Test Client

macOS 27向けのSIPテストクライアントです。仕様と計画は
[`initial_spec.md`](initial_spec.md) および
[`development_plan.md`](development_plan.md) を参照してください。

## 開発環境

- Xcode 27.0
- Swift 6.4
- Apple Silicon
- PJSIP 2.17（Homebrewの`pjproject`）

```bash
brew install pjproject opus
swift test
swift run IPPhoneApp
```

PJSIPのリンク対象名は、`/opt/homebrew/opt/pjproject/lib` にある
`libpjsua-*.a` から自動取得します。Homebrewの更新でライブラリ名に含まれる
Darwinバージョンが変わっても、`Package.swift` の変更は不要です。
必要なアーカイブが見つからない場合は、パッケージの読み込み時にエラーを表示します。

デバッグ用の `.build/debug/IPPhoneApp` にもマイク利用理由を埋め込んでいます。
初回通話時に macOS のマイク許可を求められたら許可してください。

## 画面構成

サイドバーから次の4画面を切り替えます。

| 画面 | 表示・操作 |
| --- | --- |
| Phone | PJSIPバージョン、Endpoint状態、Local SIP IP、Server、Address of Record、Registration状態。Endpointの起動・停止、登録・登録解除。 |
| Calls | Call／Media状態、着番号入力、Call／Hang Up／Hold／Resume／Mute（ミュート中はUnmute）。着信時のAnswer／Reject。Mediaが有効な間のRTP統計とDTMFダイヤルパッド。 |
| Settings | SIP Server、Account、Media、TLSの設定とSave。入力検証結果と保存エラーの表示。 |
| Logs | アプリ内ログの閲覧、Copyによるクリップボードへのエクスポート、Clearによる消去。 |

画面を切り替えても入力した着番号、DTMF送信結果、通話状態は保持されます。
Callsの着番号入力欄の横にある **History** から、発信操作で使用した着番号・SIP URIを選べます。
履歴は新しい順に最大20件保存し、同じ入力を再利用すると先頭に移動します。
アプリを再起動しても保持され、**Clear History** で消去できます。履歴の選択だけでは発信しません。

## 基本操作

1. **Settings**でSIPサーバー、Transport、User ID、Password、Phone numberなどを入力し、**Save**で保存します。SIP domainが空欄の場合はサーバーホストを使用します。
2. **Phone**で**Start UDP/TCP/TLS endpoint**を押してEndpointを起動し、**Register**で登録します。Endpointが停止している場合、Registerでも自動的に起動します。
3. **Calls**で「Destination number or SIP URI」に着番号または完全な `sip:`／`sips:` URIを入力し、**Call**またはEnterで発信します。Callでも停止中のEndpointは自動的に起動します。
4. 着信時は**Calls**の**Answer**で応答、**Reject**で拒否します。発信中・通話中は**Hang Up**で切断します。通話処理中は着番号入力が無効になります。
5. Mediaが有効になると**Mute／Unmute**、RTP統計、DTMFダイヤルパッドを利用できます。DTMF方式は**Settings → Media → DTMF**で選択します。telephone-eventが相手側で利用できない場合はin-bandへ自動的にフォールバックし、送信結果を表示します。
6. **Phone**の**Unregister**で登録解除、**Stop**でEndpointを停止します。

通話中は**Calls**の「Media」に `opus/48000` または `PCMU/8000` の送受信状態を表示し、
「RTP」にTX／RX／Lostのパケット数とJitter（μs）を表示します。
無音中もTX件数が増えることを確認できます。Mediaに失敗が表示された場合は、
その内容と通話相手のSDP、および**Logs**を確認してください。

### 保留

**Calls → Hold** で保留し、**Resume** で解除します。**Settings → Hold** で
保留方法（既定は `sendonly`）と WAV ファイルを選択し、**Save** で保存できます。
**Use Default** で同梱の `menuette.wav` に戻ります。指定したファイルはパスで保存し、
保留開始時に読み込みます。読み込めない場合や変換後の PCM が 64 MiB 以上の場合は、
エラーを表示して通話を継続します。

- `sendonly` と `inactive` のどちらで保留しても、相手が `recvonly` を返せば保留音を繰り返し送信し、`inactive` を返せば RTP 送信を停止します。後者の offer に対する `recvonly` は規格外の相手向けの互換動作です。
- 相手からの `sendonly` には `recvonly`、`inactive` には `inactive` で応答します。相手が保留を解除すると `sendrecv` に戻ります。
- 保留中と交渉中はミュート操作と DTMF を無効にします。保留前のミュート設定は解除後も維持されます。
- 保留と解除は同一の RTP 宛先・コーデックでの方向変更を想定しています。

### コーデック設定

**Settings → Outgoing offer codecs** で Opus／PCMU を個別に有効化し、
両方を有効にした場合は **Preferred codec** で offer の優先順位を選択します。
**Incoming offer codecs** では着信時に使用できるコーデックを個別に選択します。
着信時は受信 offer の順番で、使用可能な最初のコーデックを選択します。
共通コーデックがない着信には SIP 488 を返します。発信・着信それぞれ1つ以上を有効にしてください。
初期値は両方有効・Opus優先です。既存の保存済みアカウント設定もそのまま読み込めます。
変更は次の通話から反映され、Endpoint の再起動は不要です。

telephone-event の RTP clock-rate は音声コーデックに合わせます。Opus の offer は
`telephone-event/48000`、PCMU の offer は `telephone-event/8000` を含み、
両方の音声コーデックを offer する場合は両方を含みます。answer には選択した音声
コーデックと同じ clock-rate の telephone-event のみを含みます。受信 offer に同じ
clock-rate がない場合は telephone-event を answer せず、in-band にフォールバックします。
発信時に受信した answer が `opus/48000/2` と `telephone-event/8000` を選択した場合は、
offer に含めた 8000 Hz の telephone-event を使用し、DTMF の duration と RTP timestamp も
8000 Hz に合わせて送信します。

Opus は48 kHz・monoで使用します（SDP の `opus/48000/2` は標準の表記）。
Homebrew の PJSIP が Opus 無効でビルドされているため、PJSIP 2.17 の公式ラッパー
`Sources/CPJSIPBridge/opus.c` を組み込み、Homebrew の libopus を静的リンクしています。

### ローカルIPの選択

複数のローカルIPがある場合は、**Settings → SIP Server → Local IP for SIP headers**で
使用するIPを選び、**Save**で保存してください。Via・Contactヘッダー、SDP、
RTPソケットに選択したIPを使用します。**Automatic**ではSIPサーバーへの経路で使うIPを
自動選択します。

IP一覧は**Refresh local IP addresses**で更新できます。利用できなくなった選択済みIPは
`unavailable`と表示し、起動時にエラーにします。IPv6リンクローカルアドレスは一覧から除外します。
TransportまたはローカルIPを起動中に変更するとPhone／Callsに再起動を促す表示が出ます。
**Phone**で**Stop**してからEndpointを再起動してください。

## ローカル配布用ビルド

```bash
scripts/package_app.sh
```

`.build/distribution`へApple Silicon向けの`IPPhone.app`、受け渡し用ZIP、
クラッシュ解析用dSYMを生成します。OpenSSLの実行時ライブラリと第三者
ライセンス、マイク利用目的を同梱します。Developer ID署名とAppleの公証は
行わず、ローカル実行に必要なアドホック署名だけを付与します。

## 実装済み機能

計画した全9マイルストーンを完了しています。

- Phone／Calls／Settings／Logsの画面分割と、画面切替時の着番号・通話状態の保持
- PJSIP EndpointとUDP／TCP／TLSトランスポートの初期化・停止
- SIP、アカウント、メディア、TLS設定と入力検証
- SIPヘッダ用ローカルIPの自動選択／インターフェース別選択（IPv4・IPv6）
- UserDefaultsおよびKeychainへの設定保存
- OSLogとアプリ内ログ表示
- UDPによるREGISTER、Digest認証、登録解除、自動更新
- UDPによる発着信、応答、拒否、CANCEL、BYE
- Opus（48 kHz、mono）／PCMU（8 kHz、mono）によるRTP音声の送受信とCore Audio入出力
- 発信コーデックの選択・優先順位指定、着信コーデックの選択と相手の優先順位に従う交渉
- 音声デバイス指定、マイクミュート、RTP送受信・損失・ジッター表示
- telephone-eventおよびin-band DTMF送信
- telephone-event非対応時のin-band自動フォールバックと通話中キーパッド
- UDP、TCP、TLSによるREGISTER・発着信経路
- TLS 1.2/1.3、サーバー証明書検証設定、`sip:`／`sips:`切替
- 認証情報を含まないSIP送受信要約ログとログエクスポート
- 秘密情報のマスキング、CANCEL競合を含むエラー・状態遷移テスト
- Apple Silicon向けローカル配布用`.app`、ZIP、dSYM生成
