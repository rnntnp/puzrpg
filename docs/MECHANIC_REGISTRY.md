# MECHANIC REGISTRY

Last static audit: 2026-08-25
Highest registered number: **64**
Next available number: **65** (64 is registered)

This registry prevents a new name from hiding an already-tested player decision. The one-line rule is based on the current handler code, not on inferred fun or balance.

## Audit meaning

For this audit, **implemented** means all of the following static evidence exists:

- A level Resource is present in `resources/levels/`.
- Its path is registered in `resources/catalogs/main_level_catalog.tres`.
- It has a `TestGimmickData` kind and either a legacy runtime branch or a modular `handler_script`.
- Its configured enemy array is present.

It does **not** mean the level was successfully played, balanced, or judged fun. No Godot playtest or full-project validation was performed. Every numbered mechanic therefore remains `NEEDS_PLAYTEST` until the user supplies a result.

Runtime types:

- **Legacy**: one-enemy prototype using [`LegacyTestGimmickHandler`](../scripts/gimmicks/handlers/legacy_test_gimmick_handler.gd). These do not have Teach/Twist/Mastery progression.
- **Modular**: three-enemy prototype using its own `TestGimmickHandler`, tuning Resource, and visual layer. The current 31–50 levels preserve board and handler state between enemies.

## Status vocabulary

| Status | Meaning |
|---|---|
| `IDEA` | Candidate only; not selected |
| `SPEC_READY` | Behavioral contract saved; implementation not complete |
| `IMPLEMENTED` | Code and registered test level exist, with scoped static validation |
| `NEEDS_PLAYTEST` | Implementation exists but user gameplay evidence is absent or incomplete |
| `KEEP` | User playtest accepted the concept |
| `RETUNE` | Concept is retained but values or pacing need adjustment |
| `REJECT` | Concept should not continue |
| `COMBINED` | Folded into another registered mechanic; target number must be named |
| `NEEDS_REVIEW` | Evidence is insufficient to assign a stronger state |

## Numbered mechanics

