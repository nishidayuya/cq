# 第1回実装計画: `cq gemini` コマンド

Gemini CLIの会話履歴をプロジェクト横断で管理するための `cq gemini` (短縮形: `cq g`) サブコマンドを実装します。

## 1. 調査結果まとめ

### 1.1 履歴データの構造
- **保存場所**: `~/.gemini/tmp/<project_id>/chats/session-<datetime>-<uuid_fragment>.json`
- **JSON構造**:
  - `sessionId`: フルUUID
  - `startTime`: 会話開始日時 (ISO8601)
  - `lastUpdated`: 最終更新日時 (ISO8601)
  - `messages`: 会話メッセージの配列
  - `projectHash`: プロジェクトの識別ハッシュ
- **プロジェクトパス**: `~/.gemini/projects.json` を用いて、ディレクトリ名（プロジェクト名またはハッシュ）から元の絶対パスを特定する。
- **タイトル**: 最初のメッセージ（`type: "user"` または最初のエントリ）の内容の冒頭。

### 1.2 関連ファイル
- `~/.gemini/projects.json`: プロジェクトパスとプロジェクト名の対応表。

## 2. 実装方針

### 2.1 アーキテクチャ
- `Cq::Gemini::HistoryScanner`: 全プロジェクトの履歴をスキャンし、情報を取得するクラス。
- `Cq::Gemini::Session`: 個別のセッション情報を保持・表示するクラス。
- `Cq::Cli`: コマンドライン引数の解析と各クラスへの委譲。引数解析には `optparse` を使用する。

### 2.2 実装するコマンド

#### `cq gemini list` (短縮形: `ls`)
- 全ての `~/.gemini/tmp/*/chats/*.json` を走査。
- `lastUpdated` の降順でソート（`-f` オプション指定時はソートせずに表示）。
- `-l` オプションがない場合は UUID のみを表示。
- `-l` オプションがある場合は、以下の情報を表形式で表示：
  - UUID
  - 最終更新日時
  - 開始日時
  - プロジェクトパス
  - タイトル（最初のメッセージの冒頭30文字程度）

#### `cq gemini show UUID`
- 指定された UUID を持つ JSON ファイルを探して表示。
- **Markdown形式**で出力し、閲覧や文書への貼り付けを容易にする。
- デフォルトでは、ModelがUserに伝えた内容（`content`）のみを表示し、`Thought`, `Tool Call`, `Tool Response` は非表示とする。
- `-v` オプションが指定された場合は、詳細（Thought / Tool Call / Tool Response）を含むすべての情報を構造的に表示する。

##### デフォルト出力例:
```markdown
# Session: 1451101d-1885-42e0-86e1-101ea31f5d17
- **Project Path:** /workspaces/cq
- **Date:** 2026-04-18 08:21:45 +0000

---

### User
Gemini CLIの会話履歴を扱うコマンドcqを作りたいです．...

### Model
Gemini CLIの会話履歴を管理する`cq`コマンドの実装計画を策定します。...

### Model
履歴の場所を確認しました。...
```

##### `-v` 指定時の出力例:
```markdown
# Session: 1451101d-1885-42e0-86e1-101ea31f5d17
- **Project Path:** /workspaces/cq
- **Date:** 2026-04-18 08:21:45 +0000

---

### User
Gemini CLIの会話履歴を扱うコマンドcqを作りたいです．...

### Model
> **Thought:** 履歴保存場所と現在のプロジェクト構造を確認し、実装計画を立てる必要がある。

Gemini CLIの会話履歴を管理する`cq`コマンドの実装計画を策定します。...

#### 🛠 Tool Call: `run_shell_command`
```bash
ls -R ~/.gemini
```

#### 📥 Tool Response
```text
/home/vscode/.gemini:
GEMINI.md             history           settings.json       state.json
...
```

### Model
履歴の場所を確認しました。...
```

#### `cq gemini grep PHRASE`
- 全てのセッションのメッセージ内容を検索。
- 一致した行を `UUID: 内容` の形式で表示。
- `-l` オプションがある場合は、一致した行を含むセッションの UUID のみをユニークに表示。

## 3. 実装ステップ

### Step 1: 基礎クラスの実装
- `~/.gemini` ディレクトリの場所を特定。
- 履歴ファイルを列挙し、JSONをパースする基本機能を実装。

### Step 2: `list` / `ls` コマンドの実装
- `lastUpdated` でのソート。
- 出力フォーマット（通常 / 詳細）の実装。

### Step 3: `show` コマンドの実装
- UUID による検索。
- メッセージ一覧の整形表示。

### Step 4: `grep` コマンドの実装
- 全メッセージを対象とした正規表現検索。
- 検索結果の表示フォーマット。

## 4. 考慮事項
- **パフォーマンス**: 履歴ファイルが大量にある場合、全ファイルをパースすると重くなる可能性がある。必要に応じてキャッシュや、ファイル更新日時による絞り込みを検討する。
- **UUIDの曖昧さ**: UUIDの一部（前方一致など）でも指定できるようにすると便利かもしれない（今回はまずフルUUIDまたは十分な長さで実装）。
- **依存関係**: `json` ライブラリは標準添付のものを使用する。
