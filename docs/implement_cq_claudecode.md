# Implementation Plan: cq claudecode (cq cc)

`cq gemini` と同様に、Claude Code の履歴を閲覧・検索するための `cq claudecode`（短縮形: `cq cc`）を実装します。

## 概要

Claude Code の履歴データ（デフォルトは `~/.claude` 配下）を解析し、セッション一覧の表示、特定セッションの表示、およびセッションを跨いだ検索機能を提供します。

## 調査結果

### Claude Code のデータ構造

- **ベースディレクトリ**: `~/.claude`
- **セッションファイル**: `~/.claude/projects/<project-dir-name>/<session-id>.jsonl`
- **ファイル形式**: JSONL (JSON Lines)
- **各行の主なフィールド**:
  - `type`: メッセージの種類 (`user`, `assistant`, `permission-mode` など)
  - `message`: `role` と `content` を含むオブジェクト
  - `sessionId`: セッション ID (UUID)
  - `timestamp`: タイムスタンプ
  - `cwd`: 実行時のカレントディレクトリ（プロジェクトパスとして利用可能）

## 実装計画

### 1. `Cq::Claudecode::Session` クラスの実装

- `lib/cq/claudecode/session.rb`
- JSONL ファイルを読み込み、メッセージのリストを保持する。
- `to_markdown` メソッドを実装し、Gemini 版と同様のフォーマットで出力する。
- `match?` および `matching_lines` メソッドを検索用に実装する。
- `last_updated`, `start_time`, `project_path`, `title` などのプロパティを公開する。
  - `title` は最初のユーザー入力から抽出する。

### 2. `Cq::Claudecode::HistoryScanner` クラスの実装

- `lib/cq/claudecode/history_scanner.rb`
- `~/.claude/projects/**/*.jsonl` をスキャンして `Session` オブジェクトのリストを作成する。
- セッション ID による検索機能を提供する。

### 3. `Cq::Cli` の拡張

- `lib/cq/cli.rb`
- サブコマンド `claudecode` と `cc` を追加する。
- `handle_claudecode` メソッドを実装し、`gemini` と同様の `list`, `show`, `grep` アクションをサポートする。

### 4. テストの追加

- `test/cq/claudecode/session_test.rb`
- `test/cq/claudecode/history_scanner_test.rb`

## 作業手順

1. `lib/cq/claudecode/` ディレクトリの作成。
2. `Session` クラスの実装。
3. `HistoryScanner` クラスの実装。
4. `Cli` クラスへの統合。
5. 動作確認とテストの追加。

## 考慮事項

- Claude Code の JSONL 形式は Gemini の JSON 形式とは異なるため、パーサーを適切に実装する必要がある。
- メッセージタイプ（`user`, `assistant` 以外に `permission-mode`, `file-history-snapshot` など）の適切なフィルタリングまたは表示方法の検討。
- `~/.claude/history.jsonl` を利用してスキャンを効率化できるか検討する（現在は `projects/**/*.jsonl` を優先）。