| No. | Mechanic | Core player-facing rule | Runtime evidence | Status | Related / duplicate-check set |
|---:|---|---|---|---|---|
| 1 | 공 거대화 | At its action, the enemy enlarges the highest eligible non-enlarged ball, up to the configured target cap. | Legacy · 1 enemy · [level](../resources/levels/test_01_enlarge.tres) | `NEEDS_PLAYTEST` | 2, 3, 4 |
| 2 | 공 중량화 | At its action, the enemy increases the mass of the highest eligible non-heavy ball. | Legacy · 1 enemy · [level](../resources/levels/test_02_heavy.tres) | `NEEDS_PLAYTEST` | 1, 36, 37, 39 |
| 3 | 공 분열 | Highest-stage landed targets lift above the tank, split and return inside. Twist processes two targets; Boss returns one N-1 child and splits the other into two N-2 children. | Modular · 3 enemies · [spec](mechanics/003_ball_split.md) · [level](../resources/levels/03_split_stage.tres) · [handler](../scripts/gimmicks/handlers/split_cascade_handler.gd) | `NEEDS_PLAYTEST` | 1, 4, 19 |
| 4 | 공 복제 | The selected eligible ball creates another ball of the same stage at the drop area. | Legacy · 1 enemy · [level](../resources/levels/test_04_duplicate.tres) | `NEEDS_PLAYTEST` | 1, 3, 30 |
| 5 | 좌우 보드 압축 | Repeated actions move both side walls inward in configured steps, reducing board width. | Legacy · 1 enemy · [level](../resources/levels/test_05_compress.tres) | `NEEDS_PLAYTEST` | 6, 7, 25, 34, 42 |
| 6 | 바닥 상승 | Repeated actions raise the base floor in configured steps, reducing board height. | Legacy · 1 enemy · [level](../resources/levels/test_06_raise_floor.tres) | `NEEDS_PLAYTEST` | 5, 21, 25, 39 |
| 7 | 보드 기울이기 | The board alternates tilt direction for a configured duration, changing ball motion. | Legacy · 1 enemy · [level](../resources/levels/test_07_tilt.tres) | `NEEDS_PLAYTEST` | 5, 8, 9, 13, 34, 36 |
| 8 | 수직 충격파 | The enemy applies an upward velocity impulse to all active normal balls. | Legacy · 1 enemy · [level](../resources/levels/test_08_shockwave_vertical.tres) | `NEEDS_PLAYTEST` | 7, 9, 26, 28 |
| 9 | 방향성 충격파 | The enemy alternates left/right horizontal impulses across all active normal balls. | Legacy · 1 enemy · [level](../resources/levels/test_09_shockwave_horizontal.tres) | `NEEDS_PLAYTEST` | 7, 8, 26, 28 |
| 10 | 암석 벽 생성 | A durable rock wall rises in a rotating board section; nearby normal merges reduce its durability. | Legacy · 1 enemy · [level](../resources/levels/test_10_rock_wall.tres) | `NEEDS_PLAYTEST` | 11, 25, 39, 42 |
| 11 | 낙석 | A rock falls into a rotating section and becomes a settled obstacle; nearby merges can damage it. | Legacy · 1 enemy · [level](../resources/levels/test_11_rock_fall.tres) | `NEEDS_PLAYTEST` | 10, 14, 42 |
| 12 | 포탈 위치 변경 | A paired entrance/exit layout alternates; a ball entering the radius is teleported with a short cooldown. | Legacy · 1 enemy · [level](../resources/levels/test_12_portal.tres) | `NEEDS_PLAYTEST` | 18, 30, 34 |
| 13 | 중력장 | A temporary field at one of several positions continuously attracts nearby balls toward its center. | Legacy · 1 enemy · [level](../resources/levels/test_13_gravity_field.tres) | `NEEDS_PLAYTEST` | 7, 21, 26 |
| 14 | 위험 영역 | Balls remaining in the marked third gain hazard turns; at the threshold they lose a stage or are removed. | Legacy · 1 enemy · [level](../resources/levels/test_14_danger_zone.tres) | `NEEDS_PLAYTEST` | 11, 18, 27, 41 |
| 15 | 다음 공 큐 셔플 | The enemy reverses the next three queued ball stages. | Legacy · 1 enemy · [level](../resources/levels/test_15_queue_shuffle.tres) | `NEEDS_PLAYTEST` | 30, 41 |
| 16 | 특정 단계 봉인 | A rotating selected stage is temporarily prevented from normal merging. | Legacy · 1 enemy · [level](../resources/levels/test_16_seal_stage.tres) | `NEEDS_PLAYTEST` | 17, 22, 23, 24, 33 |
| 17 | 단계별 약점 변경 | A rotating result stage deals ×2 damage; other result stages deal ×0.5 damage. | Legacy · 1 enemy · [level](../resources/levels/test_17_weakness.tres) | `NEEDS_PLAYTEST` | 16, 27, 32, 40 |
| 18 | 낙하 영역 제한 | One board third is temporarily blocked as a selectable drop X area. | Legacy · 1 enemy · [level](../resources/levels/test_18_drop_restriction.tres) | `NEEDS_PLAYTEST` | 12, 14, 27, 41 |
| 19 | 공 위치 교환 | Two eligible balls of different nearby stages exchange positions while collision is temporarily disabled. | Legacy · 1 enemy · [level](../resources/levels/test_19_swap.tres) | `NEEDS_PLAYTEST` | 3, 29, 31 |
| 20 | 생명 방울 공격 / 호위 | The enemy attacks a central life bubble; nearby merges grant shield, and destruction fails the level. | Legacy · 1 enemy · [level](../resources/levels/test_20_life_bubble.tres) | `NEEDS_PLAYTEST` | 10, 38 |
| 21 | 수면 상승 / 범람 | Temporary rising water adds damping and upward buoyancy to submerged balls. | Legacy · 1 enemy · [level](../resources/levels/test_flood.tres) | `NEEDS_PLAYTEST` | 6, 13 |
| 22 | 합성 저주 | A telegraphed ball becomes cursed; merging it deals configured counter-damage to the player. | Legacy · 1 enemy · [level](../resources/levels/test_merge_curse.tres) | `NEEDS_PLAYTEST` | 16, 23, 24, 40 |
| 23 | 합성 순서 룬 | Completing the displayed result-stage sequence within its limit damages the enemy and skips the next normal attack. | Legacy · 1 enemy · [level](../resources/levels/test_merge_sequence.tres) | `NEEDS_PLAYTEST` | 16, 22, 24, 40, 41 |
| 24 | 콤보 장벽 | While active, merge damage is remapped by chain position: first, second, and third-or-later. | Legacy · 1 enemy · [level](../resources/levels/test_combo_barrier.tres) | `NEEDS_PLAYTEST` | 16, 22, 23, 40 |
| 25 | 트랩도어 바닥 | A rotating floor third is lowered temporarily, allowing balls to fall into the opened section. | Legacy · 1 enemy · [level](../resources/levels/test_trapdoor.tres) | `NEEDS_PLAYTEST` | 5, 6, 10, 39, 42 |
| 26 | 탄성 범퍼 | A temporary bumper applies a capped radial impulse when balls collide with it. | Legacy · 1 enemy · [level](../resources/levels/test_bumper.tres) | `NEEDS_PLAYTEST` | 8, 9, 13, 34 |
| 27 | 이동 약점 구역 | The weak third moves in a pattern; merges inside and outside use different damage multipliers. | Legacy · 1 enemy · [level](../resources/levels/test_weak_zone.tres) | `NEEDS_PLAYTEST` | 14, 17, 18, 31, 32 |
| 28 | 합성 잔향 | Merge origins are recorded and replayed as radial impulses on the following turn. | Legacy · 1 enemy · [level](../resources/levels/test_merge_echo.tres) | `NEEDS_PLAYTEST` | 8, 9, 26, 34 |
| 29 | 시간 표식 / 위치 되감기 | Eligible settled balls are marked and later returned toward saved positions if they still exist. | Legacy · 1 enemy · [level](../resources/levels/test_rewind.tres) | `NEEDS_PLAYTEST` | 19, 30, 41 |
| 30 | 미러 드롭 보스 | A single boss alternates three preparation drops with three mirrored responses; the phase transition deals no attack damage, while boss-owned merges fire reverse merge projectiles that deal 20% scaled damage to the player. | Modular · 1 boss · [spec](mechanics/030_mirror_drop.md) · [level](../resources/levels/05_mirror_drop.tres) · [handler](../scripts/gimmicks/handlers/mirror_drop_boss_handler.gd) | `NEEDS_PLAYTEST` | 4, 12, 15, 29, 41 |
| 31 | 보드 상태 유도 타겟팅 | The highest height/count third is continuously targeted; the action demotes or removes its highest-stage ball, and the boss alternates the metric. | Modular · 3 enemies · [level](../resources/levels/test_board_state_targeting.tres) · [handler](../scripts/gimmicks/handlers/board_state_targeting_handler.gd) | `NEEDS_PLAYTEST` | 19, 27, 32, 35, 41 |
| 32 | 적 자세 / 행동 유도 | Merge-side majority changes enemy stance; the opposite side can be weak, while an attack can demote the highest ball on the stance side. | Modular · 3 enemies · [level](../resources/levels/test_enemy_stance.tres) · [handler](../scripts/gimmicks/handlers/enemy_stance_handler.gd) | `NEEDS_PLAYTEST` | 17, 27, 31 |
| 33 | 체급 분리판 / 단계 필터 보드 | One-way platforms let stages at or below each side's threshold pass; later modes split and swap thresholds. | Modular · 3 enemies · [level](../resources/levels/test_stage_filter_board.tres) · [handler](../scripts/gimmicks/handlers/stage_filter_board_handler.gd) | `NEEDS_PLAYTEST` | 16, 34, 35, 39 |
| 34 | 합성 동력 지형 장치 | Per-drop left/right merge majority moves a shelf or divider; the boss alternates which device reacts. | Modular · 3 enemies · [level](../resources/levels/test_merge_driven_terrain.tres) · [handler](../scripts/gimmicks/handlers/merge_driven_terrain_handler.gd) | `NEEDS_PLAYTEST` | 5, 7, 26, 28, 33, 39, 42 |
| 35 | 적층 임계선 / 높이 조형 | Each third is read as LOW/HIGH at a line; matching the requested profile damages the enemy and missing it damages the player. | Modular · 3 enemies · [level](../resources/levels/test_profile_height_shaping.tres) · [handler](../scripts/gimmicks/handlers/profile_height_handler.gd) | `NEEDS_PLAYTEST` | 31, 33, 38 |
| 36 | 시소 / 무게 중심 | Board mass distribution tilts a physical seesaw; later enemies require a target balance state for success. | Modular · 3 enemies · [level](../resources/levels/test_seesaw_weight_center.tres) · [handler](../scripts/gimmicks/handlers/seesaw_weight_handler.gd) | `NEEDS_PLAYTEST` | 2, 7, 37, 39 |
| 37 | 무게 압력판 | Ball mass inside left/right plate regions is checked against a target threshold; the boss cycles left, right, and both. | Modular · 3 enemies · [level](../resources/levels/test_weight_pressure_plate.tres) · [handler](../scripts/gimmicks/handlers/weight_pressure_handler.gd) | `NEEDS_PLAYTEST` | 2, 36, 39 |
| 38 | 적층 엄폐 / 레이저 | A stack crossing the cover line absorbs a directional laser and loses one stage; piercing attacks require two covered zones. | Modular · 3 enemies · [level](../resources/levels/test_stack_cover_laser.tres) · [handler](../scripts/gimmicks/handlers/stack_cover_laser_handler.gd) | `NEEDS_PLAYTEST` | 20, 35 |
| 39 | 유리 상승 / 파괴 지형 | Enemy 1 teaches one wide central glass by creating it once and only raising it C1→C2→C3, then releases it on defeat. Enemy 2 uses two independent, non-stacking L1→L2 and R1→R2 glasses. Enemy 3 retains the existing central empty-slot refill pressure rule. Every glass tracks supported ball Stage sum after settlement and transitions Normal → Cracked → Destroyed at its configured thresholds. | Modular · 3 enemies · [level](../resources/levels/test_weight_break_terrain.tres) · [handler](../scripts/gimmicks/handlers/weight_break_terrain_handler.gd) | `NEEDS_PLAYTEST` | 2, 6, 10, 21, 25, 33, 34, 36, 37, 42 |
| 40 | 합성 과열 / Heat | Merges add heat, empty drops cool it, heat changes merge damage, and VENT/IGNITION checks reward opposite heat goals. | Modular · 3 enemies · [level](../resources/levels/test_merge_heat.tres) · [handler](../scripts/gimmicks/handlers/merge_heat_handler.gd) | `NEEDS_PLAYTEST` | 17, 22, 23, 24 |
| 41 | 낙하 흔적 / Drop Memory | Landing thirds are recorded, then replayed as attacks that demote or remove the highest-stage ball in each recorded zone. | Modular · 3 enemies · [level](../resources/levels/test_drop_memory.tres) · [handler](../scripts/gimmicks/handlers/drop_memory_handler.gd) | `NEEDS_PLAYTEST` | 14, 15, 18, 23, 29, 30, 31 |
| 42 | 보드 침입형 적 | Telegraphs announce low/high side arms that enter as temporary physical obstacles, remain for turns, then retract. | Modular · 3 enemies · [level](../resources/levels/test_board_intrusion.tres) · [handler](../scripts/gimmicks/handlers/board_intrusion_handler.gd) | `NEEDS_PLAYTEST` | 5, 10, 11, 25, 34, 39 |
| 43 | 합성 주문 / Merge Order | Complete a displayed merge order by creating a normal merge in the requested zone; later enemies add a visible result stage and a two-step ordered route. | Modular · 3 enemies · [spec](mechanics/043_merge_order.md) · [level](../resources/levels/test_merge_order.tres) · [handler](../scripts/gimmicks/handlers/merge_order_handler.gd) | `NEEDS_PLAYTEST` | 23, 27, 34, 40, 41 |
| 44 | 공 개수 계약 / Ball Count Contract | At contract expiry, required thirds must contain exact ball counts measured from the contract's starting counts; adding without merging raises a count while merging can cancel the net increase. | Modular · 3 enemies · [spec](mechanics/044_ball_count_contract.md) · [level](../resources/levels/test_ball_count_contract.tres) · [handler](../scripts/gimmicks/handlers/ball_count_contract_handler.gd) | `NEEDS_PLAYTEST` | 31, 35, 37, 41, 43 |
| 45 | 합성 연결망 / Merge Link Network | Normal merge origins leave temporary range nodes; success requires the currently displayed beacon set to share one node-connected component. | Modular · 3 enemies · [spec](mechanics/045_merge_link_network.md) · [level](../resources/levels/test_merge_link_network.tres) · [handler](../scripts/gimmicks/handlers/merge_link_network_handler.gd) | `NEEDS_PLAYTEST` | 27, 28, 34, 43 |
| 46 | 합성 스펙트럼 / Merge Spectrum | During each contract, normal merge results fill LOW, MID, or HIGH stage-band slots; Teach needs any two, Twist a specified pair, and the boss all three. | Modular · 3 enemies · [spec](mechanics/046_merge_spectrum.md) · [level](../resources/levels/test_merge_spectrum.tres) · [handler](../scripts/gimmicks/handlers/merge_spectrum_handler.gd) | `NEEDS_PLAYTEST` | 16, 17, 23, 40, 43 |
| 47 | 합성 정산 / Merge Ledger | Normal merge result stages are added as exact ledger values; later modes count only a selected side or require exact left and right totals simultaneously. | Modular · 3 enemies · [spec](mechanics/047_merge_ledger.md) · [level](../resources/levels/test_merge_ledger.tres) · [handler](../scripts/gimmicks/handlers/merge_ledger_handler.gd) | `NEEDS_PLAYTEST` | 23, 27, 40, 43, 46 |
| 48 | 합성 예비군 / Pair Reserve | At each settled checkpoint, unmerged same-stage balls form reserve-pair stages; later modes require multiple distinct stages or different pair stages on the left and right. | Modular · 3 enemies · [spec](mechanics/048_pair_reserve.md) · [level](../resources/levels/test_pair_reserve.tres) · [handler](../scripts/gimmicks/handlers/pair_reserve_handler.gd) | `NEEDS_PLAYTEST` | 16, 31, 33, 44, 46 |
| 49 | 단계 왕관 / Stage Crown | At settled checkpoints, the highest displayed stage in each third must form a unique crown, a tied two-zone crown, or an ascending/descending three-zone staircase. | Modular · 3 enemies · [spec](mechanics/049_stage_crown.md) · [level](../resources/levels/test_stage_crown.tres) · [handler](../scripts/gimmicks/handlers/stage_crown_handler.gd) | `NEEDS_PLAYTEST` | 31, 35, 36, 44, 48 |
| 50 | 단계 인구조사 / Stage Census | Current board populations for displayed stages or stage bands must match exact LEFT-minus-RIGHT count deltas at each settled checkpoint. | Modular · 3 enemies · [spec](mechanics/050_stage_census.md) · [level](../resources/levels/test_stage_census.tres) · [handler](../scripts/gimmicks/handlers/stage_census_handler.gd) | `NEEDS_PLAYTEST` | 33, 36, 44, 46, 47, 49 |
| 51 | 능력 편성 / 하단 방향 발사 | 52번의 기존 수박게임 물리를 뒤집어 아래에서 방향만 정해 고정 힘으로 발사하며, 공이 위쪽 중력으로 천장 아래에 쌓인다. | Modular · 3 existing enemies · [spec](mechanics/051_merge_loadout_aimed_table.md) · [level](../resources/levels/test_merge_loadout.tres) · [handler](../scripts/gimmicks/handlers/merge_loadout_handler.gd) | `NEEDS_PLAYTEST` | 52, normal merge damage, normal enemy attack |
| 52 | 능력 편성 / 상단 방향 발사 | 동일한 능력 편성을 사용하며 위 중앙에서 파워 조절 없이 방향만 정해 고정된 힘으로 발사한다. | Modular · 3 existing enemies · [spec](mechanics/052_top_down_aim_loadout.md) · [level](../resources/levels/test_top_down_aim_loadout.tres) · [handler](../scripts/gimmicks/handlers/top_down_merge_loadout_handler.gd) | `NEEDS_PLAYTEST` | 51, normal drop control, normal merge damage |
| 53 | 능력 편성 / 평면 던지기 | Cat & Farm Pals를 참고해 무중력 평면에서 방향·파워로 던지고, 일정한 바닥 마찰과 낮은 충돌 전달로 빠르게 정지한다. | Modular · 3 existing enemies · [spec](mechanics/053_flat_throw_loadout.md) · [level](../resources/levels/test_flat_throw_loadout.tres) · [handler](../scripts/gimmicks/handlers/flat_throw_merge_loadout_handler.gd) | `NEEDS_PLAYTEST` | 51, 52, normal merge damage |
| 54 | 능력 편성 / 역중력 드롭 | 가로 위치만 선택해 아래에서 초기 속도 없이 공을 놓는다. 기본 물리의 중력을 뒤집어 천장에 쌓고 아래 위험선으로 넘침을 판정한다. | Modular · 3 existing enemies · [spec](mechanics/054_contact_stop_loadout.md) · [level](../resources/levels/test_contact_stop_loadout.tres) · [handler](../scripts/gimmicks/handlers/contact_stop_merge_loadout_handler.gd) | `NEEDS_PLAYTEST` | 51, 52, 53, normal drop control |
| 55 | 능력 편성 / 방향 중력 발사 | 발사한 공은 옆 벽에서 속도와 중력 방향을 함께 반사하며 직선 이동한다. 공·천장·바닥 접촉 후 위쪽 중력으로 전환하며 가이드에 반사 경로를 표시한다. 테스트 표시로 양쪽 체력이 무한이다. | Modular · 3 existing enemies · [spec](mechanics/055_directional_gravity_loadout.md) · [level](../resources/levels/test_directional_gravity_loadout.tres) · [handler](../scripts/gimmicks/handlers/directional_gravity_handler.gd) | `NEEDS_PLAYTEST` | 51, 53, 54 |
| 56 | 수박 던전 / 웨이브 카드 선택 | 5웨이브의 보드를 유지하고 중간 처치마다 무작위 3장 중 1장의 카드를 골라 이번 도전의 합성 공격·회복·방어를 강화한다. 유한 HP로 승패가 있다. | Modular · 5 enemies · [spec](mechanics/056_suika_dungeon.md) · [level](../resources/levels/test_suika_dungeon.tres) · [handler](../scripts/gimmicks/handlers/dungeon_draft_handler.gd) | `NEEDS_PLAYTEST` | 24, 51–55, normal merge projectiles |
| 57 | 빛이 비치는 연못 / 주변색 반사광 | 55번 보드의 규칙을 유지하고 공 표면에 가까운 공 3개의 색과 연못의 푸른 환경색을 반영한다. 사용자 요청의 시각 실험이며 새 전투 규칙은 없다. | Modular · 3 existing enemies · [spec](mechanics/057_pond_reflection.md) · [level](../resources/levels/test_pond_reflection.tres) · [handler](../scripts/gimmicks/handlers/pond_reflection_handler.gd) | `NEEDS_PLAYTEST` | 55 (의도적 시각 변형) |
| 58 | 맑은 물방울 연못 / 투명 표면 | 57번과 같은 규칙·기존 테두리를 유지하며 맑은 중심, 넓은 타원 광택, 약한 테두리 명암을 비교한다. 굴절은 없다. | Modular · 3 existing enemies · [spec](mechanics/058_pond_water_surface.md) · [level](../resources/levels/test_pond_water_surface.tres) · [handler](../scripts/gimmicks/handlers/pond_water_surface_handler.gd) | `NEEDS_PLAYTEST` | 55, 57 (의도적 시각 변형) |
| 59 | 색이 비치는 연못 / 표면 색 반사 | 57번을 재사용하며 주변 색의 발광 같은 번짐을 제한된 색 반사 영역과 알파 합성으로 바꾼다. 기존 테두리와 두 광택 유지. | Modular · 3 existing enemies · [spec](mechanics/059_pond_surface_reflection.md) · [level](../resources/levels/test_pond_surface_reflection.tres) · [handler](../scripts/gimmicks/handlers/pond_surface_reflection_handler.gd) | `NEEDS_PLAYTEST` | 57, 58 (의도적 시각 변형) |
| 60 | 말랑한 연못 | 59번 기반. 공식 QuarkPhysics 소프트바디: 독립 외곽 입자 12개와 스프링 30개, 변형 콜라이더/GPU 표면 연결. 추가 감쇠·반동 제한 제거, 엔진 파라미터 사용. 기존 6점 XPBD와 비교 가능. 정지 접촉 수면 개선 필요. | Modular · 3 existing enemies · [spec](mechanics/060_soft_pond.md) · [level](../resources/levels/test_soft_pond.tres) · [handler](../scripts/gimmicks/handlers/soft_pond_handler.gd) | `NEEDS_PLAYTEST` | 59 (기반), 5 (크기 조정과 달리 탄성 접촉) |
| 61 | 탱글한 연못 | 이전 6점 XPBD 복원 비교 스테이지. 수치 반복 계산을 별도 C++ 확장으로 최적화. 저장된 여유 원 반경과 64px 칸으로 후보 검색, 화면 메시를 유지하며 충돌 외곽 점을 절반으로 샘플링. 윤곽 메시에서 반사 합성, 화면 좌표 격자로 인접 반사 검색. 60번 Quark 유지. | Modular · 3 existing enemies · [spec](mechanics/061_native_xpbd_pond.md) · [level](../resources/levels/test_native_xpbd_pond.tres) · [handler](../scripts/gimmicks/handlers/native_xpbd_pond_handler.gd) | `NEEDS_PLAYTEST` | 60 (사용자 요청 비교), 59 (렌더링 기반) |
| 62 | 동글한 연못 | 59번 강체·상향 방향 발사 재사용. 공별 6점 와핑에서 원 기준 접촉 키포인트만 맞추고 벽 키포인트를 제한. 윤곽 반복 검사 없이 고정 충돌체·통합 반사 유지. 원본 컷아웃 주인공을 63번 대비 1.17배로 표시하고 발끝을 맞추며 흰 외곽선·안티앨리어싱을 적용한다. | Modular · 3 existing enemies · [spec](mechanics/062_circle_xpbd_pond.md) · [level](../resources/levels/test_circle_xpbd_pond.tres) | `NEEDS_PLAYTEST` | 61 (사용자 요청 비교) |

