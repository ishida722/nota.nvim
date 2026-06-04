# nota 仕様書

## 概要

コードベースを読みながら任意のファイル・行にコメントを付け、それを集約してLLMに渡すためのNeovimプラグイン。  
Lua完結、外部依存なし。

---

## ディレクトリ構成

```
{git_root}/
  .local/                  # デフォルト。設定で変更可能
    {commit_hash}.yaml     # コメントファイル（コミット単位）
  .gitignore               # .local/ を自動追加
```

### 設定ファイル

`{git_root}/.nota.toml`（オプション）

```toml
dir = ".local"         # コメント保存ディレクトリ名（デフォルト: .local）
context_lines = 3      # プロンプト生成時の前後行数（デフォルト: 3）
```

---

## コメントファイル形式

```yaml
# .local/abc1234.yaml
commit: abc1234
created_at: "2026-06-04T12:00:00+09:00"
comments:
  - id: 1
    file: src/utils.py
    line: 42
    comment: "async化してエラーハンドリングも追加して"
    created_at: "2026-06-04T12:01:00+09:00"
  - id: 2
    file: docs/api.md
    line: 10
    comment: "OpenAPI 3.1形式に書き直して"
    created_at: "2026-06-04T12:03:00+09:00"
```

- `commit`: `git rev-parse --short HEAD` で取得
- `file`: git rootからの相対パス
- `line`: 1-indexed
- `id`: ファイル内で連番（削除時の特定に使用）

---

## Neovimプラグイン

### コマンド

| コマンド | 説明 |
|---|---|
| `:Nota {text}` | カーソル行にコメントを追加 |
| `:NotaEdit` | カーソル行に既存コメントがあれば編集 |
| `:NotaDelete` | カーソル行のコメントを削除 |
| `:NotaList` | 現在のコミットの全コメントをquickfix listに表示 |
| `:NotaSubmit` | プロンプトを生成してクリップボードにコピー |

### 表示

- コメントが付いている行はsigncolumnにマーカー表示（例: `▶`）
- カーソルを置くとvirtual textでコメント内容をインライン表示

### quickfix list の形式

```
src/utils.py|42| async化してエラーハンドリングも追加して
docs/api.md|10|  OpenAPI 3.1形式に書き直して
```

Enterで該当ファイル・行にジャンプ。

---

## プロンプト生成フォーマット

`:NotaSubmit` で生成される出力。クリップボードにコピーされる。

````markdown
以下のファイルを修正してください。

---

## src/utils.py（L42）

```python
# L40
def fetch_data(url):
    response = requests.get(url)  # L41
    return response.json()        # L42 ← ここ
```

**指示**: async化してエラーハンドリングも追加して

---

## docs/api.md（L10）

```markdown
## エンドポイント          <!-- L8 -->
                           <!-- L9 -->
GET /users                 <!-- L10 → ここ -->
```

**指示**: OpenAPI 3.1形式に書き直して
````

- 該当行の前後 `context_lines`（デフォルト3）行をコンテキストとして含める
- コードブロックの言語はファイル拡張子から自動判定

---

## 初期化フロー

1. git rootを検出（`git rev-parse --show-toplevel`）
2. `.local/` ディレクトリを作成
3. `.gitignore` に `.local/` を追記（既に存在する場合はスキップ）
4. `.nota.toml` が存在すれば読み込み

---

## 実装スタック

| レイヤー | 技術 |
|---|---|
| Neovimプラグイン | Lua |
| YAML読み書き | `tinyyaml`（pure Lua、vendoring） |
| TOML読み込み | `toml.lua`（pure Lua、vendoring） |
| git操作 | `vim.fn.system()` でgitコマンド呼び出し |
| クリップボード | `vim.fn.setreg("+", ...)` |

### リポジトリ構成

```
nota.nvim/
  lua/
    nota/
      init.lua           # setup()、コマンド登録
      comment.lua        # YAML読み書き（コメントのCRUD）
      quickfix.lua       # quickfix list操作
      prompt.lua         # プロンプト生成
      git.lua            # git root取得、コミットハッシュ取得
      config.lua         # .nota.toml読み込み、デフォルト設定
      vendor/
        tinyyaml.lua     # vendoring
        toml.lua         # vendoring
  plugin/
    nota.lua             # プラグインエントリ（コマンド定義）
  README.md
```

### インストール（lazy.nvim）

```lua
{
  "username/nota.nvim",
  config = function()
    require("nota").setup({
      dir = ".local",       -- オプション
      context_lines = 3,    -- オプション
    })
  end
}
```

---

## 今後の拡張候補

- コメントにタグを付ける（例: `tags: [refactor, urgent]`）
- Claude Code向けTODO形式（`CLAUDE.md`）へのエクスポート
- 複数コミットにまたがるコメントのマージ
- LSPのdiagnostics APIを使った表示（signcolumnの代替）
