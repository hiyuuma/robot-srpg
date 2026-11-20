# Phase 5 戦闘演出 完了報告（Cursor / Composer 2.5）

実施日: 2026-11-20  
対象: docs/TICKETS_B.md B2-1〜B2-5

## テスト・起動確認

| 項目 | 状態 | 備考 |
|------|------|------|
| エンジンテスト 460 PASS | **PASS** | `cd game && godot --headless --path . --script tests/run_tests.gd` |
| メインシーン起動 | **PASS** | `godot --headless --path game --quit-after 3`（スクリプトエラーなし） |
| 戦闘演出スクリーンショット | **取得** | `reports/phase5/shot_combat_presentation.png`（`tools/capture_combat.gd` + Xvfb） |

## チケット別実装

### B2-1 戦闘演出シーン

- `game/ui/combat_presentation.gd`: 横視点フルスクリーン `CanvasLayer`。左攻撃側・右防御側。地形 ID から `MapColors` による簡易背景。
- 全身 SD は `res://assets/sd/<unit_id>.png` を優先表示。未配置時は `gate1/icons` の頭部アイコン＋簡易体（ColorRect）＋機体名ラベル。
- `game/assets/sd/.gitkeep` で配置先を明示。

### B2-2 モーション

- Tween 駆動: 画面端からスライドイン、格闘ダッシュ＋被弾フラッシュ／ノックバック、射撃は `Line2D` 弾道、回避時 `MISS` 浮遊テキスト。
- 反撃は `CombatSequence.build_steps` が `resolve_attack` の `counter` を第2ステップに展開。
- 撃破時は爆発（拡大 ColorRect）＋フェード。HP バーは `ProgressBar` で開始値→結果値を補間。

### B2-3 必殺技カットイン

- 武装 `morale >= 105` のときのみ 0.8s 帯＋武装名。パイロット立ち絵は `p_tetta` 時 `PILOT_TETTA_v2.png`、他は頭部アイコン。

### B2-4 テンポ制御

- `game/ui/combat_presentation_settings.gd`: 演出 OFF（Esc）、速度 2 倍（F）、Enter／クリックでスキップ（Tween 中断してマップへ）。
- 1 攻撃ステップは尺をテンポ倍率で調整（目安 2〜3 秒／単発）。

### B2-5 統合

- `main.gd`: 予測確定後 `Combat.resolve_attack` → `CombatSequence` → 演出再生 → `_post_combat_cleanup`（従来のマップ反映・イベント排出）。敵フェイズも `await _run_combat_exchange`。
- 演出 OFF 時は従来どおり結果メッセージのみ。
- `game/tools/capture_combat.gd` で受理用キャプチャ。

## 設計上の判断

- 数値正本はエンジン `Combat.resolve_attack` のみ。演出は結果辞書の再生で再計算しない。
- 新規 UI 用 `class_name` は Godot ヘッドレス初回読込で未登録になる場合があるため、`main.gd` / `combat_presentation.gd` は `preload` で相互参照。
- `CombatPresentation` を `main.tscn` の子 `CanvasLayer` として常駐。

## スクリーンショット

![戦闘演出（プレースホルダ機体）](shot_combat_presentation.png)

## 残件

1. **全身 SD PNG** は `game/assets/sd/` に未配置（並行制作）。配置後は自動で差し替わる。
2. **必殺カットイン立ち絵** は鉄太のみ実ファイルあり。他パイロットはアイコンフォールバック。
3. **カットイン専用スクショ** は本セッションでは未取得（一般攻撃フレームのみキャプチャ）。
4. **演出 OFF 設定の永続化**（セーブ／設定画面）はスコープ外。セッション中の Esc のみ。

## Git

本セッションでチケット単位コミットを実施（`git -c user.name=cursor -c user.email=cursor@local`）。

## 修正ラウンド（2026-11-20）

- **防御スロットの機体名ラベル**: 右向き表示用に `scale.x = -1` している防御側スロットでは、子の `Placeholder` ラベルにも `scale.x = -1` を付与し、SD・頭部アイコンだけを鏡像のまま文字は正向きで読めるようにした（`combat_presentation.gd` の `_make_unit_slot`）。
- **キャプチャタイミング**: `capture_combat.gd` で演出 `visible` になったフレームから 40 フレーム後に `shot_combat_presentation.png` を保存するよう変更（入場スライド途中のフレームを撮影）。
- **再検証**: エンジンテスト **460 PASS**。スクショを `xvfb-run` + OpenGL3 で再取得。