| 63 | 모양대로 연못 | 62번 비교 변형. 하트·별만 각 24점 단일 볼록 폴리곤으로 근사하고 나머지 도형은 유지. 모든 충돌체를 5% 확대하며 62번의 6점 와핑·공 단위 필터를 재사용하고 접촉 위치·발사 가이드에 반영한다. 62·63번은 원본 컷아웃 주인공(아가미 ±12°)으로 표시하며 기존 그림 높이·발끝을 맞춘다. | Modular · 3 existing enemies · [spec](mechanics/063_compound_pond.md) · [level](../resources/levels/test_compound_pond.tres) · [handler](../scripts/gimmicks/handlers/compound_pond_handler.gd) | `NEEDS_PLAYTEST` | 62 (사용자 요청 비교), 60–61 |
| 62 | 동글한 연못 | 59번 강체·상향 방향 발사 재사용. 공별 6점 와핑에서 원 기준 접촉 키포인트만 맞추고 벽 키포인트를 제한. 윤곽 반복 검사 없이 고정 충돌체·통합 반사 유지. | Modular · 3 existing enemies · [spec](mechanics/062_circle_xpbd_pond.md) · [level](../resources/levels/test_circle_xpbd_pond.tres) | `NEEDS_PLAYTEST` | 61 (사용자 요청 비교) |
| 63 | 연못 진형 실험 | 62번 수조 위 아군 1명·적 2열. 착지와 마지막 합성 후 0.8초에 결산하고, 수조를 잠시 멈춰 합성 결과 공의 레이저로 지정한 적을 집중 공격한다. 처치 초과 피해의 샷건 연쇄와 늦은 합성의 다음 턴 이월을 시험한다. | Modular · [spec](mechanics/063_pond_formation.md) · [level](../resources/levels/test_pond_formation.tres) · [handler](../scripts/gimmicks/handlers/pond_formation_handler.gd) | `NEEDS_PLAYTEST` | 62 (수조 기반), 56 (카드 재사용) |

