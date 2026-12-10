# Sample content sheet (M1b-1e)

> Source for `spec/m1b-sample-content.md`. Temporary test content: names and numbers are placeholders and will change a lot. Do not write tests on these numbers.
> Korean names go in the string table (`strings.csv`, ko column). Add an English working name in the en column.

## 0. Notation

- `dmg N` = op `damage` amount N. `dmg N×H` = `hits` H. `chain C` = `chain` C.
- `shield N`, `draw+N` (`draw_next_round`), `slow N` (`slow_next_round`), `draw-N` (`draw_penalty_next_round`), `energy-N` (`energy_penalty_next_round`).
- `[status ×S]` = `apply_status`, S stacks. `gauge+N`, `gauge-N` = `gauge_add` / `gauge_reduce`.
- Targets: card `target_kind` enemy → effects default to `chosen`; `all enemies` / `all allies` / `self` as written. Ally-target cards use target_kind ally.
- `if tier>=N:` = condition `gauge_tier_at_least` (the playing ally's gauge). `on cross:` = condition `tier_crossed`. `if target has X:` = `target_has_status`.
- `scale X ×P` = `scale_by` X, `scale_per` P.
- 벽 (wall, "absorbs the next hit and stays until hit") has no mechanic yet. Sample cards use plain `shield` instead; noted per card.

## 1. Rules and statuses

Character HP 200 (all three). Speeds are placeholders (no design yet).

New statuses (in addition to the nine in data/statuses/):

| ID | Name (ko) | behavior | stack_role | value |
| --- | --- | --- | --- | --- |
| status.command | 지휘 | outgoing_percent | rounds | +20 |
| status.roar | 포효 | outgoing_percent | rounds | +30 |
| status.battle_cry | 전투 함성 | outgoing_percent | rounds | +30 |
| status.bind | 속박 | outgoing_percent | rounds | -40 |
| status.collapse | 붕괴 | outgoing_percent | rounds | -50 |

Existing: `status.suppress` (-10% per stack on the next attack) is used for every "next attack -X%" below (stacks = X / 10).

## 2. Gauges

**gauge.spite (앙심)** — owner character. Gain: `damage_taken_total` per 1 → +1, recoil counts 50%. No max, no tiers, no decay.

**gauge.dissonance (괴리)** — owner character, max 100, reset_to 0.
- Gains: `card_played` table [0, 0, 18, 30, 45]; `damage_blocked` per 10 → +1; `damage_taken_hp` per 5 → +1.
- Decay: 8 at round end; +10 if at most 2 cards played that round.
- Tiers: 15, 35, 70.
- Tier effects (only the current tier applies, so repeat lower-tier penalties where they should stay):
  - Tier 1: outgoing +10%, incoming +10%.
  - Tier 2: outgoing +25%, incoming +20%, round start self damage 10.
  - Tier 3: outgoing +50%, incoming +30%, round start self damage 10, round end party damage 10, draw penalty 1.
- on_max: dmg 30 all enemies; dmg 30 all allies; `summon_enemy` enemy.sample_psychic_doppelganger.

## 3. Characters

| ID | Name (ko) | Speed | Gauges | Last stand |
| --- | --- | --- | --- | --- |
| character.sample_storm | 연쇄 번개 술사 | 4–7 | — | — |
| character.sample_warden | 도발 기수 | 2–5 | gauge.spite | — |
| character.sample_dreamer | 몽상가 | 3–6 | gauge.dissonance | gauge.dissonance, tier 3, 1 use |

Card IDs: `card.sample_<character>_<name>`.

## 4. Chain dealer (character.sample_storm)

Keywords used: chain, status.shock (감전), status.paralysis (마비).

### Starter deck (9)

| ID suffix | Name (ko) | Cost | Target | Effects |
| --- | --- | --- | --- | --- |
| flash | 섬광 | 1 | enemy | dmg 15 |
| insulate | 절연막 | 1 | none | shield 15 self |
| focus | 집중 | 1 | none | shield 5 self; draw+2 self |
| static_bolt | 정전기 | 1 | enemy | dmg 7; [shock ×1] |
| high_voltage | 고압 전류 | 2 | enemy | dmg 16; [shock ×2] |
| arc | 아크 방출 | 2 | enemy | dmg 8 chain 4 |
| spasm | 경련 유도 | 2 | enemy | dmg 4; [paralysis ×3] |
| sense | 번개 감각 | 2 | enemy | dmg 20; draw+2 self |
| thunderfall | 낙뢰 | 3 | enemy | dmg 32 + scale status_stacks(shock) ×7 |

### Rewards

| ID suffix | Name (ko) | Cost | Rarity | Target | Effects |
| --- | --- | --- | --- | --- | --- |
| triple_bolt | 삼연 번개 | 2 | common | enemy | dmg 10×3 |
| static_ward | 정전 방벽 | 1 | common | none | shield 10 self; draw+1 self |
| jolt | 전격 | 2 | common | enemy | dmg 13 chain 2 |
| current_net | 전류 그물 | 2 | common | none | dmg 8 all enemies; [shock ×1] all enemies |
| overload | 과부하 | 2 | uncommon | enemy | dmg 0 + scale status_stacks(shock) ×12; then remove_status shock |
| nerve_block | 신경 차단 | 2 | uncommon | enemy | dmg 8; [paralysis ×2]; if target has shock: [paralysis ×1] |
| chain_lightning | 연쇄 번개 | 3 | uncommon | enemy | dmg 15 chain 3 (simplified) |
| chain_spasm | 연쇄 경련 | 3 | rare | enemy | dmg 9 chain 3; [paralysis ×1] |

## 5. Taunt deal-tank (character.sample_warden)

Keywords used: status.taunt (도발), gauge.spite (앙심), recoil (반동), banners (깃발).

### Starter deck (9)

| ID suffix | Name (ko) | Cost | Target | Effects |
| --- | --- | --- | --- | --- |
| brace | 방어 태세 | 1 | none | shield 19 self |
| cover | 엄호 | 2 | ally | shield 34 |
| regroup | 재편성 | 2 | none | shield 10 self; draw+3 self |
| rally_line | 전열 정비 | 2 | none | shield 7 all allies; draw+1 all allies |
| counter | 맞받아치기 | 2 | enemy | dmg 19; [taunt ×1]; draw+1 self |
| retribution | 응징 | 2 | enemy | gauge_consume spite (all); dmg 0 + scale consumed ×1 |
| all_in | 혼신의 일격 | 2 | enemy | dmg 46, recoil 30% |
| reckless | 무모한 일격 | 2 | enemy | dmg 44, recoil 25% |
| battle_banner | 전투 깃발 | 1 | none | banner. Passive: outgoing_flat 3. Active (cost 2): [battle_cry ×1] all allies |

### Rewards

| ID suffix | Name (ko) | Cost | Rarity | Target | Effects |
| --- | --- | --- | --- | --- | --- |
| grudge | 울분 | 1 | common | enemy | gauge_consume spite (up to 20); dmg 10 + scale consumed ×1 |
| disarm | 무장 해제 | 2 | common | enemy | dmg 25; [weak ×1] |
| fortress | 철벽 | 3 | uncommon | none | shield 62 self |
| hold_line | 대열 사수 | 3 | uncommon | none | [taunt ×1] all enemies; shield 12 all allies |
| survey | 전장 파악 | 3 | uncommon | none | shield 8 all allies; draw+2 all allies |
| bannerman_charge | 기수의 돌격 | 2 | uncommon | enemy | dmg 9×2 + scale banner_count ×4 |
| blood_price | 피의 대가 | 3 | rare | enemy | dmg 89, recoil 50% |
| guard_banner | 수호 깃발 | 1 | uncommon | none | banner. Passive: incoming_flat 2. Active (cost 2): shield 25 all allies |
| dread_banner | 위압 깃발 | 2 | uncommon | none | banner. Passive trigger: round.started → [weak ×1] all enemies (simplified from "one random part"). Active (cost 2): [weak ×1] all enemies |
| tactics_banner | 작전 깃발 | 1 | uncommon | none | banner. Passive trigger: round.ended → draw+1 self. Active (cost 1): draw+1 all allies |

## 6. Imagination psychic (character.sample_dreamer)

Keywords used: gauge.dissonance (괴리), 침식 (`if tier>=N`), 임계 (`on cross`), gauge gain ×1.5 (`gauge_gain_percent` 150).
Reminder: 1-cost cards do not raise the gauge, so `on cross` is only on 2-cost cards.

### Starter deck (9)

| ID suffix | Name (ko) | Cost | Target | Effects |
| --- | --- | --- | --- | --- |
| dream_blade | 상상의 칼날 | 1 | enemy | dmg 15 |
| mind_shield | 사념 방패 | 1 | none | shield 15 self |
| suppress | 억누르기 | 1 | enemy | [suppress ×3] |
| steady | 정신 수습 | 1 | none | gauge-8 dissonance self; draw+1 self |
| weight | 무거운 추 | 2 | enemy | dmg 14; [suppress ×2]; slow 1; on cross: [suppress ×2] |
| barrage | 연속 투사 | 2 | enemy | dmg 9×3; [suppress ×1]; on cross: slow 1 |
| raise_wall | 벽 세우기 | 2 | ally | shield 28 (벽 → shield); if tier>=1: shield 8 |
| runaway | 폭주하는 상상 | 2 | enemy | dmg 24; slow 1 |
| greatsword | 상상의 대검 | 3 | enemy | dmg 42; [suppress ×2]; if tier>=2: dmg 15 |

### Rewards

| ID suffix | Name (ko) | Cost | Rarity | Target | Effects |
| --- | --- | --- | --- | --- | --- |
| clear_mind | 사념 정리 | 1 | common | none | gauge-12 dissonance self |
| daydream | 백일몽 | 1 | common | none | draw+2 self; if tier>=2: draw+1 self |
| chain_projection | 투영 사슬 | 2 | common | enemy | dmg 14; [suppress ×3]; on cross: [suppress ×2] all enemies (simplified from "other parts of the same enemy") |
| spear | 상상 창 | 2 | common | enemy | dmg 22; [suppress ×1]; on cross: slow 1 |
| crush | 짓누르기 | 2 | common | enemy | dmg 16; [suppress ×2]; on cross: slow 1 |
| backlash_blade | 역류 칼날 | 2 | uncommon | enemy | dmg 18; slow 1; on cross: dmg 22 (same target; simplified from "a random part") |
| rift_sense | 균열 감지 | 2 | common | ally | shield 22 (벽 → shield); draw+1 self; on cross: shield 8 all allies |
| mind_barrier | 정신 결계 | 2 | uncommon | none | [suppress ×1] all enemies; draw+1 all allies; on cross: slow 1 all enemies |
| sturdy_wall | 견고한 벽 | 2 | common | ally | shield 30 (벽 → shield); if tier>=2: shield 10 |
| phantom_blades | 환영 쌍검 | 2 | uncommon | enemy | dmg 8×3; [suppress ×1]; if tier>=3: dmg 4×3 |
| confine | 감금 | 3 | uncommon | enemy | dmg 20; [bind ×1]; slow 2; if tier>=2: [suppress ×2] all enemies |
| barrier_wave | 장벽 전개 | 3 | uncommon | none | shield 18 all allies (벽 → shield); [suppress ×1] all enemies; if tier>=3: shield 8 all allies |
| border_break | 경계 붕괴 | 3 | rare | none | gauge gain 150%; dmg 20 all enemies; [suppress ×3] all enemies; slow 1 all enemies |
| flood | 상상 범람 | 4 | rare | none | gauge gain 150%; dmg 35 all enemies; [suppress ×1] all enemies |
| crumbling_border | 무너지는 경계 | 2 | rare | none | persistent. Trigger: gauge.tier_crossed (this ally) → [suppress ×2] all enemies |
| nightmare_blade | 악몽의 칼날 | 2 | rare | enemy | dmg 15 + scale gauge_value(dissonance) ×1 |
| reality_collapse | 현실 붕괴 | 3 | rare | none | requires tier>=3. gauge_consume dissonance (all); dmg 0 + scale consumed ×1 all enemies; [collapse ×1] all enemies; slow 2 all enemies; dmg 20 all allies; [vulnerable ×3] all allies; energy-2 self |

## 7. Enemies

Single-part enemies: `max_stagger` must still be set; use max_hp + 1 (single-part stagger is not used; validation only warns).
Speeds are fixed (min = max).

| ID | Name (ko) | HP | Speed | Cycle |
| --- | --- | --- | --- | --- |
| enemy.sample_gray_hound | 잿빛 들개 | 120 | 7 | bite dmg 15 (random ally) → bite dmg 15 → claw dmg 10×2 |
| enemy.sample_gray_hound_alpha | 잿빛 들개 우두머리 | 200 | 5 | roar: [roar ×1] all_other_enemies → pounce dmg 30 (random ally) |
| enemy.sample_fort_shieldbearer | 성채 방패병 | 220 | 3 | guard: shield 25 self → cover: shield 20 other_enemy_lowest_hp → thrust dmg 22 (random ally) |
| enemy.sample_fort_archer | 성채 궁수 | 150 | 6 | aim: [aim ×1] self → shoot dmg 26 (random ally) |
| enemy.sample_psychic_doppelganger | 몽상가의 분신 | 150 | 5 | dream blade dmg 25 (random ally) → mind wall shield 25 self → burst dmg 15 all allies |

### enemy.sample_twinhead_spider (실잣는 쌍두거미) — HP 900

| Part | Name (ko) | Stagger | Speed | Cycle | Breaks |
| --- | --- | --- | --- | --- | --- |
| fang | 독니 | 600 | 6 | bite dmg 40 (random ally) → venom spray dmg 12 all allies + [poison ×2] all allies | disable 2 |
| spinneret | 실샘 | 600 | 4 | web: slow 2 (random ally) → bind thread: draw-1 (random ally) | permanent, expose 20 (rest of combat). broken_actions: torn web slow 1 (random ally) |

Poison here: 7 per round for 2 rounds (status.poison amount 7, 2 stacks).

### enemy.sample_ancient_golem (고대 골렘) — HP 1200

| Part | Name (ko) | Stagger | Speed | Cycle | Breaks |
| --- | --- | --- | --- | --- | --- |
| head | 머리 | 360 | 5 | command: [command ×1] same_enemy_other_parts → laser dmg 20 all allies | disable 2 |
| left_arm | 왼팔 | 320 | 3 | slam dmg 60 (lowest_hp_ally) → idle | permanent. broken_actions: broken fist dmg 25 (random ally) → idle |
| right_arm | 오른팔 | 320 | 7 | sweep dmg 16 all allies → grab dmg 28 + energy-1 (random ally) | weaken 50, 3 rounds |
| core | 코어 | 450 | 1 | charge idle → charge idle → overload dmg 70 all allies | reset_cycle, expose 25 (rest of combat) |

## 8. Encounters

| ID | Characters | Enemies |
| --- | --- | --- |
| encounter.sample_default | storm, warden, dreamer | sample_fort_shieldbearer, sample_fort_archer ×2 |
| encounter.sample_hounds | storm, warden, dreamer | sample_gray_hound ×3, sample_gray_hound_alpha |
| encounter.sample_fort | storm, warden, dreamer | sample_fort_shieldbearer, sample_fort_archer ×2 |
| encounter.sample_spider | storm, warden, dreamer | sample_twinhead_spider |
| encounter.sample_golem | storm, warden, dreamer | sample_ancient_golem |

## 9. Deferred cards (need a mechanic that does not exist yet)

Not added in M1b-1e. Listed so they are not lost.

| Character | Card (ko) | Needs |
| --- | --- | --- |
| storm | 피뢰침 | Chain target weighting |
| storm | 감전 전파 | Copy a status to random targets |
| storm | 폭풍의 눈, 전격 폭주 | Rule-changing persistent cards (chain repeat %, add chain to other cards) |
| storm | 누전 | Status overflow moving to other parts |
| storm | 신경 역류 | Damage scaled by a canceled enemy action |
| storm | 방전 회로, 뇌운 | Chain inside triggers (currently not allowed) |
| warden | 되갚기 | Damage taken this round, per attacker |
| warden | 분노의 연격, 앙갚음 | Fractional scaling (½, ×1.5) |
| warden | 몸통 박치기 | Scale by own shield |
| warden | 광란 | Boosting recoil cards for a round |
| warden | 총공격 신호 | Hit count scaled by banners |
| dreamer | 되감기 | Repeating the next on-cross effect |
| dreamer | 침식된 현실 | Lowering tier conditions |
| all | 벽 | A shield that stays until hit (sample cards use plain shield) |
