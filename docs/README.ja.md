<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>いつもの Mac アプリや AI コーディングアシスタントが、デスクトップで育つドット絵のペットに。</strong></p>

<p align="center">
  <a href="../README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <strong>日本語</strong> · <a href="CHANGE.ja.md">変更履歴</a> · <a href="https://pawherd.xyz/">公式サイト</a> · <a href="https://github.com/shinnnn65/pawherd/releases/latest"><strong>Mac 版をダウンロード</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-333333" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-AppKit-F05138" alt="Swift / AppKit">
  <a href="../LICENSE"><img src="https://img.shields.io/badge/license-MIT-287A55" alt="MIT"></a>
  <a href="https://github.com/shinnnn65/pawherd/releases/latest"><img src="https://img.shields.io/github/v/release/shinnnn65/pawherd" alt="最新リリース"></a>
</p>

<p align="center">
  <img src="assets/pet-pinball.gif" width="820" alt="ペットピンボールのデモ。ペットがウィンドウで跳ね返り、動くトランポリンに着地します。"><br>
  <sub>ペットピンボール · サンプルウィンドウでのプレイ例 · <a href="assets/preview.png">デスクトップの静止画を見る</a></sub>
</p>

最初の仲間は 1 匹。対応アプリを使ったり、新しいコーディングセッションを始めたりすると、ほかのペットにも出会えます。小屋の上に「！」が出たら、クリックして新しい仲間に会いに行きましょう。

## デスクトップで遊ぶ

小屋を右クリックして「**おもちゃ箱**」を開きます。作業中のウィンドウも遊び場になります。

**ペットピンボール** · マウスでトランポリンを動かし、ウィンドウで跳ね返る仲間をキャッチ。「全員キープ」は 1 匹でも落ちたら終了。「最後の1匹」ではコンボをつなぐと仲間が復活します。

<details>
<summary><strong>パチンコ防衛</strong> · 仲間を飛ばしておやつを守ろう（デモを見る）</summary>

屋根のパチンコを引いて放し、おやつを 3 つ守りましょう。飛行中に Option キーを押しながらクリックすると空中特技が発動します。

<img src="assets/slingshot-defense.gif" width="820" alt="小屋の屋根から飛び出したペットがモンスターに命中し、小屋へ走って戻ります。">

</details>

<details>
<summary><strong>ウィンドウかくれんぼ</strong> · 窓の裏からのぞいているのは誰？（デモを見る）</summary>

制限時間は 20 秒。ウィンドウを動かすと、裏に隠れていた子が別の場所に逃げることも。

<img src="assets/window-hide-and-seek.gif" width="820" alt="窓の裏と草むらに隠れた 2 匹を順番にクリックして見つけます。">

</details>

<details>
<summary><strong>レーザーポインター</strong> · 赤い点を追いかける 2 匹（デモを見る）</summary>

赤い点を窓の縁に沿って動かすと、まっすぐ登る子もいれば、角を回って先回りする子もいます。

<img src="assets/laser-pointer.gif" width="820" alt="2 匹のペットがジャンプしながら、窓の下辺を移動する赤い点を追いかけます。">

</details>

ミニゲーム中に **?** を押すと、操作方法とルールを確認できます。「ゲーム」で戦績を振り返り、「実績」でゲームや出会い、成長にまつわる 40 枚のメダルを集めましょう。

## ペットとの暮らし

- **出会いと成長**。メモ、Chrome、Obsidian、Figma、WeChat、Claude、Codex、Cursor などに対応しています。使った日数に応じて仲間が育ち、レベルは下がりません。一部のコーディングアシスタントでは、ローカルのセッション数やトークン数を図鑑で確認できます。
- **ふれあい**。窓を登ったり、ぶら下がったり、ジャンプしたり、仲間の上に乗ったりします。頭をなでたり、別のディスプレイにドラッグしたりしてみましょう。表情は 12 種類。視線はカーソルや仲間を追いかけます。
- **小屋と天気**。「森のログハウス」と「冬のクリスマス」のどちらでも、昼と夜で光が変わります。デスクトップの天気をオンにすると、水たまりで遊んだり、落ち葉を追ったり、雪合戦をしたりします。