| 64 | 소프트바디 연못 | 62번 비교판. 기존 QuarkPhysics의 독립 외곽 입자 16개로 실제 충돌과 그림을 함께 변형한다. 표정 분리·컷아웃 주인공·62번 반사 설정 재사용. 2026-11-25 요청으로 1~5 보드에도 공유(변형 7%, SDF 가림, 생성 선폭 3px). 미지원 환경은 실제 XPBD 대체. | Modular · 3 existing enemies · [spec](mechanics/064_deformable_pond.md) · [level](../resources/levels/test_deformable_pond.tres) · [handler](../scripts/gimmicks/handlers/deformable_pond_handler.gd) | `NEEDS_PLAYTEST` | 60·61 (물리 재사용), 62 (사용자 요청 비교) |

| 67 | 빙결 보스 전투 실험 | 설인 3종 개별 전투. 소형·거대·연속 빙결을 시험하며 내구도 0인 얼음은 폭발 시 보스에게 역류한다. | Modular · [spec](mechanics/067_ice_boss_experiment.md) · [level](../resources/levels/test_ice_boss_experiment.tres) | `NEEDS_PLAYTEST` | 02, 63, 거울 보스 |

| 68 | 일반 몬스터 전투 실험 | 1번 슬라임 단독 전투. 몬스터별 카운터와 몸통 박치기를 63번 대상 지정·초과 피해 산탄에 연결한다. | Modular · [spec](mechanics/068_normal_monster_experiment.md) · [level](../resources/levels/test_normal_monster_experiment.tres) | `NEEDS_PLAYTEST` | 63, 67 |

