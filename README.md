# pkl

プロセスを検索してkillするインタラクティブなCUIツール。

psコマンドでPIDを調べてkillする手間を省きます。

## インストール

```bash
git clone https://github.com/snicmakino/pkl.git
cd pkl
zig build
```

`zig-out/bin/pkl` にバイナリが生成されるので、PATHの通った場所にコピーしてください。

```bash
cp zig-out/bin/pkl ~/.local/bin/
```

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

## テスト

```bash
zig build test
```

## 必要環境

- Zig 0.16.0-dev.3061 以降（`build.zig.zon` の `minimum_zig_version` で管理）
- Linux

## ライセンス

MIT
