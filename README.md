# pkl

プロセスを検索してkillするインタラクティブなCUIツール。

psコマンドでPIDを調べてkillする手間を省きます。

## 使い方

```bash
# 全プロセスを表示
pkl

# キーワードでフィルタ
pkl java
```

### 操作

- `↑` / `↓` — カーソル移動
- `Enter` — プロセスを選択（確認後にkill）
- `q` — 終了

## ビルド

```bash
zig build
```

実行ファイルは `zig-out/bin/pkl` に生成されます。

## テスト

```bash
zig build test
```

## 必要環境

- Zig 0.16.0-dev 以降
- Linux

## ライセンス

MIT