| 69 | 얼음 동굴 (로그라이크) | 63번 진형과 증강으로 일반 몬스터 4웨이브와 빙결 예티를 연속 진행한다. | Modular · [spec](mechanics/069_ice_cave_roguelike.md) · [level](../resources/levels/test_ice_cave_roguelike.tres) | `NEEDS_PLAYTEST` | 63, 67, 68 |


## Non-numbered systems that block duplicates


| System | Confirmed current scope | Status | Duplicate risk |
|---|---|---|---|
| Normal enemy attack | Countdown in completed player drops, then direct player damage | `NEEDS_PLAYTEST` | Any “attack every N drops” mechanic needs an additional decision layer |
| Ice | Campaign level 2 telegraphs targets one completed player turn before freezing; frozen balls cannot merge and all ice loses 1 durability per normal merge | `NEEDS_PLAYTEST` | Ball lock, static obstacle, telegraphed target response, global merge-count damage |
| Ingestion | Campaign level 3 marks and swallows the highest-stage ball; durability can interrupt and return it to the queue. Recovery heals, launch deals direct damage, and the boss alternates both without normal attacks. | `NEEDS_PLAYTEST` | Ball capture, telegraphed targeting, durability shield, queue insertion, success heal/direct damage |
| Danger line | 1.2 s drop grace and 0.8 s overflow; short forced-movement suppression is available | `NEEDS_PLAYTEST` | Any height, compression, rising floor, or forced-physics mechanic |
| Player Weakness skill | Player-owned normal merges charge by result `merge_score`; at 300 the player adds 2 turns to the same ×1.3 Weakness used by ingestion interruption | `NEEDS_PLAYTEST` · [contract](mechanics/player_weakness_skill.md) | Any player gauge, active skill, persistent charge, or generic incoming-damage debuff |

