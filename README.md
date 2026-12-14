# aoto-hk

Windows のキーボード割り当てとマウスジェスチャーをまとめたパッケージ（AutoHotkey v2）。

- 無変換・変換キーを使った IME 切り替えと、vim 風のカーソル移動
- マウスジェスチャー（現在は従来の MouseGestureL。自作エンジンへ置き換え予定）
- PC ごとの設定をプロファイルで切り替え
- 管理者権限なしで導入できる

## 導入

```powershell
git clone https://github.com/Nibashin/aoto-hk.git
cd aoto-hk
powershell -NoProfile -ExecutionPolicy Bypass -File setup\install.ps1 -ProfileName home
```

`-ProfileName` は `home`（自宅 PC）か `work`（貸与 PC）。

## 使い方

トレイアイコンのメニューから操作する。

| メニュー | 内容 |
|---|---|
| プロファイル | 自宅用／貸与 PC 用の切り替え |
| 再読込 | 設定を読み直す |
| 一時停止／再開 | すべての割り当てを止める。`Ctrl+Alt+F12` でも同じ |
| 更新を取り込む | GitHub の最新版を検証してから取り込む |
| 状態チェック | 正しく導入されているか確認する |

## 文書

- [docs/spec.md](docs/spec.md) … 仕様
- [AGENTS.md](AGENTS.md) … AI エージェント向けの導入・変更手順
