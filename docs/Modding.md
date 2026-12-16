# KnotEngine Mod作成ガイド

KnotEngineにはゲーム内のMod Editorがあります。外部のPythonツールは必要ありません。

## Mod Editorを開く

1. メインメニューから `Mod Editor` を選択する
2. 左右キーで対象Modを選択する
3. 上下キーで編集するファイルを選択する
4. Enterでテキスト編集を開始する

Modがまだない場合は、Mod EditorでEnterを押して名前を入力し、もう一度Enterを押すと新規Modを作成できます。既存Modがある場合はMod Editorで `M` を押すと同じ作成画面を開けます。フォルダ構成、`pack.json`、READMEは自動生成されます。

編集対象はLua、HScript、JSON、TXT、XML、シェーダーなどです。保存は `Ctrl+S`、戻るときも未保存内容を自動保存します。

Mod Editorのファイル操作は次のキーで行えます。

- `N`: テキストファイルを作成
- `M`: 新規Modを作成
- `F`: フォルダを作成
- `R`: 選択中のファイルを名前変更
- `Shift+R`: 選択中のファイルが入っているフォルダを名前変更
- `Delete`: 選択中のファイルを削除
- `Shift+Delete`: 選択中のファイルが入っているフォルダを再帰削除

ファイル作成では `scripts/main.lua` のように相対パスを入力でき、必要な親フォルダも自動作成されます。

## テストプレイ

Mod Editorで `F5` を押すと、現在選択中のModを有効化してメインメニューへ戻ります。そこからFreeplayまたはStoryを選択して、ゲーム内で変更を確認できます。

## Modのファイル配置

Modはベースゲームのファイルを上書きする形式です。

- `images/`: 画像・スプライト
- `songs/<song>/`: 楽曲データ・チャート
- `data/`: チャート、イベントなどのデータ
- `weeks/`: Week定義
- `scripts/`: LuaまたはHScript
- `stages/`: ステージデータ
- `sounds/`, `music/`, `videos/`, `shaders/`, `fonts/`: 各種素材

Modはゲーム内のModsメニューから有効化できます。`pack.json` の `runsGlobally` を `true` にするとグローバルModとして扱われます。

## スクリプト作成

Mod Editorで `scripts/` フォルダに移動し、既存のスクリプトを編集します。新規ファイル作成は、OSのファイル管理画面でModの `scripts/` フォルダに `.lua` または `.hx` ファイルを作成し、ゲーム内Mod Editorで開いて編集できます。

テンプレートと利用可能なフックは以下を参照してください。

- `docs/TemplateScript.lua`
- `docs/TemplateScript.hx`

毎フレーム呼ばれる `onUpdate` では、ファイル読み込みや大量の検索処理を避けてください。初期化は `onCreate`、イベント用素材の準備は `onEventPushed` で行うと軽く動作します。