## Validation history and gaps

- 2026-11-24: Stage 64 added as the user-requested actual soft-body comparison. Six dedicated scripts passed syntax checks. Scoped MCP confirmed native 16-particle bodies, approximately 10.5% peak edge strain in one ceiling-shot fixture, normal 4+4→5 merge, next-drop readiness, cleanup restoration, and no runtime errors. Real XPBD fallback not exercised; crowded-board behavior and gameplay remain NEEDS_PLAYTEST.
- 2026-11-24: Stage 64 now uses opt-in native centroid/max-radius grid search, squared-distance rejection, and live skin-inclusive secondary bounds. Windows x86_64 release DLL rebuilt. In scoped 20/40-ball snapshots, brute-force native contact comparison reported zero omitted contact pairs; 5-second timings and limitations are recorded in the stage spec. Merge/next-drop and scene re-entry passed; gameplay remains NEEDS_PLAYTEST.
- 2026-11-24: Stage 64 defers visual uniforms to once per rendered frame and batches particle reads/deformation limits/velocities in native code. Fixed 40-ball same-session profiling: 10.39→10.88→12.61 FPS (baseline/render-only/combined). Native parity, zero omitted contact pairs, merge/next-drop, and scoped syntax checks passed. Gameplay remains NEEDS_PLAYTEST.
- 2026-11-24: Stage 64 heart/star now use 16 boundary particles sampled from their actual concave shell masks. Scoped polygon validity, debug alignment, individual launches/landing/next-drop, and syntax checks passed. Native physical outline preserves notches; Godot guide query remains a convex approximation. NEEDS_PLAYTEST.
- 2026-11-24: Stage 64 limits particle deviation to 15% radius and reuses stage 62 ownership masking plus colored/white antialiased cut borders through its own adapter. Scoped shader/overlap capture, native build, syntax, heart merge/next-drop and re-entry checks passed. NEEDS_PLAYTEST.
- 2026-11-24: Stage 64 caches face shaders, removes temporary six-point registration and pools complete same-stage balls/visuals/native bodies. Generic optional lifecycle providers keep ordinary allocation as the default. Scoped identity/reset/board-clear/merge/input/re-entry checks passed; 3 burst-test worst wall intervals 49.14/33.74/28.70ms. NEEDS_PLAYTEST.
- 2026-11-24: Shared ball glow now uses a single GPU quad; stage 64 merge bursts use a pooled MultiMesh with GPU animation/SDF shapes. Scoped shader/render/merge/expiry/capacity checks passed; 3 burst-test worst wall intervals 27.50/17.90/18.75ms. NEEDS_PLAYTEST.

