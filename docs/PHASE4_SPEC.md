# Phase 4 共通仕様（第1〜3話コンテンツ）

## 会話ファイル（game/data/scenarios/）

形式は sample_talk.json と同一（id / lines[]: name・side・portrait・text）。
portrait は鉄太のみ "tetta"、他は ""（プレースホルダ表示）。
話者名は game/data/pilots.json の name と完全一致させること
（例: 火浦 鉄太、瀬名 航。サンプル内の「瀬名 渉」は誤り）。

| ファイル | 内容 |
|---|---|
| ep01_pre.json / ep01_post.json | 第1話 会話（前／後） |
| ep01_event_ally2.json | 2T 合流時の会話 |
| ep01_event_boss.json | 3T グラニトス登場＋必殺誘導の会話 |
| ep02_pre.json / ep02_post.json | 第2話 会話（前／後） |
| ep02_event_duel.json | 瀬名 vs 久世の戦闘前専用会話 |
| ep02_event_awaken.json | セドリック《蒼脈裂界斬》覚醒の会話 |
| ep03_pre.json / ep03_post.json | 第3話 会話（前／後、ヴェロクスの伏線1カットを含む） |
| ep03_event_phase2.json | 後半突入（レキシス降臨・マルクス撤退・気力+5）の会話 |

## マップと配置（game/data/maps/）

- map_02.json（16×12）/ map_03.json（18×14）を map_01 と同形式で作る。
- 各マップに `spawns` を追加する: 初期配置（自軍・敵）と増援
  （turn / event トリガー、出現位置つき）。map_01 にも spawns を後付けし、
  UI 側 bootstrap のハードコード配置を廃止する。
- 話の進行: 会話（前）→ マップ → 会話（後）→ 次話。報酬（資金・加入）は
  SCENARIO_DRAFT 第4章の指定どおり Party に反映する。

## アイコン（assets/gate1/icons/）

- 頭部アイコンをユニット ID 名で保存する（例: icons/kestrel_07.png）。
  様式は ICON_MAGRADO_HEAD.png と同一（太い輪郭、フラットな色分け、
  正方形、単色の明るい背景、枠・文字なし）。