## ダウンロードとインストール

配布版の動作環境は **Apple シリコン搭載 Mac、macOS 13 Ventura 以降**です。1.3.2 以降の正式版は Developer ID で署名し、Apple の公証を受けています。

1. [最新のリリース](https://github.com/shinnnn65/pawherd/releases/latest)から **.dmg** をダウンロードし、開いて PawHerd を「アプリケーション」にドラッグします。
2. 起動後、メニューバーの肉球をクリックすると図鑑、おもちゃ箱、お出かけの操作ができます。右クリックするとペットスペース、アップデートの確認、設定を開けます。
3. 表示言語は macOS に合わせて選ばれます。「設定 → 言語」で日本語、英語、簡体字中国語を再起動なしで切り替えられます。

## パフォーマンスとプライバシー

Swift、AppKit、Metal を使用し、動作に応じて描画頻度を 4～60 Hz に調整します。待機中やウィンドウに隠れているときは描画を省略できます。

- テレメトリはありません。アプリの利用記録とペットの名簿は Mac 内に保存されます。対応するエージェントのディレクトリは読み取り専用で、件数や時刻などの統計情報を抽出します。会話の本文、コード、パス、鍵を保存したり送信したりしません。
- アップデートの確認は初期設定では手動です。「設定 → アップデート」で起動時と毎日の確認を個別に有効にできます。正式版はこのリポジトリのソースからビルドされます。

## ソースからのビルド

Swift 5.9 以降を含む Xcode Command Line Tools が必要です。

```bash
git clone https://github.com/shinnnn65/pawherd.git
cd pawherd
swift test
./scripts/build.sh
open dist/PawHerd.app
```

`./scripts/package-release.sh` を実行すると、インストーラー用の `.dmg` とアプリ内アップデート用の `.zip` を生成できます。設計方針、インタラクション仕様、成長ルール、リリース手順の詳細は [プロジェクトドキュメント](README.md) をご覧ください。

## インスピレーション・参考プロジェクト

- [obsidian-prism](https://github.com/RMvdesi/obsidian-prism) のピクセル仲間と情景表現から、マルチキャラクターのデスクトップ設計に着想を得ました。PawHerd のコード・シェーダー・ドット絵素材はすべて独自実装です。
- [claude-web](https://github.com/claudenoshujin/claude-web) からペットのスタッキング（積み重なり）の着想を得ました。
- [Tauri Updater](https://v2.tauri.app/plugin/updater/) と [Sparkle](https://sparkle-project.org/documentation/publishing/) を参考に、GitHub API 利用不可時の静的アップデートマニフェストを設計しました。
- Codex のカスタムペット制作ワークフローを参考に、Motion Lab のオフラインアニメーションプレビューとフレーム検証を導入しました。
- [agentpet](https://github.com/ntd4996/agentpet) から、ローカルのコーディング活動とペット育成を結びつけるアイデアの着想を得ました。
- [OpenPets](https://github.com/OpenPetsHQ/openpets) と [Clyde](https://github.com/QingJ01/Clyde) を、ローカルファースト設計とアプリ活動へのリアクション表現の参考にしました。
- しめじ（Shimeji）系デスクトップマスコットから画面・ウィンドウ端の登攀アクションを、『ポケットモンスター』シリーズから出会い・図鑑収集・育成の体験を着想しました。

## ライセンスとコントリビューション

PawHerd は [MIT License](../LICENSE) のもとで公開されており、リリースビルドはこのリポジトリから直接生成されます。記載されている各アプリ名およびブランドロゴの権利は各所有者に帰属します。

バグ報告やアイデアは [Issues](https://github.com/shinnnn65/pawherd/issues) へ、Pull Request も歓迎します。コントリビュート前に [AGENTS.md](../AGENTS.md) をご確認のうえ、`swift test` を実行してください。