- 2026-11-23: Stage 62 splits the axolotl head and facial-feature residual into separate shader layers. Facial strain defaults to 15%, adjustable from 0 to 100%; shell/physics/merge geometry stays unchanged. Scoped script checks and runtime slider/material checks passed without logged errors. Skin reconstruction and animation appearance remain NEEDS_PLAYTEST.

- 2026-11-23: Stage 62 adds a toggleable alpha-silhouette contact anchor correction, capped per ball at 8% radius or 12 board pixels. Existing six-control visual warp and physical colliders remain; stage 63 does not opt in. Five scripts passed scoped syntax validation; a heart/star runtime probe confirmed toggle behavior, capped anchors, and no errors. Appearance in motion remains NEEDS_PLAYTEST.

- 2026-11-23: Stage 62 adds visual-only ball silhouette ownership masking to prevent rear balls showing through front transparent shells while preserving background transparency. Two scripts passed scoped validation; a two-ball overlap render was checked without new shader errors. Performance and boundary quality remain NEEDS_PLAYTEST.

- 2026-11-23: Directional mirror room adds a black reflected-velocity guide and launches its response with the player's recorded `(-vx, vy)`, through the existing directional flight controller. Guide prediction reuses actual-hitbox sweeps, capped around 30Hz while aiming. Five changed scripts, stage-5/62 preloads and four reflection-invariant cases passed scoped checks; `NEEDS_PLAYTEST`.

- 2026-11-23: Stage 62 warped contact now notifies first landing before requesting a merge, matching native contact ordering and preventing an unlanded source from disappearing while the next drop stays locked. Scoped syntax validation only; user replay pending.

- 2026-11-23: Stage 62 adds spatial-grid merge candidate checks within fixed 1.28x ball radii, followed by intersection/containment of warped collision-hull outlines. Existing native merges remain; no final warp cap is added. Stage 63 leaves this opt-in disabled. Three changed/new scripts passed scoped Godot syntax validation; NEEDS_PLAYTEST.

- 2026-11-23: Otter sibling reentry destinations are planned jointly with collision-envelope radii plus a 24px gap, preserving left/right order. Large pairs stagger vertically when needed. Fishing trajectories remain unchanged. Scoped syntax/stage preload checks and 10 analytical placement cases passed; subsequent physical motion and appearance remain `NEEDS_PLAYTEST`.

- 2026-11-23: Otter split-child reentry now shares the toad ingestion-return position selection and animated arc (0.58s, scale recovery, rotation, then 35px/s downward velocity), replacing its separate straight return. Existing handler-owned cleanup/merge reservation retained. Three changed scripts and stage-3 preload passed scoped validation; appearance remains `NEEDS_PLAYTEST`.

- 2026-11-23: User-requested otter split lifts outside the tank above its ceiling, then returns children through a collision-free presentation before restoring normal upward board physics. Includes double/cascade paths and cleanup; board warp pauses only for marked presentation balls. Three changed scripts and stage-3 Resource preload passed scoped validation. `NEEDS_PLAYTEST`.

