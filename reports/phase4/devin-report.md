# Phase 4 データ／フロー実装 完了報告（Devin / SWE-2 medium）

実施日: 2026-11-20 / 対象: docs/TICKETS_C.md C01〜C04
テスト実行: `cd game && godot --headless --path . --script tests/run_tests.gd`
結果: **460 PASS / 0 FAIL**（ベースライン 159 → +301、既存テスト破壊なし）
起動確認: `godot --headless --path . --quit-after 10` でメインシーンをエラーなく起動。
godot バイナリ: `~/.local/bin/godot`（PATH 未登録のため明示パスで実行）。

## C01 マップデータ map_02 / map_03

- `data/terrain.json` に新地形を追加: `valley`（渓谷 cost3/回避15/防御10）、
  `shallows`（浅瀬 海域 cost1）、`hill`（丘陵 cost2/防御15）、`gate`（界喰の門・進入不可）。
- `data/maps/map_02.json`（16×12）: 中央にクレイドル07（ship・進入不可 2×2）、
  東西に森・晶石渓谷、北に丘陵、南東に浅瀬。勝利=敵全滅、敗北=鉄太/瀬名/セドリック撃墜。
- `data/maps/map_03.json`（18×14）: 南に重工業埠頭（工場・舗装路）、中央に海域＋蒼脈石橋、
  北西に高台、北東に界喰の門。勝利=カルネリアン撃破（後半イベントで切替）。
- `test_c01_maps.gd`: Validate 全件クリア、寸法、全 spawn のユニット/パイロット/
  位置・進入可否検査、自軍初期位置→勝利対象への到達可能性（find_path）。

## C02 配置のデータ駆動化と話の進行フロー

- `spawns` スキーマ: `initial[]`（id/unit/pilot/side/pos/group）、
  `events[]`（trigger または triggers[]、units[]、actions[]、talk）、`duels[]`。
  map_01〜03 すべてに配置済み。`main.gd`/`battle_session.gd` のハードコード配置は廃止。
- `src/spawner.gd`（Spawner）: spawn 定義→CombatUnit 生成・配置。
  `battle.spawn_mods`/`spawn_unlocks`（Party 側の改造・武器解禁）を反映。
- `src/events.gd`（MapEvents）: トリガー `turn`（ターン×フェイズ）/`unit_dead`/
  `hp_below`（HP割合%）/`annihilated`（敵全滅）。アクション `set_win`/`set_lose`/
  `retreat_group`/`morale_all`/`unlock_weapon`。
  `duel_for(att,def)` で戦闘前専用会話（同一ペアは1戦1回）。
- `src/battle.gd`: `end_phase()` でフェイズ開始イベントを `pending_events` に積み、
  `poll_events()` で撃破/HPトリガーと合わせて排出（UIが会話再生に使用）。
  `defeat_unit` 勝利条件は「対象が未出撃なら勝利扱いにしない」に修正
  （1〜2T で雑魚を全滅させてもボス出現前に勝利にならない）。
- `CombatUnit`: `group`（撤収グループ）、`retreated`（撃破扱いにしない退場）、
  `locked_weapons`＋`unlocked`（エルドミール《蒼脈裂界斬》の覚醒解放）を追加。
- `data/episodes.json`: ep01〜03 の map/pre/post/報酬を宣言
  （資金 18,000/25,000/40,000G、加入者、機能解禁 modify/swap、武器解禁）。
- `Party`: `roster`（正式加入＝出撃可能リスト）、`features`（解禁フラグ）、
  `unlocks`（話をまたいだ武器解禁。ep02報酬でエルドミール必殺を恒久解禁）と
  `apply_reward()`。セーブ/ロードにも含む。
- `main.gd` フロー: ep_pre 会話 → マップ → イベント会話（増援・覚醒・後半突入・
  決闘前）→ 勝利で報酬適用 → ep_post 会話 → 次話（ep03後は「第1部完」）。
  **会話 JSON が未配置でも `scenario_path()` が空を返して完全スキップで進行**
  （並行制作前提。実際の会話ファイルは本セッション中に ep01〜03 全11本が揃った）。
- インターミッションの改造項目は `features.modify` 未解禁時に封鎖表示。

## C03 精神「激励」の対象選択 UI

- 味方対象精神の発動後、発動可能な味方セルを青ハイライトし、カーソル／
  クリックで対象を選ぶ本家式フローに変更。Esc でキャンセル（コマンドメニューへ復帰）。
  自動選択ロジックは撤去。`target=="ally"` の他精神にも同一枠組みで対応。
- 併せて攻撃対象選択中の Esc キャンセルも追加（従来キャンセル不可だった）。

## C04 テストと検証

- `test_c02_flow.gd`: spawn 配置、t2 合流・t3 ボス増援、未出撃ボス非勝利、
  hp_below トリガー＋武器解禁、unit_dead→後半突入（勝敗切替・帝国撤収・気力+5）、
  決闘会話 ID、Party 報酬（資金/roster/features/unlocks）、セーブ往復。
- `test_c04_smoke.gd`: 第1話を両軍 AI でヘッドレス通し再生。会話なし進行、
  t2/t3 イベント発火、激励の味方選択、勝利（ボス撃破）までエラーなく到達。
- 途中で発見して修正したバグ: `EnemyAI.decide` が移動後に非P武装を選択し得て
  `resolve_attack` が拒否（acted 未設定で敵フェイズ無限ループ化）していた問題。
  AI 評価時に移動先では P 武装のみを候補にするよう修正（`enemy_ai.gd`）。
  本番 UI の `_enemy_steps` にも同じ経路で到達し得た潜在的ハングを解消。

## 残件・注意点

- **会話ファイル参照**: ep03 の決闘会話として `ep03_event_duel_killian` /
  `ep03_event_duel_cedric` を map_03 の duels に登録したが、PHASE4_SPEC の
  ファイル表に無い新規名（§4.4 の「キリアン／セドリック vs マルクス専用会話」に対応）。
  未配置でもスキップされるため進行に影響なし。命名を変える場合は map_03.json 側を更新。
- 敵側の決闘会話発火は「プレイヤー側からの攻撃選択時」のみ（敵フェイズ中の
  AI 攻撃では再生しない）。必要なら `_enemy_steps` 側にも同様の hook を追加可能。
- 敗北時はメッセージ表示のみ（リトライ／タイトル復帰は未実装）。
- `roster`（出撃可能リスト）は Party に保持済みだが、出撃選択画面はない
  （全話フル出撃のため選択 UI はスコープ外と判断）。
- 行き詰まり・推測で進めた箇所: なし（全テストパス確認済み）。
