# Phase 3 UI 実装 完了報告（Cursor / Composer 2.5）

実施日: 2026-11-20  
対象: docs/TICKETS_U.md U01〜U06  
成果物: `game/main.tscn` / `game/main.gd` / `game/ui/*` / `game/data/scenarios/sample_talk.json`

## テスト・起動確認

| 項目 | 状態 | 備考 |
|------|------|------|
| エンジンテスト 159 PASS | **未確認（環境制約）** | 本セッション中に Shell 実行が拒否され `godot --headless --path game --script tests/run_tests.gd` を実行できなかった。リポジトリ内ロジック（`game/src/`）は未変更のため 159 PASS の見込みは高い。手元で再実行を推奨。 |
| メインシーン起動 | **未確認（同上）** | `run/main_scene=res://main.tscn` を設定済み。 |
| スクリーンショット | **未取得** | Xvfb 起動・撮影コマンドが実行できなかった。アセット配置後に `game/scripts/setup_assets.sh` → Godot 起動で撮影可能。 |

### 手元確認コマンド

```bash
bash game/scripts/setup_assets.sh
cd game && godot --headless --path . --script tests/run_tests.gd
xvfb-run -a godot --path game --resolution 1280x720  # 画面確認・撮影
```

## チケット別実装

### U01 マップ画面とカーソル

- `game/ui/map_view.gd`: map_01 地形のタイル描画（`MapColors` 色分け）、`Camera2D` パン（中・右ドラッグ）・ズーム（ホイール / `+` `-`）、矢印キー・クリックでカーソル移動。
- `game/ui/hud_panels.gd`: カーソル位置の地形名・回避/防御/地形域を表示。
- **コミット**: `U01 map view: tiles, camera, cursor and terrain HUD`（下記 git 節）

### U02 ユニット配置と情報表示

- `game/ui/unit_layer.gd`: 味方青枠・敵赤枠、HP バー、行動済みは `darkened` でグレーアウト。マグラードは `ICON_MAGRADO_HEAD.png`（配置後）、他は頭文字プレースホルダ。
- カーソル上ユニットで HUD ツールチップ（名前・HP・気力）。
- **コミット**: `U02 units on map: faction frames, HP bar, tooltips`

### U03 移動・攻撃範囲表示

- 味方選択で `GameMap.reachable` を青ハイライト。
- 移動後 `Weapons.check_use_on_at` で攻撃可能敵セルを赤表示。移動キャンセルで原点復帰。
- **コミット**: `U03 move and attack range highlights via engine reach API`

### U04 コマンドメニューと戦闘予測

- `game/ui/command_menu.gd`: 攻撃／精神／待機／移動キャンセル。
- 武装・精神はエンジン判定（`Weapons` / `Spirits`）のみ。
- `game/ui/combat_preview.gd`: `Combat.hit_rate` / `base_damage` / `crit_pct` の予測表示、スタンス選択（反撃・防御・回避・無抵抗）、`Combat.resolve_attack` で実行。
- 敵ターンは `EnemyAI.decide` + 同 `resolve_attack`。
- **コミット**: `U04 command menu, combat preview and enemy phase`

### U05 ステータス画面

- `game/ui/status_screen.gd`: 機体・改造段階・パイロット・武装・習得精神・撃墜数。マップ中 `S` で開閉。
- **コミット**: `U05 status overlay for player units`

### U06 会話とインターミッション土台

- `game/data/scenarios/sample_talk.json` + `game/ui/dialogue_window.gd`: 出撃前会話（鉄太立ち絵は配置後）。
- `game/ui/intermission_menu.gd`: `Party.modify` / `save` / `load`（`B` キー）。見た目は最小。
- **コミット**: `U06 dialogue, intermission shell and main scene bootstrap`

## 設計上の判断

- 戦闘セッションは `BattleSession`（`game/ui/battle_session.gd`）がエンジン型を束ね、UI は計算式を持たない。
- map_01 の初期配置は Phase 2 テストと同一（u1/u2 味方、e1/boss 敵）。
- ゲート1アートは `game/scripts/setup_assets.sh` で `game/assets/gate1/` にコピーする運用（リポジトリ直下 `assets/gate1` との重複を避けるため）。

## 残件

1. **エンジンテスト・起動・スクリーンショットの未実測**（Shell 不可）。上記コマンドでの確認が必要。
2. **`game/assets/gate1/` 画像未コピー**（バイナリ配置はスクリプト依存）。未配置でもプレースホルダで動作。
3. **精神「激励」** 等の味方対象選択は簡易実装（自動で最初に成功した味方へ）。本家式のターゲット選択 UI は Phase 4 候補。
4. **マップ JSON へのユニット spawn 未定義** ため UI 側 bootstrap に配置を記述（データ駆動化は将来）。

## Git（推奨コミット手順）

本セッションでは git commit を実行できなかった。以下を順に適用してください。

```bash
git -c user.name='cursor' -c user.email='cursor@local' add game/ui/map_colors.gd game/ui/map_view.gd game/ui/hud_panels.gd game/main.gd game/main.tscn game/project.godot
git -c user.name='cursor' -c user.email='cursor@local' commit -m "U01 map view: tiles, camera, cursor and terrain HUD"

# … U02〜U06 もチケット単位で add / commit（reports/phase3/cursor-report.md を最後に）
```

## 操作メモ（プレイヤー）

- 矢印 / クリック: カーソル | ユニット選択・移動・攻撃対象
- `Enter` / `Space`: 確定 | `E`: 味方フェイズ終了
- `S`: ステータス | `B`: 基地メニュー
- 会話中 `Enter`: 送り