- 2026-11-23: User-requested campaign 1–5 migration now includes stage 62's directional upward launch, gravity, side reflections, collision guide, ceiling/lower Danger Line and cutout player. Existing enemy mechanics remain composed independently; mirror/ingestion entry positions and stage-1 instructions follow the migrated board. Six changed scripts and all five level preloads passed scoped validation. Original and visual-only backups retained; `NEEDS_PLAYTEST`.

- 2026-11-22: Stage 62 main highlight width scale raised from 0.75 to 1.0 to remove elliptical compression; secondary already uses circular normal-space alignment. Scoped static check only; NEEDS_PLAYTEST.

- 2026-11-22: Campaign 1–5 opt into stage 62's existing reflection/warp presentation through an optional board scene, independently of enemy handlers. Original level Resources and bridge scripts saved under `backups/campaign_before_stage62_visuals_2026-11-22/`. Existing downward drops and combat rules retained; no alpha-contour merge detector. Four scripts and the scene passed scoped syntax checks; `NEEDS_PLAYTEST`. See `campaign_pond_ball_visuals.md`.

- 2026-11-22: Stage 62 uses a large main surface highlight (2.67 degrees) and a smaller secondary (1.5 degrees, strength 0.75), separated by 30 degrees on the same side, and removes the stage-8-only size reduction. Both normal-space highlights scale with the ball surface. The formation experiment shares this rendering Resource. Scoped Resource/static checks only; appearance remains NEEDS_PLAYTEST.

- 2026-10-05: stage 57 received scoped script/Resource loading and visible/test catalog-reference checks. It reuses stage 55 as a visual comparison; rendered appearance and performance remain `NEEDS_PLAYTEST`.
- 2026-10-05: stage 57 now uses 11 prebuilt sprite-silhouette meshes with surface normals. Scoped checks confirmed contour containment, unit normals, shared generation cache and script loading; rendered appearance and performance remain untested.
- 2026-10-05: mechanic 56 received scoped Godot script compilation and its own level Resource/catalog-reference checks only. No battle was instantiated; gameplay and balance remain untested.
- Mechanic 1 previously produced reported parse and cleanup errors during user testing. The current source contains the type annotations and NodePath handling added in response, but no completed replay confirmation is recorded here. It remains `NEEDS_PLAYTEST`.
- `automated_smoke_level_paths` currently lists only mechanics 1–20. This is registration metadata, not evidence that those smoke tests ran or passed.
- Mechanics 21–30 are legacy one-enemy levels and are absent from that smoke list.
- Mechanics 31–50 have modular three-enemy Resources and handlers. Their presence is statically confirmed; gameplay completion is not.
- The legacy handler still contains compatibility branches for 31–33, but the currently registered 31–33 Resources explicitly select the modular handlers. The modular path is their active evidence.
- No repository-local detailed behavioral-contract files were found for historical mechanics 1–42. This registry does not fabricate missing intent. Mechanics 43–50 have lightweight prototype contracts under `docs/mechanics/`.

- 2026-11-13: Stage 62 compact gloss now uses an analytic normal/light shader with the previous sprite footprint and cage attachment. NEEDS_PLAYTEST; Godot executable unavailable for scoped compilation.

- 2026-11-13: Stage 62 supersedes attached compact gloss with its existing surface-normal highlight and per-tick world-light conversion. No mechanic or physics rule change; NEEDS_PLAYTEST.

- 2026-11-13: Stage 63 adds isolated silhouette-fitted compound circles and 12-control shape-contact warp. Seven new scripts and new Resource preloads passed scoped Godot syntax checks; profile connectivity/alpha containment and visible/test registration checks passed. No gameplay run; NEEDS_PLAYTEST.

- 2026-11-14: Following reported instability, stage 63 now inherits 62's six-control/four-direction visual warp and body-level filtering directly. Only anchor positions follow installed shapes. Heart/star compound circles and 5% collider expansion remain. Scoped syntax/preload checks passed; user replay pending.

- 2026-11-14: User requested single convex silhouette polygons after trembling in the circle experiment. Stage 63 now uses one 24-vertex convex polygon each for heart/star, intentionally filling concave valleys. The 1.05 collider scale and inherited 62 warp remain; face support points follow actual contact positions. Scoped syntax/convexity checks only; NEEDS_PLAYTEST.

- 2026-11-14: Stage 63 retains previously observed visual contacts by actual convex-shape distance (0.5px release gap), independently of transient native reports. No time-based sticking or physical changes; stage 62 untouched. Scoped syntax checks and 13 geometry-only analytical cases passed; visible stability needs user replay.

- 2026-11-17: Stage 62 added to the explicit release_web catalog (campaign 1–5 plus 62). Published on existing GitHub Pages; browser verified menu 6/6, stage entry, cutout player and upward ball launch with no new console errors. Full gameplay/mobile performance remain NEEDS_PLAYTEST. Deployment: WEB_DEPLOYMENT.md.

- 070. 호박빛 벌집 — 신규 창벌·풍뎅이, 5웨이브, 9종 증강 후보, 강화 빙결 보스. [기획과 배치](mechanics/070_amber_hive.md). NEEDS_PLAYTEST.
- 071. 물에 잠긴 종루 — 교차 공격과 빙결 보스. [웨이브 구성](mechanics/071_drowned_belfry.md). NEEDS_PLAYTEST.
- 072. 반딧갓 온실 — 동시 공격과 후열 회복. [웨이브 구성](mechanics/072_glowcap_house.md). NEEDS_PLAYTEST.
