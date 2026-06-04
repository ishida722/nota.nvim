# nota.nvim

コードベースを読みながら任意のファイル・行にコメントを付け、それを集約して LLM に渡すための Neovim プラグイン。Lua 完結・外部依存なし。

## インストール

`lazy.nvim`:

```lua
{
  "ishida722/nota.nvim",
  config = function()
    require("nota").setup({
      -- dir = ".local",       -- コメント保存ディレクトリ名（デフォルト: .local）
      -- context_lines = 3,    -- プロンプト生成時の前後行数（デフォルト: 3）
    })
  end,
}
```

## コマンド

| コマンド | 説明 |
|---|---|
| `:Nota {text}` | カーソル行にコメントを追加（既存があれば上書き） |
| `:NotaEdit` | カーソル行のコメントを編集 |
| `:NotaDelete` | カーソル行のコメントを削除 |
| `:NotaList` | 現在のコミットの全コメントを quickfix list に表示 |
| `:NotaSubmit` | プロンプトを生成してクリップボードにコピー |

## 表示

- コメントが付いている行は signcolumn にマーカー（`▶`）を表示。
- カーソルがその行に乗ると、virtual text でコメント内容をインライン表示。

## 保存先

```
{git_root}/
  .local/                  # 設定で変更可
    {commit_hash}.yaml     # コミット単位のコメントファイル
  .gitignore               # .local/ を自動追加
```

`{commit_hash}` は `git rev-parse --short HEAD` の出力。

### 設定ファイル

`{git_root}/.nota.toml`（任意）:

```toml
dir = ".local"
context_lines = 3
```

優先順位は `setup()` の引数 > `.nota.toml` > デフォルト。

## コメントファイル形式

```yaml
commit: abc1234
created_at: "2026-06-04T12:00:00+09:00"
comments:
  - id: 1
    file: src/utils.py
    line: 42
    comment: "async化してエラーハンドリングも追加して"
    created_at: "2026-06-04T12:01:00+09:00"
```

## プロンプト生成

`:NotaSubmit` でクリップボードに以下のような Markdown が入る:

````markdown
以下のファイルを修正してください。

---

## src/utils.py（L42）

```python
def fetch_data(url):  # L40
    response = requests.get(url)  # L41
    return response.json()  # L42 ← ここ
```

**指示**: async化してエラーハンドリングも追加して
````

- 該当行の前後 `context_lines` 行をコンテキストとして含める。
- コードブロックの言語はファイル拡張子から自動判定。

## ディレクトリ構成

```
nota.nvim/
  lua/nota/
    init.lua           -- setup()、コマンド本体、表示
    comment.lua        -- YAML 読み書き、コメント CRUD
    quickfix.lua       -- quickfix list 操作
    prompt.lua         -- プロンプト生成
    git.lua            -- git root / コミットハッシュ取得
    config.lua         -- .nota.toml 読み込み、デフォルト設定
    vendor/
      tinyyaml.lua     -- 最小 YAML 実装
      toml.lua         -- 最小 TOML 実装
  plugin/nota.lua      -- コマンド定義
```
