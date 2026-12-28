# ipphone 開発ガイド

## 作業開始時

1. `git status --short` と `git log -5 --oneline` で手元の変更と最新コミットを確認する。他の作業や未追跡ファイルを保持する。
2. [作業記録](docs/WORKLOG.md) の直近の項目、[未解決事項](docs/TODO.md)、[設計判断](docs/DECISIONS.md) の関連項目を読む。
3. 操作と設定は [README](README.md)、当初の要件は [初期仕様](initial_spec.md)、初期の決定と進捗は [開発計画](development_plan.md) §6–7 を参照する。計画と実装に差があればコードとテストで現状を確認する。

## 実装と検証

- SwiftUI の画面は `Sources/IPPhoneApp`、設定・保存・状態管理は `Sources/IPPhoneCore`、PJSIP／PJMEDIA の制御は `Sources/CPJSIPBridge` に置く。C の公開 API を変更したらヘッダーと Swift の呼び出し側も確認する。
- 設定の追加時は既存の保存データからの読み込みをテストする。パスワードは Keychain に分離し、ログの表示・コピーにも秘密情報を残さない。
- 動作変更には `Tests/IPPhoneCoreTests` の回帰テストを追加・更新する。実 Endpoint を使うテストは既存の直列実行を維持する。SIP は送受信内容、RTP は受信ソケットでの実パケットまで確認する。
- 生の会話・キャプチャ・認証情報・端末固有のパスを共有記録に入れない。Git に追加するファイルは個別に確認する。

Apple Silicon、macOS 27 以上、Xcode 27 系を前提とする。初回は Homebrew の依存を用意し、リポジトリ直下で実行する。

```sh
brew install pjproject opus
swift build
swift test
swift run IPPhoneApp
```

絞り込みは `swift test --filter SIPEndpointTests`。コード変更後は全件も実行する。通話試験には音声入出力とマイク許可が必要になる。配布関連の変更時は `scripts/package_app.sh` で .app、ZIP、dSYM を再生成し、署名・同梱物・起動を確認する。依存バージョンの注意は [TODO](docs/TODO.md) を参照。

## 作業終了時

- 機能変更、障害調査、再発防止に役立つ試行は WORKLOG に日付、結果、未検証範囲、判明していればコミットを追記する。推測と観測結果を分ける。
- 設計や互換動作を決めたら DECISIONS に理由と見送った案を残す。課題の発見・解消時は TODO を更新し、解消根拠は WORKLOG に残す。
- 操作や前提が変われば README、開発手順が変わればこのファイルを更新する。変化のない記録への定型追記は不要。
- `git diff --check` と `git status --short` で差分と新規ファイルを確認する。2台で共有できるよう、関連する記録を変更と一緒にレビュー対象にする。
