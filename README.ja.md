# PaneGrid

[English](README.md)

PaneGridは、macOS向けの軽量なオープンソース・ウィンドウスナップツールです。**Shift**を押しながらウィンドウをドラッグし、作成したゾーンへ配置できます。

![カスタムゾーンへウィンドウを配置するPaneGrid](LP/images/ja-slide1.png)

## 主な機能

- 他アプリのウィンドウをShift＋ドラッグでスナップ
- 5種類の初期レイアウトテンプレート
- ゾーンの分割、複製、削除、調整ができるZone Editor
- レイアウト編集中のUndo／Redo
- Shiftに加えてControlまたはOptionでも起動可能
- ゾーン余白、オーバーレイアニメーション、番号表示の調整
- メニューバー操作とログイン時起動
- ポインターがある画面を基準にしたマルチディスプレイ対応

## 動作要件

- macOS 13 Ventura以降
- アクセシビリティ権限

PaneGridは、ドラッグ中のウィンドウを見つけて移動・リサイズするためだけにアクセシビリティ権限を使用します。管理者権限は不要です。

## インストール

[GitHub Releases](https://github.com/Unleash26/PaneGrid/releases/latest)から最新ZIPをダウンロードし、展開した`PaneGrid.app`を`/Applications`へ移動してください。

GitHub ReleaseのバイナリはDeveloper IDで署名し、Appleのnotarization（公証）を通しています。PaneGridをアプリケーションフォルダへ移動して通常どおり開き、案内に従ってアクセシビリティ権限を許可してください。

初回起動後：

1. アプリケーションフォルダからPaneGridを開きます。
2. **システム設定 → プライバシーとセキュリティ → アクセシビリティ**でPaneGridを許可します。
3. メニューバーからレイアウトを選択します。
4. **Shift**を押しながらウィンドウをドラッグし、ハイライトされたゾーン上で離します。

## ソースからビルド

Xcode、Xcode Command Line Tools、[XcodeGen](https://github.com/yonaskolb/XcodeGen)が必要です。

```bash
brew install xcodegen
git clone https://github.com/Unleash26/PaneGrid.git
cd PaneGrid
./install_local.sh
```

インストーラーはXcodeプロジェクトを生成し、非Sandboxのローカルビルドを`/Applications/PaneGrid.app`へ配置して起動します。Appleの署名IDがない環境ではad-hoc署名になるため、再ビルド後にアクセシビリティ権限の再許可を求められる場合があります。

開発時：

```bash
xcodegen generate
open PaneGrid.xcodeproj
```

`PaneGrid-LocalDev`スキームを使用してください。アプリ本体はmacOS 13以降に対応し、現在のXCTestターゲットはXcode 26環境でmacOS 14以降を必要とします。

## プライバシー

PaneGridには、解析SDK、広告SDK、アカウント機能、ネットワーク通信機能はありません。キー入力やウィンドウ内容も記録しません。レイアウトと設定は`UserDefaults`へローカル保存されます。

グローバルイベント監視はlisten-onlyです。スナップに必要なマウス・修飾キーイベントを観測しますが、入力の変更や抑止は行いません。

## Mac App Storeで公開していない理由

PaneGridは、他アプリのウィンドウを移動・リサイズするためmacOSのAccessibility APIを使用します。中核機能には非Sandboxビルドが必要ですが、Mac App StoreではApp Sandboxが必須です。そのためGitHubを主な配布経路としています。

## 互換性について

PaneGridの旧名称はSnapZoneです。名称変更前の保存レイアウトとアクセシビリティ権限を引き継げるよう、バンドルIDは`com.unleash.snapzone`を維持しています。

## コントリビューション

IssueとPull Requestを歓迎します。変更内容を絞り、ユーザーへの影響を説明し、提出前にテストを実行してください。

```bash
xcodebuild -project PaneGrid.xcodeproj \
  -scheme PaneGrid-LocalDev \
  -destination 'platform=macOS' \
  test
```

脆弱性の疑いは公開Issueではなく、[SECURITY.md](SECURITY.md)の手順から報告してください。

## ライセンス

PaneGridは[MIT License](LICENSE)で公開します。
