class_name NonameMatchKernel
extends RefCounted
## Deterministic common card rules; mode setup and terminal rules are kept separate. No scene, I/O, timers, or JS.

const C := preload("res://content/identity_catalog.gd")
const Rng := preload("res://rules/match_rng.gd")
const Sup := preload("res://rules/pc_native_1v1_match.gd")
const DSkills := preload("res://rules/pc_native_1v1_skills.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Skills := preload("res://rules/identity_skill_windows.gd")
const M := preload("res://content/identity_military_deck.gd")
const Army := preload("res://content/pc_military_identity.gd")
const LordFirst := preload("res://rules/army_lord_first.gd")
const HeroBatch := preload("res://content/pc_hero_batch01.gd")
const NativeHero := preload("res://rules/pc_native_hero_rules.gd")
const Pindian := preload("res://rules/pc_native_pindian.gd")
const NativeBattle := preload("res://rules/pc_native_battle_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const DeckOrder := preload("res://content/pc_deck_order.gd")
const NativeReaction := preload("res://rules/pc_native_reaction_rules.gd")
const NativeTurn := preload("res://rules/pc_native_turn_rules.gd")
const NativeCard := preload("res://rules/pc_native_card_skill_rules.gd")
const Avatar := preload("res://rules/pc_native_avatar_rules.gd")
const Bluff := preload("res://rules/pc_native_guhuo_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Cycle := preload("res://rules/pc_native_cycle_rules.gd")
const Restrict := preload("res://rules/pc_native_restriction_rules.gd")
const Second := preload("res://rules/pc_native_batch02_rules.gd")
const SecondBoard := preload("res://rules/pc_native_batch02_board_rules.gd")
const Charge := preload("res://rules/pc_native_charge_rules.gd")
const ZhouFei := preload("res://rules/pc_native_jie_zhoufei_rules.gd")
const YanYan := preload("res://rules/pc_native_jie_yanyan_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const ShiAttack := preload("res://rules/pc_native_shi_attack_rules.gd")
const Yu := preload("res://rules/pc_native_shi_yuji_rules.gd")
const WeiYan := preload("res://rules/pc_native_shi_weiyan_rules.gd")
const Yang := preload("res://rules/pc_native_shi_yanghong_rules.gd")
const Lu := preload("res://rules/pc_native_shi_luyusheng_rules.gd")
const Tian := preload("res://rules/pc_native_shi_tianfeng_rules.gd")
const Huang := preload("res://rules/pc_native_shi_huangzu_rules.gd")
const Guo := preload("res://rules/pc_native_shi_guoyuan_rules.gd")
const Zhang := preload("res://rules/pc_native_shi_zhangyan_rules.gd")
const Lusu := preload("res://rules/pc_native_shi_lusu_rules.gd")
const Sun := preload("res://rules/pc_native_shi_sunjun_rules.gd")
const Xin := preload("res://rules/pc_native_shi_xinxianying_rules.gd")
const Chen := preload("res://rules/pc_native_shi_chenzhi_rules.gd")
const Huan := preload("res://rules/pc_native_shi_huanjie_rules.gd")
const Deng := preload("res://rules/pc_native_shi_dengai_rules.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const Zhong := preload("res://rules/pc_native_shi_zhonghui_rules.gd")
const SunChen := preload("res://rules/pc_native_shi_sunchen_rules.gd")
const Cheng := preload("res://rules/pc_native_shi_chengpu_rules.gd")
const Cao := preload("res://rules/pc_native_shi_caozhen_rules.gd")
const ChenQun := preload("res://rules/pc_native_shi_chenqun_rules.gd")
const Zhou := preload("res://rules/pc_native_shi_zhouyu_rules.gd")
const MouTong := preload("res://rules/pc_native_mougong_tong_rules.gd")
const MouStrategy := preload("res://rules/pc_native_mougong_strategy_rules.gd")
const MouShu := preload("res://rules/pc_native_mougong_shu_rules.gd")
const MouWei := preload("res://rules/pc_native_mougong_caopi_rules.gd")
const MouArcher := preload("res://rules/pc_native_mougong_archer_rules.gd")
const MouArmor := preload("res://rules/pc_native_mougong_armor_rules.gd")
const MouDisclose := preload("res://rules/pc_native_mougong_disclose_rules.gd")
const MouGovern := preload("res://rules/pc_native_mougong_govern_rules.gd")
const MouRenQi := preload("res://rules/pc_native_mougong_renqi_rules.gd")
const MouDaobing := preload("res://rules/pc_native_mougong_daobing_rules.gd")
const MouDaqiao := preload("res://rules/pc_native_mougong_daqiao_rules.gd")
const MouLiuBei := preload("res://rules/pc_native_mougong_liubei_rules.gd")
const MouYangWei := preload("res://rules/pc_native_mougong_yangwei_rules.gd")
const MouXunYu := preload("res://rules/pc_native_mougong_xunyu_rules.gd")
const MouZhuge := preload("res://rules/pc_native_mougong_zhugeliang_rules.gd")
const MouPhases := preload("res://rules/pc_native_mougong_phase_rules.gd")
const MouStrike := preload("res://rules/pc_native_mougong_strike_rules.gd")
const MouBonds := preload("res://rules/pc_native_mougong_commitment_rules.gd")
const Divine := preload("res://rules/pc_native_divine_rules.gd")
const DivineRage := preload("res://rules/pc_native_divine_rage_rules.gd")
const Dragon := preload("res://rules/pc_native_divine_dragon_rules.gd")
const DivineAwake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const DivineCourt := preload("res://rules/pc_native_divine_court_rules.gd")
const Diplomacy := preload("res://rules/pc_native_divine_diplomacy_rules.gd")
const Campaign := preload("res://rules/pc_native_divine_campaign_rules.gd")
const Raiders := preload("res://rules/pc_native_divine_raiders_rules.gd")
const Tempest := preload("res://rules/pc_native_divine_tempest_rules.gd")
const ShanLi := preload("res://rules/pc_native_shanli_rules.gd")
const Wind := preload("res://rules/pc_native_yufeng_rules.gd")
const Book := preload("res://rules/pc_native_zhengjing_rules.gd")
const Majun := preload("res://rules/pc_native_majun_rules.gd")
const ShanJia := preload("res://rules/pc_native_shanjia_rules.gd")
const SPStrike := preload("res://rules/pc_native_sp_strike_rules.gd")
const SPExchange := preload("res://rules/pc_native_sp_exchange_rules.gd")
const SPVitals := preload("res://rules/pc_native_sp_vitals_rules.gd")
const SPContest := preload("res://rules/pc_native_sp_contest_rules.gd")
const SPHand := preload("res://rules/pc_native_sp_hand_rules.gd")
const SPStock := preload("res://rules/pc_native_sp_stock_rules.gd")
const SPBlood := preload("res://rules/pc_native_sp_blood_rules.gd")
const SPTempo := preload("res://rules/pc_native_sp_tempo_rules.gd")
const SPJudge := preload("res://rules/pc_native_sp_judgment_rules.gd")
const SPTalisman := preload("res://rules/pc_native_sp_talisman_rules.gd")
const SPAccord := preload("res://rules/pc_native_sp_accord_rules.gd")
const SPRaid := preload("res://rules/pc_native_sp_raid_rules.gd")
const SPParcel := preload("res://rules/pc_native_sp_parcel_rules.gd")
const SPMomentum := preload("res://rules/pc_native_sp_momentum_rules.gd")
const YJHand := preload("res://rules/pc_native_yijiang_hand_rules.gd")
const Letter4 := preload("res://rules/pc_native_sp4_secret_letter.gd")
const Testimony4 := preload("res://rules/pc_native_jsrg_testimony.gd")
const Book4 := preload("res://rules/pc_native_sp4_strategy_book.gd")
const Slander4 := preload("res://rules/pc_native_sp4_slander.gd")
const Commission4 := preload("res://rules/pc_native_sp4_commissions.gd")
const Seal4 := preload("res://rules/pc_native_sp4_seals.gd")
const Stupa4 := preload("res://rules/pc_native_sp4_stupa.gd")
const Merit4 := preload("res://rules/pc_native_jsrg_merit.gd")
const Diligence5 := preload("res://rules/pc_native_zhi_diligence.gd")
const Strings5 := preload("res://rules/pc_native_yj5_strings.gd")
const Debate5 := preload("res://rules/pc_native_yj5_debate.gd")
const Fortune5 := preload("res://rules/pc_native_yj5_fortune.gd")
const Xue5 := preload("res://rules/pc_native_yj5_admonition.gd")
const House5 := preload("res://rules/pc_native_yj5_household.gd")
const Books5 := preload("res://rules/pc_native_yj5_books.gd")
const Phases5 := preload("res://rules/pc_native_jie5_phases.gd")
const Ordinance5 := preload("res://rules/pc_native_zhi_ordinances.gd")
const Advisers5 := preload("res://rules/pc_native_zhi_counsel.gd")
const Life5 := preload("res://rules/pc_native_zhi_lifesaving.gd")
const Res5 := preload("res://rules/pc_native_zhi_reserves.gd")
const Drill6 := preload("res://rules/pc_native_zhi_drill.gd")
const Parley7 := preload("res://rules/pc_native_zhi_deliberation.gd")
const Vanguard7 := preload("res://rules/pc_native_zhi_vanguard.gd")
const Wild7 := preload("res://rules/pc_native_zhi_flower.gd")
const Envoy8 := preload("res://rules/pc_native_zhi_envoys.gd")
const Appraise8 := preload("res://rules/pc_native_zhi_appraisal.gd")
const Pursuit8 := preload("res://rules/pc_native_zhi_pursuit.gd")
const Mission8 := preload("res://rules/pc_native_zhi_huntsman.gd")
const Star10 := preload("res://rules/pc_native_star_vanguard.gd")
const Bells10 := preload("res://rules/pc_native_star_bells.gd")
const Post9 := preload("res://rules/pc_native_zhi_guardpost.gd")
const Jewels9 := preload("res://rules/pc_native_zhi_heirloom.gd")
const Province9 := preload("res://rules/pc_native_zhi_province.gd")
const Wang11 := preload("res://rules/pc_native_star_wanglang.gd")
const Dong11 := preload("res://rules/pc_native_star_dongzhuo.gd")
const Fa11 := preload("res://rules/pc_native_star_fazheng.gd")
const Front12 := preload("res://rules/pc_native_xinghe_front.gd")
const Min12 := preload("res://rules/pc_native_xinghe_ministers.gd")
const Fields18 := preload("res://rules/pc_native_jie5_fields.gd")
const Sima22 := preload("res://rules/pc_native_jsrg_sima_zhao.gd")
const Ben21 := preload("res://rules/pc_native_jie5_benxi.gd")
const Forecast20 := preload("res://rules/pc_native_jie5_forecast.gd")
const Council19 := preload("res://rules/pc_native_jie5_council.gd")
const Household19 := preload("res://rules/pc_native_jie5_household.gd")
const Van18 := preload("res://rules/pc_native_jie5_vanguard.gd")
const Battle17 := preload("res://rules/pc_native_jie5_battle.gd")
const Plans17 := preload("res://rules/pc_native_jie5_plans.gd")
const Hand16 := preload("res://rules/pc_native_jie5_hand_table.gd")
const Cao15 := preload("res://rules/pc_native_caomao.gd")
const Turns14 := preload("res://rules/pc_native_jie_yj_turns.gd")
const Zhou13 := preload("res://rules/pc_native_sima_zhou.gd")
const Martial13 := preload("res://rules/pc_native_jie_yj_martial.gd")
const Wen12 := preload("res://rules/pc_native_xinghe_wenqin.gd")
const Frontier11 := preload("res://rules/pc_native_star_frontiers.gd")
const Wen9 := preload("res://rules/pc_native_zhi_wenyang.gd")
const Regent9 := preload("res://rules/pc_native_zhi_regent.gd")
const Command6 := preload("res://rules/pc_native_zhi_command.gd")
const Conduct6 := preload("res://rules/pc_native_zhi_conduct.gd")
const Ren5 := preload("res://rules/pc_native_zhi_benevolence.gd")
const Gifts5 := preload("res://rules/pc_native_zhi_gifts.gd")
const Oath5 := preload("res://rules/pc_native_zhi_oath.gd")
const Court5 := preload("res://rules/pc_native_zhi_court.gd")
const Transforms5 := preload("res://rules/pc_native_zhi_transforms.gd")
const Pact5 := preload("res://rules/pc_native_zhi_pact.gd")
const Gold4 := preload("res://rules/pc_native_sp4_gold.gd")
const Orders4 := preload("res://rules/pc_native_yj4_emergency_orders.gd")
const Design4 := preload("res://rules/pc_native_yj4_designations.gd")
const Records4 := preload("res://rules/pc_native_sp4_council_records.gd")
const Round4 := preload("res://rules/pc_native_batch04_round_campaign.gd")
const Decree4 := preload("res://rules/pc_native_sp4_decrees.gd")
const Mobil4 := preload("res://rules/pc_native_batch04_mobilization.gd")
const FieldCards4 := preload("res://rules/pc_native_yijiang_field_cards.gd")
const Front4 := preload("res://rules/pc_native_batch04_frontline.gd")
const Classics4 := preload("res://rules/pc_native_sp4_classics.gd")
const Rulers4 := preload("res://rules/pc_native_yijiang_rulers.gd")
const Contest4 := preload("res://rules/pc_native_yijiang_contests.gd")
const Gate4 := preload("res://rules/pc_native_batch04_phase_gates.gd")
const Gift4 := preload("res://rules/pc_native_batch04_gifts.gd")
const Challenge4 := preload("res://rules/pc_native_sp4_challenges.gd")
const Strat4 := preload("res://rules/pc_native_batch04_stratagems.gd")
const Mission4 := preload("res://rules/pc_native_sp4_mission.gd")
const War4 := preload("res://rules/pc_native_sp4_battle.gd")
const Deck4 := preload("res://rules/pc_native_sp4_deck_skills.gd")
const Judges4 := preload("res://rules/pc_native_yijiang_judges.gd")
const Counsel4 := preload("res://rules/pc_native_yijiang_counsellors.gd")
const Sha4 := preload("res://rules/pc_native_batch04_sha_windows.gd")
const Supply4 := preload("res://rules/pc_native_yijiang_supply_rules.gd")
const Handplay4 := preload("res://rules/pc_native_yijiang_handplay_rules.gd")
const Court4 := preload("res://rules/pc_native_jsrg_court.gd")
const Debate4 := preload("res://rules/pc_native_jsrg_debate.gd")
const Piles4 := preload("res://rules/pc_native_batch04_piles.gd")
const Fu4 := preload("res://rules/pc_native_sp4_fuqian.gd")
const Bureau4 := preload("res://rules/pc_native_sp4_bureau_rules.gd")
const YJSeal := preload("res://rules/pc_native_yijiang_sealed_rules.gd")
const YJField := preload("res://rules/pc_native_yijiang_field_rules.gd")
const YJDraw := preload("res://rules/pc_native_yijiang_draw_rules.gd")
const Omens4 := preload("res://rules/pc_native_sp4_omens.gd")
const SPFour := preload("res://rules/pc_native_sp4_command_rules.gd")
const SPTactics := preload("res://rules/pc_native_sp_tactics_rules.gd")
const SPSupply := preload("res://rules/pc_native_sp_supply_rules.gd")
const SPWard := preload("res://rules/pc_native_sp_ward_rules.gd")
const SPLegacy := preload("res://rules/pc_native_sp_legacy_rules.gd")
const SPField := preload("res://rules/pc_native_sp_field_rules.gd")
const SPChambers := preload("res://rules/pc_native_sp_chambers_rules.gd")
const SPPolicy := preload("res://rules/pc_native_sp_policy_rules.gd")
const SPLinks := preload("res://rules/pc_native_sp_link_rules.gd")
const SPEdict := preload("res://rules/pc_native_sp_edict_rules.gd")
const SPTargets := preload("res://rules/pc_native_sp_targets_rules.gd")
const SPRecon := preload("res://rules/pc_native_sp_recon_rules.gd")
const SPPosts := preload("res://rules/pc_native_sp_posts_rules.gd")
const SPPhase := preload("res://rules/pc_native_sp_phase_rules.gd")
const SPView := preload("res://rules/pc_native_sp_view_as_rules.gd")
const SPGrant := preload("res://rules/pc_native_sp_grant_rules.gd")
const SPKin := preload("res://rules/pc_native_sp_kinship_rules.gd")
const SPTrial := preload("res://rules/pc_native_sp_trial_rules.gd")
const SPCharge := preload("res://rules/pc_native_sp_chargeback_rules.gd")
const JiTrio := preload("res://rules/pc_native_ji_trio_rules.gd")
const SPSchemes := preload("res://rules/pc_native_sp_schemes_rules.gd")
const Pang := preload("res://rules/pc_native_sp_pingcai_rules.gd")
const Court := preload("res://rules/pc_native_ten_attendants.gd")
const Att := preload("res://rules/pc_native_attendant_skills.gd")
const Morph := preload("res://rules/pc_native_attendant_forms.gd")
const Dress := preload("res://rules/pc_native_cuifu_rules.gd")
const Hanhua := preload("res://rules/pc_native_sunhanhua_rules.gd")
const Foundry := preload("res://rules/pc_native_sp_foundry_rules.gd")
const Counsel := preload("res://rules/pc_native_you_counsel_rules.gd")
const MouFlow := preload("res://rules/pc_native_mougong_movement_rules.gd")
const MouJia := preload("res://rules/pc_native_mougong_jiaxu_rules.gd")
const MouDeck := preload("res://rules/pc_native_mougong_deck_rules.gd")
const MouMarks := preload("res://rules/pc_native_mougong_tianxiang_qingjian_rules.gd")
const MouElite := preload("res://rules/pc_native_mougong_sunce_zhurong_rules.gd")
const MouCoop := preload("res://rules/pc_native_mougong_cooperation_rules.gd")
const MouMartial := preload("res://rules/pc_native_mougong_martial_rules.gd")
const MouCrowd := preload("res://rules/pc_native_mougong_crowd_rules.gd")
const MouJiang := preload("res://rules/pc_native_mougong_jiangwei_rules.gd")
const MouShang := preload("res://rules/pc_native_mougong_shangxiang_rules.gd")
const MouGan := preload("res://rules/pc_native_mougong_ganning_rules.gd")
const Qiao := preload("res://rules/pc_native_shi_xiaoqiao_rules.gd")
const HeQi := preload("res://rules/pc_native_shi_heqi_rules.gd")
const Zhao := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const Lords := preload("res://rules/pc_native_lord_rules.gd")
const PackFormat := preload("res://content/data_pack_format.gd")
const PackRules := preload("res://rules/declarative_skills.gd")
const Y := preload("res://content/pc_yongjian.gd")
const Sp := preload("res://rules/pc_special_tricks.gd")
const Yongjian := preload("res://rules/pc_yongjian_cards.gd")
const Gz := preload("res://content/pc_guozhan.gd")
const Sb := preload("res://rules/pc_shibei_rules.gd")
const Shibei := preload("res://content/pc_shibei.gd")
const Country := preload("res://rules/pc_guozhan_rules.gd")
const PracticeData := preload("res://content/pc_country_practice.gd")
const Practice := preload("res://rules/pc_country_practice_rules.gd")
const WeiRules := preload("res://rules/pc_country_wei_rules.gd")
const WeiComplete := preload("res://rules/pc_country_wei_completion_rules.gd")
const Shu := preload("res://rules/pc_country_shu_battle.gd")
const ShuFlow := preload("res://rules/pc_country_shu_flow.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const WuTurn := preload("res://rules/pc_country_wu_turn.gd")
const WuPlay := preload("res://rules/pc_country_wu_play.gd")
const Qun := preload("res://rules/pc_country_qun_state.gd")
const QunPlay := preload("res://rules/pc_country_qun_play.gd")
const QunBattle := preload("res://rules/pc_country_qun_battle.gd")
const Rel := preload("res://rules/pc_guozhan_relic_rules.gd")
const Relics := preload("res://content/pc_guozhan_relics.gd")
const Factions := preload("res://content/pc_guozhan_factions.gd")
const B := C.Buchen
const BC := preload("res://rules/pc_buchen_rules.gd")
const J := C.Junwei
const JW := preload("res://rules/pc_junwei_rules.gd")
const L := C.Lantern
const LR := preload("res://rules/pc_lantern_rules.gd")
const MA := C.Midautumn
const Mid := preload("res://rules/pc_midautumn_rules.gd")
const HS := preload("res://rules/pc_huan_skill_pool.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const A := C.Advanced
const EC := preload("res://rules/pc_event_rules.gd")
const E := C.Events
const CV := preload("res://rules/pc_card_variant_rules.gd")
const V := C.Variants
const Fac := preload("res://rules/pc_guozhan_faction_rules.gd")
const MAX_TURNS := 240
const MAX_EVENTS := 128
const REPLAY_LIMIT := 12000
const SEATS := 4

var _rng: RefCounted
var _seed: int
var _hero: String
var _setup: Dictionary = {}
var _duel_setup: Dictionary = {}
var _one: Sup.L
var _one_input:Dictionary={}
var _one_state:Dictionary={}
var _opening_redraw := "disabled"
var _pc_aoe := false
var _pc_harvest := false
var _pc_taoyuan := false
var _pc_delayed := false
var _pc_supply := false
var _pc_lightning := false
var _pc_snatch := false
var _pc_collateral := false
var _pc_fire_attack := false
var _pc_chain := false
var _pc_elemental_sha := false
var _pc_wine := false
var _pc_military := false
var _pc_skills := false
var _pc_card_rules := false
var _pc_packs := false
var _pc_yongjian := false
var _pc_special := false
var _pc_guozhan := false
var _pcgz := false
var _practice_ruleset := PracticeData.RULESET
var _gz_fierce := false
var _wei: Dictionary = {}
var _shu: Dictionary = {}
var _wu: Dictionary = {}
var _qun: Dictionary = {}
var _practice: Dictionary = {}
var _pc_shibei := false
var _pc_relics := false
var _pc_factions := false
var _pc_junwei := false
var _jw_pearl_pending: Array[int] = []
var _variant := ""
var _advanced := false
var _cv_prepared_turn := 0
var _ma: Dictionary = {}
var _removed: Array[int] = []
var _rel: Dictionary = {}
var _rel_losses: Array[int] = []
var _sb: Dictionary = {}
var _gz_start_seat := -1
var _gz_first_reveal := false
var _yj_moves: Array[Dictionary] = []
var _pack_catalog: Dictionary = PackFormat.EMPTY
var _skip_play := false
var _skip_draw := false
var _opening_used := 0
var _seat_count := SEATS
var _military_mode := ""
var _native_hero_rules := false
var _native_hero_revision := ""
# New military matches opt in; the replay reader selects the archived behavior
# before setup. Published cues have sequence numbers, so replaying an older
# recording under a newer public event sequence would invalidate its fingerprint.
const HISTORIC_FORM_RULES := "native-military-forms-1"
const LIVE_TRAIT_RULES := "native-military-forms-2"
const ARMOR_RETRIAL_RULES := "native-military-forms-3"
const CONTESTED_RULES := "native-military-forms-4"
const REACTION_RULES := "native-military-forms-5"
const SUCCESSION_RULES := "native-military-forms-6"
const COMMITTED_PASSIVE_RULES := "native-military-forms-7"
const FORM_RULES := "native-military-forms-8"
const PAIRED_DECLARATION_RULES := "native-military-forms-9"
const MOU_DECLARATION_RULES := "native-military-forms-10"
const SHI_ZHOUYU_FORM_RULES := "native-military-forms-11"
const SHI_WEIYAN_FORM_RULES := "native-military-forms-12"
const SHI_TAISHICI_FORM_RULES := "native-military-forms-13"
const SHI_ZHANLIE_FORM_RULES := "native-military-forms-14"
# Empty for pre-form recordings. Keep the original revision on replay/save.
const STUPA_JIEBIAN_FORM_RULES := "native-military-forms-15"
const CUIFU_XIUGE_FORM_RULES := "native-military-forms-16"
const MOU_LUOSHEN_ANCHOR_RULES := "native-military-forms-17"
const NATIVE_076_CAST_RULES := "native-military-forms-18"
const NATIVE_077_CAST_RULES := "native-military-forms-19"
const NATIVE_078_CAST_RULES := "native-military-forms-20"
const NATIVE_079_CAST_RULES := "native-military-forms-21"
const NATIVE_081_CAST_RULES := "native-military-forms-22"
const NATIVE_082_CAST_RULES := "native-military-forms-23"
const NATIVE_083_CAST_RULES := "native-military-forms-24"
const NATIVE_084_CAST_RULES := "native-military-forms-25"
const NATIVE_086_CAST_RULES := "native-military-forms-26"
const NATIVE_087_CAST_RULES := "native-military-forms-27"
const NATIVE_088_CAST_RULES := "native-military-forms-28"
const NATIVE_089_CAST_RULES := "native-military-forms-29"
const NATIVE_090_CAST_RULES := "native-military-forms-30"
const NATIVE_091_CAST_RULES := "native-military-forms-31"
const NATIVE_092_CAST_RULES := "native-military-forms-32"
const NATIVE_095_CAST_RULES := "native-military-forms-33"
const NATIVE_097_CAST_RULES := "native-military-forms-34"
const NATIVE_099_CAST_RULES := "native-military-forms-35"
const NATIVE_100_CAST_RULES := "native-military-forms-36"
const NATIVE_101_CAST_RULES := "native-military-forms-37"
const NATIVE_102_CAST_RULES := "native-military-forms-38"
const NATIVE_104_CAST_RULES := "native-military-forms-39"
const NATIVE_105_CAST_RULES := "native-military-forms-40"
const NATIVE_106_CAST_RULES := "native-military-forms-41"
const NATIVE_107_CAST_RULES := "native-military-forms-42"
const NATIVE_108_CAST_RULES := "native-military-forms-43"
const NATIVE_109_CAST_RULES := "native-military-forms-44"
const NATIVE_110_CAST_RULES := "native-military-forms-45"
const NATIVE_111_CAST_RULES := "native-military-forms-46"
const NATIVE_112_SHIDI_RULES := "native-military-forms-47"
const NATIVE_113_HAND_EXCHANGE_RULES := "native-military-forms-48"
const NATIVE_114_PHASE_DISCARD_RULES := "native-military-forms-49"
const NATIVE_115_EQUIP_MATERIAL_RULES := "native-military-forms-50"
var _military_form_revision := NATIVE_115_EQUIP_MATERIAL_RULES
# Form 48 inherits the entire 47 feature set. The recorded token stays
# unchanged here so older matches still reproduce their original exchange.
var _compatible_form_revision: String:
	get:
		return NATIVE_112_SHIDI_RULES if _military_form_revision in [NATIVE_113_HAND_EXCHANGE_RULES, NATIVE_114_PHASE_DISCARD_RULES, NATIVE_115_EQUIP_MATERIAL_RULES] else _military_form_revision
# A translated hero's printed skills never change. This is not the live ownership / enabled state.
var _native_printed_skill_keys := {}
var _hero_turn: Dictionary = {}
var _v5_state: Dictionary = {}
# Derived display-only tags from distinct, actual receipt sources. Replay
# rebuilds them by playing commands; they never change gameplay hashes.
var _turn_hand_red_epoch := -1
var _turn_hand_red_tags: Dictionary = {}
# Presentation provenance on a currently applied link. Not a combat/replay state field.
var _native_tingwei_link_sources: Dictionary[int, int] = {}
# Synchronous commit only: retains the judgement's chosen suit while its
# parent verifies the result, without modifying or re-suiting the held card.
var _judgment_commit_id := -1
var _judgment_commit_suit := ""
var _judgment_commit_rank := 0
var _hero_pending: Array[Array] = []
var _hero_extra_origin := -1
var _b32_move_stack: Array[Dictionary] = []
var _hero_hand_losses: Dictionary = {}
var _players: Array[Dictionary] = []
var _cards: Array[Dictionary] = []
var _deck: Array[int] = []
var _discard: Array[int] = []
var _ordering: Array[int] = []
var _harvest: Array[int] = []
var _frames: Array[Dictionary] = []
var _events: Array[Dictionary] = []
# Presentation receipts. Never encode them into commands, public events,
# rule fingerprints, or another seat's hand.
var _hand_move_receipts: Dictionary[int, Dictionary] = {}
var _private_hand_departures: Dictionary[int, int] = {}
var _pending_cast_faces: Dictionary[int, String] = {}
var _public_cast_faces: Dictionary[int, String] = {}
## Presentation facts about use/response faces already revealed to everyone.
## No routing of later private draws, and no contribution to the replay state.
var _shown_routes: Dictionary[int, Dictionary] = {}
var _commands: Array[Dictionary] = []
var _choice: Dictionary = {}
var _lord := -1
var _active := -1
var _turn := 1
var _round := 1
var _sha_used := 0
var _wine_used := false
var _ox_used := false
var _ox_cargo: Dictionary[int, Array] = {}
var _phase := "setup"
var _winner := ""
var _revision := 0
var _request_serial := 0
var _event_serial := 0
var _frame_serial := 0


static func identity_for_seed(seed_value: int, seat: int, mode := "identity") -> String:
	var roles := Army.roles(mode) if Army.MODES.has(mode) else C.ROLES.duplicate()
	if seed_value < 1 or seed_value > Rng.STATE_COUNT or seat < 0 or seat >= roles.size():
		return ""
	Rng.new(seed_value).shuffle(roles)
	return roles[seat]


func start_match(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}, opening_redraw := "disabled",
		pc_aoe := false, pc_harvest := false, pc_taoyuan := false, pc_delayed := false, pc_supply := false,
		pc_lightning := false, pc_snatch := false, pc_collateral := false, pc_fire_attack := false,
		pc_chain := false, pc_elemental_sha := false, pc_wine := false, pc_military := false, pc_skills := false,
		pc_card_rules := false, pack_catalog: Variant = null) -> bool:
	pc_card_rules = pc_card_rules or pack_catalog != null
	pc_skills = pc_skills or pc_card_rules
	pc_military = pc_military or pc_skills
	pc_wine = pc_wine or pc_military
	pc_elemental_sha = pc_elemental_sha or pc_wine
	pc_chain = pc_chain or pc_elemental_sha
	pc_fire_attack = pc_fire_attack or pc_chain
	pc_collateral = pc_collateral or pc_fire_attack
	pc_snatch = pc_snatch or pc_collateral
	pc_lightning = pc_lightning or pc_snatch
	pc_supply = pc_supply or pc_lightning
	pc_delayed = pc_delayed or pc_supply
	pc_taoyuan = pc_taoyuan or pc_delayed
	return _start(seed_value, hero_id, fixed_setup, opening_redraw,
		pc_aoe or pc_harvest or pc_taoyuan, pc_harvest or pc_taoyuan, pc_taoyuan, pc_delayed, pc_supply,
		pc_lightning, pc_snatch, pc_collateral, pc_fire_attack, pc_chain, pc_elemental_sha, pc_wine, pc_military, pc_skills, pc_card_rules, pack_catalog)


func start_military_identity(seed_value: int, hero_id: String, mode: String, fixed_setup: Dictionary = {}) -> bool:
	if not Army.MODES.has(mode):
		return false
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", false, false, false, false, false, PracticeData.RULESET, mode)


## Explicitly opted-in migration slice. No partial or old placeholder profile is dealt.
func start_military_hero_batch(seed_value: int, hero_id: String, mode: String, fixed_setup: Dictionary = {},
		revision := HeroBatch.REVISION, opening_redraw := "disabled") -> bool:
	if not Army.MODES.has(mode) or not revision in HeroBatch.REVISIONS:
		return false
	if opening_redraw != "disabled" and (mode != Army.EIGHT or revision != HeroBatch.REVISION_B5_V1
			or opening_redraw != Army.LOCAL_OPENING_REDRAW):
		return false
	return _start(seed_value, hero_id, fixed_setup, opening_redraw,
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", false, false, false, false, false, PracticeData.RULESET, mode, revision)


static func native_hero_ruleset(mode: String, revision := HeroBatch.REVISION) -> String:
	return "%s-%s" % [Army.MODES[mode].ruleset, revision]


static func native_hero_revision(mode: String, ruleset: Variant) -> String:
	for revision: String in HeroBatch.REVISIONS:
		if ruleset == native_hero_ruleset(mode, revision):
			return revision
	return ""


func _native_v3() -> bool:
	return _native_hero_rules and _native_hero_revision not in HeroBatch.LEGACY_REVISIONS


func _native_v4() -> bool:
	return _native_hero_rules and _native_hero_revision not in [HeroBatch.REVISION_V1, HeroBatch.REVISION_V2, HeroBatch.REVISION_V3]


func _native_v5() -> bool:
	return _native_hero_rules and _native_hero_revision not in [HeroBatch.REVISION_V1, HeroBatch.REVISION_V2, HeroBatch.REVISION_V3, HeroBatch.REVISION_V4]


func _native_batch02() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V1, HeroBatch.REVISION_B2_V2, HeroBatch.REVISION_B2_V3, HeroBatch.REVISION_B2_V4, HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_board() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V2, HeroBatch.REVISION_B2_V3, HeroBatch.REVISION_B2_V4, HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_advanced() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V3, HeroBatch.REVISION_B2_V4, HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_shi() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V4, HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_bingshi() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_routes() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_sharing() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch02_tactics() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch03() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch04() -> bool:
	return _native_hero_rules and _native_hero_revision in [HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1]


func _native_batch05() -> bool:
	return _native_hero_rules and _native_hero_revision == HeroBatch.REVISION_B5_V1


func _native_sp4_after_gain(actor: int, amount := 1) -> void:
	CV.after_gain(self, actor, amount)


func _native_form_rules() -> bool:
	return not _military_form_revision.is_empty() and _native_batch05() and _one==null and Army.MODES.has(_military_mode)


func _native_xiuge_form_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [CUIFU_XIUGE_FORM_RULES, MOU_LUOSHEN_ANCHOR_RULES, NATIVE_076_CAST_RULES, NATIVE_077_CAST_RULES, NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_mou_luoshen_anchor() -> bool:
	return _native_form_rules() and _compatible_form_revision in [MOU_LUOSHEN_ANCHOR_RULES, NATIVE_076_CAST_RULES, NATIVE_077_CAST_RULES, NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_076_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_076_CAST_RULES, NATIVE_077_CAST_RULES, NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_077_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_077_CAST_RULES, NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_078_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_079_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_081_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_082_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_083_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_084_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_086_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_087_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_088_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]

func _native_089_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]

func _native_090_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_091_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_092_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_095_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_097_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_099_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_100_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_101_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_102_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_104_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_105_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_106_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_107_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_108_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_109_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_110_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_111_skill_cast_rules() -> bool:
	return _native_form_rules() and _compatible_form_revision in [NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]


func _native_113_hand_exchange_rules() -> bool:
	return _native_form_rules() and (_military_form_revision == NATIVE_113_HAND_EXCHANGE_RULES or _native_114_phase_discard_rules())


func _native_114_phase_discard_rules() -> bool:
	return _native_form_rules() and _military_form_revision in [NATIVE_114_PHASE_DISCARD_RULES, NATIVE_115_EQUIP_MATERIAL_RULES]


func _native_115_equip_material_rules() -> bool:
	return _native_form_rules() and _military_form_revision == NATIVE_115_EQUIP_MATERIAL_RULES


func _native_112_shidi_materials() -> bool:
	return _native_form_rules() and _compatible_form_revision == NATIVE_112_SHIDI_RULES


func _pre_xiuge_form_baseline() -> String:
	# Newer skill-specific tokens inherit previous features without changing
	# historical option sets; only explicit gates see those new tokens.
	return STUPA_JIEBIAN_FORM_RULES if _compatible_form_revision in [CUIFU_XIUGE_FORM_RULES, MOU_LUOSHEN_ANCHOR_RULES, NATIVE_076_CAST_RULES, NATIVE_077_CAST_RULES, NATIVE_078_CAST_RULES, NATIVE_079_CAST_RULES, NATIVE_081_CAST_RULES, NATIVE_082_CAST_RULES, NATIVE_083_CAST_RULES, NATIVE_084_CAST_RULES, NATIVE_086_CAST_RULES, NATIVE_087_CAST_RULES, NATIVE_088_CAST_RULES, NATIVE_089_CAST_RULES, NATIVE_090_CAST_RULES, NATIVE_091_CAST_RULES, NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES] else _compatible_form_revision


func _native_armor_retrial_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [ARMOR_RETRIAL_RULES, CONTESTED_RULES, REACTION_RULES, SUCCESSION_RULES, COMMITTED_PASSIVE_RULES, FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_contested_hero_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [CONTESTED_RULES, REACTION_RULES, SUCCESSION_RULES, COMMITTED_PASSIVE_RULES, FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_reaction_hero_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [REACTION_RULES, SUCCESSION_RULES, COMMITTED_PASSIVE_RULES, FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_succession_hero_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [SUCCESSION_RULES, COMMITTED_PASSIVE_RULES, FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_committed_passive_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [COMMITTED_PASSIVE_RULES, FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_condition_hero_rules() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [FORM_RULES, PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_jie_fanjian_pair() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [PAIRED_DECLARATION_RULES, MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_mou_fanjian_declaration() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [MOU_DECLARATION_RULES, SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_shi_zhouyu_forms() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [SHI_ZHOUYU_FORM_RULES, SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_shi_weiyan_forms() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [SHI_WEIYAN_FORM_RULES, SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_shi_taishici_forms() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [SHI_TAISHICI_FORM_RULES, SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_shi_zhanlie_forms() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() in [SHI_ZHANLIE_FORM_RULES, STUPA_JIEBIAN_FORM_RULES]


func _native_stupa_jiebian() -> bool:
	return _native_form_rules() and _pre_xiuge_form_baseline() == STUPA_JIEBIAN_FORM_RULES


# These army rules used the printed character in older recordings.
# Keep their old legal choices and damage amounts for playback only.
func _trait_sex(seat:int) -> int:
	if _native_form_rules() and _military_form_revision != HISTORIC_FORM_RULES: return _visible_sex(seat)
	return int(_hero_profile(_players[seat].hero).get("female",false))


func _form_cue(actor:int, spell:int, moment:int)->void:
	# Presentation only: never invoke observers as a second rules activation.
	if not _native_form_rules():return
	var row:=HeroBatch.skill_row(spell)
	_emit("native_form_cue",{"actor":actor,"skill":row[0],"skill_label":row[1],"native_spell_id":spell,"native_sound_time":moment})


func _native_yj4_replaced_draw(actor: int) -> void:
	SPJudge.draw_tail(self)
	NativeTurn.after_draw(self, actor)


func _native_yj4_zhenlie(f:Dictionary,a:int)->bool:
	return Judges4.retrial(self,f,a)


func _native_yj4_huituo_judged(f:Dictionary,t:int,id:int,taken:bool)->void:
	Rulers4.judged(self,f,t,id,taken)


func _native_yj4_strat_judged(f:Dictionary,t:int,id:int,taken:bool)->void:
	Strat4.judged(self,f,t,id,taken)


func _native_yj4_miji_judged(f:Dictionary,a:int,id:int,taken:bool)->void:
	Judges4.judged(self,f,a,id,taken)


func _native_sp4_bing_judged(f: Dictionary, seat: int, face: int, taken: bool) -> void:
	Piles4.judged(self,f,seat,face,taken)


func _native_sp4_virtual_sha(actor:int, targets:Array, skill:String, nature:String, fields:Dictionary)->void:
	if not targets.is_empty():Gear.begin_sha(self,actor,int(targets[0]),[],skill,false,targets,false,0,nature,-1,fields)


func _native_sp4_sha_declared(frame: Dictionary) -> int:
	return SPFour.sha_declared(self, frame)


func _native_shared_cards(actor: int, ids: Array[int]) -> Array[int]:
	var available := ids
	if _native_batch02_sharing() and _v5_state.has("b7_lenders"):
		available = Lusu.append_usable(self, actor, ids)
	if _native_batch02_tactics():
		MouZhuge.add_hand(self, actor, available)
		MouMartial.add_hand(self, actor, available)
	if _native_batch05():Bells10.add_usable(self,actor,available)
	return available


func _native_use_origin(actor: int, id: int) -> int:
	if _native_batch02_sharing() and _v5_state.has("b7_lenders"):
		return Lusu.origin(self, actor, id)
	return actor


func _native_is_real_use_hand(actor: int, id: int) -> bool:
	return (_players[actor].hand.has(id) or _native_use_origin(actor, id) != actor or (_native_batch05() and Bells10.usable(self,actor,id))
		or (_native_batch02_tactics() and (MouZhuge.is_star(self, actor, id) or MouMartial.is_hu(self, actor, id))))


func _native_take_for_use(actor: int, id: int, face_up := true, to_own_equipment := false) -> bool:
	if _native_batch04():Deck4.taking(self,actor,id)
	if _native_batch04() and Piles4.consume(self,actor,id,Piles4.JI,false):return false
	var owner := _native_use_origin(actor, id)
	var lion := _take(owner, id, face_up, true, to_own_equipment and owner == actor)
	if owner != actor:
		Lusu.lender_empty(self, actor, owner)
	return lion


func _native_shi_empty_again(actor: int) -> void:
	if _native_batch02_routes():
		Tian.hand_empty(self, actor)


func _native_first_suit_use(actor: int, ids: Array, from_hand: bool) -> bool:
	return _native_batch02_sharing() and Sun.first_suit(self, actor, ids, from_hand)


func _native_suit_exemption(actor: int, ids: Array, from_hand: bool) -> bool:
	if not _native_batch02_sharing():
		return false
	return Sun.first_suit(self, actor, ids, from_hand) or (
		_players[actor].get("b7_jie_turn", -1) == _turn and Xin.exempt(self, actor, Sun.material_suit(self, actor, ids)))


func _native_may_have_suit_exemption(actor: int) -> bool:
	return _native_batch02_sharing() and (_has_skill(actor, Sun.XIAN) or _players[actor].get("b7_jie_turn", -1) == _turn)


func _native_reply_colors(actor: int) -> Array:
	return Huang.reply_palette(self, actor) if _native_batch02_routes() else []


func _native_reply_materials(actor: int, ids: Array, palette: Array) -> bool:
	return Huang.allows_reply(self, actor, ids, palette)


func _native_shi_free_count(actor: int) -> bool:
	return (_native_batch02_bingshi() and WeiYan.free_count(self, actor)) or _native_zha_ready(actor) or (_native_batch03() and Foundry.quota_free(self, actor))


func _native_zha_ready(actor: int) -> bool:
	return _native_batch02_tactics() and MouArmor.zha_ready(self, actor)


func _native_peach_usable(actor: int) -> bool:
	if _native_batch04() and Omens4.has_lot(self, actor, 4):
		return false
	return not _native_batch02_tactics() or (MouArmor.allow_peach(self, actor) and MouJia.peach_allowed(self, actor))


func _native_sp_zhenyi_peach_ok(actor: int, id: int) -> bool:
	return (_native_peach_usable(actor) and Restrict.peach_allowed(self, actor) and not _native_no_more_uses(actor)
		and (not _native_batch04() or Contest4.forced(self,actor,id).is_empty())
		and MouMartial.material_form_allowed(self, actor, id, "tao") and _native_reply_materials(actor, [id], _native_reply_colors(actor)))


func _native_jsrg_ci_sha(a:int,t:int,key:String,targets:Array,counted:bool,fields:Dictionary)->bool:
	if not _native_batch04() or key!=Testimony4.CI or fields.get("b4_ci_declared",false):return false
	var ids:=Testimony4.take_committing(self,a)
	if ids.is_empty():return false
	Gear.begin_sha(self,a,t,ids,key,counted,targets,false,0,"",-1,{"b4_ci_declared":true,"sp4_virtual_sha":true,"b4_cast_nature":true})
	return true

func _native_yj4_ink_sha(actor:int,t:int,ids:Array,key:String,counted:bool,targets:Array,fields:Dictionary)->bool:
	if not _native_batch04() or not Orders4.ink_form(key) or fields.get("b4_ink_paid",false) or ids.size()!=1:return false
	Orders4.ink_sha(self,actor,t,int(ids[0]),key,counted,targets,fields)
	return true

func _native_yj4_qin_reply(opts:Array[Dictionary],a:int,t:int,kind:String,f:Dictionary)->void:
	if _native_batch04():Orders4.qin_reply(self,a,t,kind,f,opts)

func _native_yj4_qin_success(a:int,t:int,s:String)->void:
	Orders4.qin_success(self,a,t,s)

func _native_yj4_commit_form(actor:int,k:String,form:String)->void:
	if _native_batch04():Design4.simply_used(self,actor,k,form)

func _native_first_hunt_sha(actor:int, target:int, others:Array)->bool:
	if not _native_batch04():return false
	var seats:Array=others if not others.is_empty() else [target]
	return seats.all(func(t:int)->bool:return Round4.first_hunt(self,actor,t))

func _native_free_sha(actor: int, target: int, weapon: String) -> bool:
	return (_sha_used < _standard_sha_limit(actor, weapon) or _native_unlimited_sha(actor) or weapon in ["zhuge", MA.CROSSBOW]
		or _native_sha_over_quota(actor, target) or _native_shi_free_count(actor))


func _append_native_dao(options: Array[Dictionary], actor: int, effect: String, target: int, context: String) -> void:
	if _native_batch04() and effect in ["tao", "jiu"] and Omens4.has_lot(self, actor, 4):
		return
	if effect == "tao" and (not _native_peach_usable(actor) or not Restrict.peach_allowed(self, actor)):
		return
	if _native_batch02_tactics() and effect == "jiu" and not MouMartial.wine_allowed(self, actor):
		return
	if _native_batch02_bingshi():
		Yu.append_request(self, options, actor, effect, target, context)


func _supports_special_card(effect: String) -> bool:
	return (_pc_special or (_native_batch05() and effect in [Advisers5.Stock.SIEGE, Advisers5.Stock.SALT]) or (_native_batch03() and effect in SPSchemes.SPECIAL) or (_native_batch02_shi() and effect == Shi.MANTIAN)
		or (_native_batch02_tactics() and effect == DivineCourt.QZ and _v5_state.get("b40_qizheng", false)))


func _native_sha_nature(actor: int, nature: String) -> String:
	return MouArcher.normalize_sha(self, actor, nature) if _native_batch02_tactics() else nature


func _native_unlimited_sha(actor: int) -> bool:
	if _native_batch05() and Phases5.unlimited(self, actor):return true
	return _has_skill(actor, "paoxiao") or (_native_v5() and _has_skill(actor, "jie_paoxiao")) \
		or (_native_batch02_tactics() and (Zhao.unlimited(self, actor) or MouCoop.unlimited(self, actor))) or _native_zha_ready(actor)


func _native_sha_forbidden(actor: int) -> bool:
	if _native_batch05() and Phases5.mode(self, actor) > 0:return true
	if _native_batch04() and (Challenge4.barred(self,actor) or Contest4.barred(self,actor)):return true
	if _native_batch04() and YJDraw.mode(self,actor)>0:
		return true
	return (Pindian.sha_blocked(self, actor) or Wu.no_sha(self, actor)
		or (_native_batch02_tactics() and DivineCourt.shenzhu_block(self, actor))
		or (_native_batch03() and (SPStock.sha_forbidden(self, actor) or SPPhase.sha_forbidden(self, actor))))


func _native_sp_discard_allowed(actor: int, id: int) -> bool:
	return not _native_batch03() or (SPPolicy.hand_allowed(self, actor, id) and SPLinks.hand_allowed(self, actor, id))


func _native_sp_discard_cards(actor: int, ids: Array) -> Array[int]:
	if _native_batch03():
		return SPPolicy.discardables(self, actor, ids)
	var available: Array[int] = []
	available.assign(ids)
	return available


func _weipo_payment_cards(actor: int) -> Array[int]:
	var ids: Array[int] = []
	# The source card may be a real Sha or currently have a compulsory
	# face replacement. Optional view-as skills are another action and
	# cannot turn an arbitrary card, spear pair or borrowed card into payment.
	for id: int in Advisers5.F.payables(self, actor):
		if not AE.payable(self, actor, id) or Mission8.is_wine(self, actor, id):
			continue
		if (_cards[id].type == "sha" or SPPhase.xue_marked(self, actor, id)
				or not Contest4.forced(self, actor, id).is_empty()
				or not Campaign.form(self, actor, id).is_empty() or Divine.wushen(self, actor, id)
				or MouLiuBei.bound(self, actor, id) or DivineRage.converts(self, actor, id)):
			ids.append(id)
	return ids


func _native_material_allowed(actor: int, id: int, using_card := true, as_chonglei := false) -> bool:
	if _native_batch05() and not Turns14.allowed(self,actor,id):return false
	return _native_common_material_allowed(actor,id,using_card,as_chonglei)


func _native_common_material_allowed(actor:int,id:int,using_card:=true,as_chonglei:=false)->bool:
	if _native_batch05() and using_card and not Van18.allowed(self,actor,id):return false
	if _native_batch05() and not Wild7.allowed(self,actor,id):return false
	if _native_batch03() and not AE.payable(self, actor, id):
		return false
	if _native_batch03() and not as_chonglei and JiTrio.locked(self, actor, id):
		return false
	if _native_batch03() and using_card and not SPPhase.can_use(self, actor):
		return false
	if not _native_sp_discard_allowed(actor, id):
		return false
	# Fangzhu's category entry is FORBID_USE_HAND_CARD, not FORBID_PLAY_HAND_CARD.
	return (not using_card or not _native_batch02_tactics() or MouWei.material_allowed(self, actor, id)) and Restrict.material_allowed(self, actor, id) and not (
		_native_batch02_sharing() and _players[actor].get("v5_no_hand_turn", -1) == _turn and _native_use_origin(actor, id) != actor)


func _native_sp_vehicle_stays(actor: int, id: int, reason: String) -> bool:
	return _native_batch03() and id >= 0 and actor >= 0 and actor < _players.size() and AE.prevent_leave(self, actor, id, reason)


func _native_sp_hidden_phases(actor: int) -> bool:
	return (_native_batch03() and actor >= 0 and actor < _players.size()
		and _present(actor) and _has_skill(actor, Pang.YIN))


func _native_target_allowed(actor: int, target: int, effect: String, black := false) -> bool:
	if _native_batch05() and effect in ["jiu",MA.LAUREL_WINE] and Van18.blocked_wine(self,actor):return false
	if _native_batch05() and Wild7.barred(self,actor,target,effect):return false
	if _native_batch05() and Appraise8.barred(self,actor,target):return false
	if _native_batch05() and (Ren5.barred(self,actor,target) or House5.barred(self,actor,target) or Phases5.bars_other(self, actor, target) or (effect == "sha" and Phases5.mode(self, actor) > 0)):return false
	if _native_batch05() and Council19.barred(self,actor,effect):return false
	if _native_batch04() and Design4.barred(self,actor,effect):return false
	if _native_batch04() and not Decree4.permits(self,actor,target,effect):return false
	if _native_batch04() and not Front4.permits(self,actor,target):return false
	if _native_batch04() and effect=="sha" and (Challenge4.barred(self,actor) or Contest4.barred(self,actor)):return false
	if _native_batch04() and effect=="sha" and not Mission4.allows(self,actor,target):return false
	if _native_batch04() and (YJDraw.self_only(self, actor, target) or (effect=="sha" and YJDraw.mode(self,actor)>0)):
		return false
	if _native_batch04() and effect in ["tao", "jiu"] and Omens4.has_lot(self, actor, 4):
		return false
	if C.definition(effect).get("kind", "") == "delayed" and _native_sp_hidden_phases(target):
		return false
	if (_native_batch03() and (not SPLinks.target_allowed(self, actor, target) or not SPTargets.target_allowed(self, actor, target)
			or SPEdict.rejects_delayed(self, target, effect) or not SPCharge.allows(self, actor, target, effect)
		or (actor >= 0 and effect == "jiu" and not SPCharge.wine_allowed(self, actor)))):
		return false
	if (_native_batch03() and effect == "sha" and actor >= 0
			and (SPStock.sha_forbidden(self, actor) or SPPhase.sha_forbidden(self, actor) or SPMomentum.sha_block(self, actor, target))):
		return false
	if _native_batch02_tactics() and C.definition(effect).get("kind", "") == "delayed" and Diplomacy.no_delayed(self, target):
		return false
	return (not _native_batch02_tactics() or (MouJiang.allows(self, actor, target)
		and (actor < 0 or effect != "sha" or not MouMartial.sha_forbidden(self, actor, target))
		and (actor < 0 or effect != "jiu" or MouMartial.wine_allowed(self, actor)))) \
		and (not _native_batch02_shi() or not ShiAttack.blocks_target(self, actor, target)) \
		and Restrict.target_allowed(self, actor, target, effect, black)


func _native_area_closed(actor: int, slot: String) -> bool:
	return Restrict.closed(self, actor, slot)


func _native_sp_unrestricted(actor: int, target: int, effect: String) -> bool:
	if _native_batch04() and Contest4.marked(self,actor,target):return true
	return _native_batch03() and (SPLinks.unrestricted(self, actor, target, effect) or SPEdict.li_reach(self, actor, target)
		or SPSchemes.kuang_live(self, actor))


func _native_sha_over_quota(actor: int, target: int) -> bool:
	return ((_native_batch05() and Frontier11.free_count(self,actor,target)) or (_native_batch04() and Round4.first_hunt(self,actor,target)) or _native_sp_unrestricted(actor, target, "sha") or Restrict.over_quota_target(self, actor, target)
		or (_native_batch02_tactics() and MouMartial.extra_sha(self, actor, target)))


func _native_liuli_extra_play(actor: int) -> bool:
	return _native_batch02_tactics() and MouDaqiao.extra_play(self, actor)


func _finish_extra_liuli_play() -> bool:
	if not _native_batch02_tactics() or not _hero_turn.get("b17_play_before_prepare", false):
		return false
	_hero_turn.erase("b17_play_before_prepare")
	_sha_used = 0
	_wine_used = false
	_ox_used = false
	_advance_phase("prepare")
	return true


func _native_move_begin(deferred_limit := -1) -> void:
	if _native_batch05():Fields18.move(self,true)
	if _native_batch05():Dong11.movement(self,true)
	if _native_batch05():Post9.movement(self,true)
	if _native_batch04():
		Testimony4.group(self,true)
		Judges4.move(self,true)
	if _native_batch02_tactics():
		MouFlow.begin_move(self, deferred_limit)
	if _native_batch03():
		SPJudge.movement(self, true)
		SPCharge.move_begin(self)


func _native_move_end() -> void:
	if _native_batch05():Fields18.move(self,false)
	if _native_batch05():Dong11.movement(self,false)
	if _native_batch05():Post9.movement(self,false)
	if _native_batch04():
		Testimony4.group(self,false)
		Judges4.move(self,false)
	if _native_batch02_tactics():
		MouFlow.end_move(self)
	if _native_batch03():
		SPJudge.movement(self, false)
		SPCharge.move_end(self)
		SPMomentum.end_movement(self)
		SPWard.move_end(self)


func _native_observe_prediction(recipient: int, ids: Array) -> void:
	if _native_batch02_tactics() and _v5_state.has("b30_jing_predictions"):
		for id: int in ids:
			MouDeck.note_gain(self, recipient, id)


func _native_mou_charge(actor: int, delta: int, skill: String) -> void:
	Charge.change(self, actor, delta, skill)


func _native_spend_mou_rende(actor: int, skill: String) -> bool:
	if not _native_batch02_tactics() or skill != MouLiuBei.DE:
		return false
	MouLiuBei.spend(self, actor)
	return true


func _native_mougong_speed_sha(actor: int, target: int, nature: String, no_reply: bool) -> void:
	Gear.begin_sha(self, actor, target, [], MouPhases.SHEN, false, [], false, 0, nature, -1, {"v4_no_response": no_reply})


func _native_pay_liaoshi(actor: int, skill: String) -> bool:
	return MouPhases.pay_liaoshi(self, actor, skill)


func _native_mou_virtual_sha(actor: int, target: int, skill: String, count: bool, nature: String) -> void:
	Gear.begin_sha(self, actor, target, [], skill, count, [], false, 0, nature)


func _native_sp_compare_start(owner: int, actor: int, target: int, key: String) -> void:
	if Pindian._eligible(self, actor, target):
		Pindian._start(self, actor, target, key, "first", {"b53_invoker": owner})


func _native_sp_compare_resolved(f: Dictionary, winner: int) -> void:
	if _native_batch05():
		Sima22.after_compare(self,f,winner)
		Council19.compared(self,f,winner)
		Wang11.compared(self,f,winner)
		Debate5.compared(self,f,winner)
		Command6.compared(self,f,winner)
		Parley7.compared(self,f,winner)
		Appraise8.compared(self,f,winner)
		Mission8.compared(self,f,winner)
	if _native_batch04():
		Front4.compared(self,f,winner)
		Contest4.compared(self,f,winner)
		War4.compared(self,f,winner)
		Bureau4.compared(self, f, winner)
	SPContest.compare_resolved(self, f, winner)
	SPField.compare_resolved(self, f, winner)
	SPEdict.compared(self, f, winner)
	Att.compared(self, f, winner)


func _native_sp_compare_public(actor: int, target: int, left: int, right: int, key: String, bonus: int) -> int:
	return Pindian.public_result(self, actor, target, left, right, key, {}, bonus)


func _native_sp_contest_sha(actor: int, target: int, key: String, ignore_armor: bool) -> void:
	Gear.begin_sha(self, actor, target, [], key, false, [], false, 0, "", -1,
		{"b53_ignore_armor": ignore_armor})


func _native_sp_sha_bonus(actor: int) -> int:
	return SPContest.take_sha_bonus(self, actor) if _native_batch03() else 0


func _native_sp_mark_sha(f: Dictionary, skill: String, cards: Array, hand_use: bool) -> void:
	SPHand.mark_sha(f, skill, cards, hand_use)
	SPPhase.mark_sha(self, f, skill, cards)
	SPKin.mark_sha(self, f, skill)


func _native_sp_timed_sha_options(actor: int, target: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _native_no_more_uses(actor) or _native_sha_forbidden(actor):
		return result
	for response: Dictionary in _responses(actor, "sha", true, target):
		if int(response.card) >= 0 or response.has("materials") or String(response.skill) in [MouLiuBei.DE, Zhao.WU, SPTactics.WEI]:
			var option := response.duplicate()
			option.action = "sp_b_attack"
			option.target = target
			result.append(option)
	return result


func _native_sp_timed_sha(actor: int, target: int, op: Dictionary, native_fields := {}) -> void:
	var form := String(op.skill)
	if Dragon.pair(op):
		if native_fields.is_empty():Dragon.use(self,actor,op,false)
		else:Gear.begin_sha(self,actor,target,Dragon.ids(op),Dragon.Fire,false,op.get("targets",[]),false,0,"fire",-1,native_fields)
	elif op.has("materials"):
		Gear.begin_sha(self, actor, target, op.materials, form, false, [], false, 0, String(op.get("nature", "")),-1,native_fields)
	elif int(op.card) >= 0:
		Gear.begin_sha(self, actor, target, [int(op.card)], form, false, [], false, 0, String(op.get("nature", "")), int(op.get("provider", -1)),native_fields)
	else:
		if native_fields.is_empty():_native_mou_virtual_sha(actor,target,form,false,String(op.get("nature","")))
		else:Gear.begin_sha(self,actor,target,[],form,false,[],false,0,String(op.get("nature","")),-1,native_fields)


func _native_sp_raid_target_ok(actor: int, target: int) -> bool:
	return not _native_no_more_uses(actor) and not _native_sha_forbidden(actor) and _sha_in_range(actor, target, "", false, false, true)


func _native_sp_force_sha_ok(actor: int, target: int, id: int) -> bool:
	return (_native_sp_raid_target_ok(actor, target) and _native_material_allowed(actor, id)
		and MouMartial.material_form_allowed(self, actor, id, "sha") and _native_reply_materials(actor, [id], _native_reply_colors(actor)))


func _native_sp_raid_sha(actor: int, target: int, op: Dictionary, origin: String) -> void:
	_v5_state.b61_raid_inflight = {"ability": origin, "source": actor, "target": target}
	_native_sp_timed_sha(actor, target, op)
	_v5_state.erase("b61_raid_inflight")


func _native_sp_zhiyi_basic_ok(actor: int, card: String) -> bool:
	if _native_no_more_uses(actor) or not _native_target_allowed(actor, actor, card):
		return false
	if card == "tao":
		return _can_recover(actor) and _native_peach_usable(actor) and Restrict.peach_allowed(self, actor)
	return card == "jiu" and _pc_wine and MouMartial.wine_allowed(self, actor)


func _native_sp_zhiyi_basic_use(actor: int, card: String) -> void:
	Ledger.skill(self, actor, SPMomentum.ZHI)
	_emit("use", {"actor": actor, "target": actor, "card": card, "virtual": true, "materials": [], "skill_form": SPMomentum.ZHI})
	_new_frame("card", {"source": actor, "target": actor, "effect": card, "material": -1, "materials": [], "b7_no_count": true})


func _native_sp_chouce_judged(f: Dictionary, actor: int, card: int, taken: bool) -> void:
	SPBlood.judged(self, f, actor, card, taken)


func _native_liuli_heart(frame: Dictionary, actor: int, heart: bool) -> void:
	MouDaqiao.after_redirect(self, frame, actor, heart)


func _native_append_mou_tiaoxin_loan(opts: Array[Dictionary], actor: int, target: int, f: Dictionary) -> void:
	Lords.append_response(self, opts, actor, target, MouJiang.ASK, f)


func _native_mou_tiaoxin_sha(actor: int, target: int, ids: Array, skill: String, provider := -1, nature := "") -> void:
	var parent: Dictionary = _frames.back()
	parent.erase("hero_loan_failed")
	MouJiang.attack_committed(parent)
	Gear.begin_sha(self, actor, target, ids, skill, false, [], false, 0, nature, provider)


func _native_tempest_sha(actor: int, target: int, id: int, already_ordered: bool) -> void:
	Gear.begin_sha(self, actor, target, [id], "", false, [], already_ordered)


func _native_sp_early_play(actor: int) -> bool:
	return (_native_batch05() and Turns14.early_play(self,actor)) or (_native_batch03() and SPLegacy.early_play(self, actor))


func _native_prepare_abilities(actor: int) -> bool:
	if _native_sp_hidden_phases(actor):
		return false
	if _native_batch05() and _present(actor):
		FieldCards4.cheng_prepare(self,actor)
		Frontier11.phase_side(self,actor,false)
		Phases5.prepare(self, actor)
		Life5.prepare(self,actor)
		Envoy8.prepare(self,actor)
		if Turns14.prepare(self,actor) or Fa11.prepare(self,actor) or Bells10.prepare(self,actor) or Post9.prepare(self,actor) or Province9.prepare(self,actor):return true
		Conduct6.prepare(self,actor)
		if Sima22.prepare(self,actor):return true
		if Parley7.prepare(self,actor):return true
		if Command6.prepare(self,actor):return true
		if Fortune5.prepare(self,actor) or Advisers5.prepare(self,actor):return true
	if _native_batch04() and _present(actor) and (Front4.turn_open(self,actor) or Design4.prepare(self,actor) or Records4.prepare(self,actor) or Round4.prepare(self,actor) or Mobil4.prepare(self,actor) or FieldCards4.prepare(self,actor) or Classics4.prepare(self,actor) or Gate4.prepare(self,actor) or Mission4.prepare(self,actor) or Judges4.phase(self,actor,false) or Sha4.prepare(self,actor) or Court4.prepare(self,actor) or Debate4.prepare(self,actor) or Piles4.prepare(self,actor) or YJSeal.prepare(self, actor) or Omens4.prepare(self, actor)):
		return true
	if _native_batch03() and (SPVitals.prepare(self, actor) or SPStock.prepare(self, actor) or SPBlood.prepare(self, actor) or SPTalisman.offer_dian(self, actor) or SPAccord.prepare(self, actor) or SPParcel.prepare(self, actor) or SPLegacy.prepare(self, actor) or SPField.prepare(self, actor) or SPTargets.prepare(self, actor) or SPPosts.prepare(self, actor) or SPView.prepare(self, actor) or SPGrant.prepare(self, actor) or SPKin.prepare(self, actor) or SPTrial.prepare(self, actor) or Counsel.prepare(self, actor)):
		return true
	if _native_batch02_tactics() and (DivineCourt.turn_open(self, actor) or Diplomacy.prepare(self, actor) or DivineAwake.prepare(self, actor) or ShanLi.prepare(self, actor) or Wind.prepare(self, actor) or Book.prepare(self, actor)):
		return true
	if _native_batch02_tactics() and (MouPhases.prepare(self, actor) or MouFlow.prepare(self, actor) or MouDeck.prepare(self, actor) or MouMarks.prepare(self, actor) or MouCoop.prepare(self, actor) or MouJiang.prepare(self, actor) or MouZhuge.prepare(self, actor) or MouDaobing.prepare(self, actor) or Zhou.prepare(self, actor) or Huan.prepare(self, actor)
			or MouShu.prepare(self, actor) or MouArmor.prepare(self, actor) or MouDisclose.prepare(self, actor)):
		return true
	if _native_batch02_routes() and Guo.prepare(self, actor):
		return true
	if _native_v4() and NativeTurn.prepare(self, actor):
		return true
	if not _native_v5() or not _present(actor):
		return false
	return (Ledger.prepare(self, actor) or Restrict.prepare(self, actor) or (_native_batch02() and Second.prepare(self, actor))
		or (_native_batch02_advanced() and ZhouFei.prepare(self, actor))
		or (_native_batch02_shi() and Shi.prepare(self, actor))
		or (_native_batch02_bingshi() and Yang.prepare(self, actor)))


func _native_no_more_uses(actor: int) -> bool:
	return NativeCard.no_more_uses(self, actor)


func _native_bluff_target(options: Array[Dictionary], actor: int, target: int) -> void:
	Bluff.append_response(self, options, actor, "sha", target)


func _native_bluff_retry(actor: int, target: int) -> void:
	Gear.open_blade_retry(self, _frames.back(), actor, target)


func _native_commit_bluff(actor: int, id: int, frame: Dictionary) -> void:
	# The hand was debited on declaration. Re-enter the same legal
	# resolver without a second hand-loss trigger or a second card ID.
	var payment := {"actor": actor, "card": id, "nature": frame.nature}
	_v5_state.guhuo_payment = payment
	_players[actor].hand.append(id)
	if not frame.contested:
		if not _v5_state.has("guhuo_concealed"):
			_v5_state.guhuo_concealed = {}
		_v5_state.guhuo_concealed[id] = true
	_apply(frame.original, actor, frame.original_option)
	_v5_state.erase("guhuo_payment")


func _native_bluff_redact(event: Dictionary) -> void:
	var hidden: Dictionary = _v5_state.get("guhuo_concealed", {})
	var shown: Variant = event.get("shown", {})
	if shown is Dictionary and hidden.has(int(shown.get("id", -1))):
		hidden.erase(int(shown.id))
		event.erase("shown")
		event.bluff_facedown = true
	if event.has("materials"):
		var visible: Array[Dictionary] = []
		for card: Dictionary in event.materials:
			var id := int(card.get("id", -1))
			if hidden.has(id):
				hidden.erase(id)
				event.bluff_facedown = true
			else:
				visible.append(card)
		event.materials = visible


func _native_virtual_snatch_reach(actor: int, target: int) -> bool:
	return ((_native_batch04() and Round4.hunt_range(self,actor,target)) or _native_sp_unrestricted(actor, target, "shunshou") or _has_qicai(actor) or NativeCard.first_unlimited_distance(self, actor) or Restrict.long_trick(self, actor, target)
		or _native_card_range_exempt(actor, -1, "") or MouMartial.range_exempt(self, actor, target, "shunshou")
		or (_native_batch02_tactics() and DivineCourt.unlimited(self, actor, target)) or _distance(actor, target) <= 1)


func _native_card_range_exempt(actor: int, id: int, skill: String) -> bool:
	if _native_batch04() and Deck4.reach(self,actor,id,skill):return true
	return (Cycle.exempt(self, actor, id, skill)
		or (_native_batch02_shi() and (skill == "shi_ganjue" or ShiAttack.marked(self, actor, id)))
		or (_native_batch02_bingshi() and WeiYan.extended(self, actor)) or _native_zha_ready(actor)
		or (_native_batch03() and (ShanJia.no_distance(self, actor) or SPPhase.range_free(self, actor) or SPSchemes.kuang_live(self, actor))))


func _native_sha_range_exempt(actor: int, id: int, skill: String) -> bool:
	if _native_batch05() and skill==Wen9.CHONG:return true
	return (_native_card_range_exempt(actor, id, skill)
		or (_native_v5() and id >= 0 and Wu.suit(self, actor, id) == "diamond" and _has_skill(actor, "jie_wusheng"))
		or (_native_batch02_tactics() and (Divine.unlimited_reach(self, actor, id) or skill == Campaign.FIRE))
		or (_native_batch03() and SPJudge.sha_range(self, actor, id)))


func _native_sp_material_sha_free(actor: int, id: int, form: String) -> bool:
	return _native_batch03() and (SPJudge.sha_free(self, actor, id) or SPAccord.sha_free(self, actor, id, form) or SPPhase.sha_free(self, actor, id, form))


func _native_sp_converted_sha_bonus(actor: int, cards: Array, form: String) -> int:
	return SPAccord.sha_damage(self, actor, cards, form)


func _native_sha_rank_range(actor: int, id: int) -> int:
	return Second.sha_rank(self, actor, id) if id >= 0 and _native_batch02() else 0


func _effective_faction(actor: int) -> String:
	var p := _players[actor]
	if _native_batch02_tactics() and p.has("b8_faction"):
		return String(p.b8_faction)
	if _native_v5() and p.has("avatar_public"):
		return String(HeroBatch.profile(HeroBatch.key(int(p.avatar_public))).faction)
	return String(p.get("initial_faction", _hero_profile(p.hero).get("faction", "")))


func _native_lord_eligible(actor: int, skill: String) -> bool:
	if _one!=null:return false # A first player is not an identity-mode lord.
	return (_players[actor].role == "zhu" or (_native_v5() and _players[actor].get("v5_jixi_lord_skills", []).has(skill))
		or (_native_batch02_tactics() and skill in _players[actor].get("b45_lord_grants", []))) and _has_skill(actor, skill)


func _native_lord_seats(skill: String) -> Array[int]:
	var owners: Array[int] = []
	if _present(_lord) and _native_lord_eligible(_lord, skill):
		owners.append(_lord)
	if _native_v5():
		for step in _seat_count:
			var seat := _seat_offset(_active, step)
			if seat != _lord and _present(seat) and _native_lord_eligible(seat, skill):
				owners.append(seat)
	return owners


func _native_jie_ganglie_judged(f: Dictionary, actor: int, id: int, taken: bool) -> void:
	Cycle.judged(self, f, actor, id, taken)


func _native_pile_changed(gain: bool) -> void:
	Ledger.pile_changed(self, gain)


func _native_zhoufei_pile_changed(gain: bool) -> void:
	if _native_batch02_advanced():
		ZhouFei.pile_changed(self, gain)


func _native_begin_charge_turn(actor: int) -> void:
	if _native_batch05():
		Fortune5.turn_begin(self,actor)
		Advisers5.turn_start(self,actor)
	if _native_batch04():Rulers4.begin_turn(self,actor)
	if _native_batch04():War4.turn_begin(self,actor)
	if _native_batch04():Deck4.turn_begin(self,actor)
	if _native_batch02_advanced():
		Charge.begin_turn(self, actor)
	if _native_batch02_shi():
		ShiAttack.begin_turn(self)
		Shi.begin_turn(self, actor)
	if _native_batch02_bingshi():
		Yu.begin_turn(self, actor)
	if _native_batch02_sharing():
		Lusu.turn_begin(self, actor)
	if _native_batch02_tactics():
		Zhong.turn_begin(self, actor)
		Deng.turn_begin(self, actor)


func _native_use_pile_equipment(actor: int, id: int) -> void:
	_ordering.append(id)
	_play_card(actor, actor, id, _cards[id].type, "", -1, false, [], false, true)


func _native_judge_restriction(f: Dictionary, actor: int, id: int, taken: bool) -> void:
	Restrict.judges(self, f, actor, id, taken)


func _native_sha_start(f: Dictionary) -> void:
	if _native_v5():
		Restrict.sha_start(self, f)
	if _native_batch02_tactics():
		MouCoop.sha_start(self, f)


func _native_luan_sha(actor: int, target: int, ids: Array, key: String, provider := -1, nature := "") -> void:
	Restrict.luan_answer(self, actor, target, ids, key, provider, nature)


func _native_luan_fail(f: Dictionary) -> void:
	Restrict.luan_fail(self, f)


func _military_ruleset() -> String:
	return native_hero_ruleset(_military_mode, _native_hero_revision) if _native_hero_rules else Army.MODES[_military_mode].ruleset


# Retail invariance for both five/eight player fixed-deck inputs and replays.
func _military_fixed_print_allowed(row:Array)->bool:
	return Army.has_face(row[2],row[3] if row.size()>=4 else "")

func start_native_1v1(seed_value:int,config:Dictionary={})->bool:
	return Sup.start(self,seed_value,config)


func start_dianjiang(seed_value: int, hero_id: String, opponent: String, goes_first: bool) -> bool:
	if not _players.is_empty() or not C.HEROES.has(opponent):
		return false
	var setup := Duel.setup(hero_id, opponent, goes_first)
	if setup.is_empty():
		return false
	_duel_setup = {"opponent": opponent, "goes_first": goes_first}
	_seat_count = Duel.SEATS
	if _start(seed_value, hero_id, setup):
		return true
	_duel_setup = {}
	_seat_count = SEATS
	return false


func start_card_lab(seed_value: int, hero_id: String, ruleset: String, fixed_setup: Dictionary = {}) -> bool:
	# Dedicated opt-in rulesets. Never accept data packs or change an older recipe.
	if not C.is_card_lab(ruleset):
		return false
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, ruleset)


func start_guozhan(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}) -> bool:
	# Classic card trial; the dual-general roster and the physical deck are
	# separate from identity. Only the harness may supply an authored setup.
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", true)


func start_shibei(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}) -> bool:
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", true, true)


func start_shibei_relics(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}) -> bool:
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", true, true, true)


func start_guozhan_factions(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}) -> bool:
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", true, true, true, true)


func start_buchen(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}) -> bool:
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, B.RULESET, true, true, true, true)


func start_junwei(seed_value: int, hero_id: String, fixed_setup: Dictionary = {}, ruleset := J.RULESET) -> bool:
	if not ruleset in J.RULESETS:
		return false
	return _start(seed_value, hero_id, fixed_setup, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, ruleset, true, true, true, true)


func start_country_practice(seed_value: int, main: String, vice: String, fixed_setup: Dictionary = {},
		ruleset := PracticeData.RULESET) -> bool:
	if ruleset not in PracticeData.RULESETS or not PracticeData.valid_pair(main, vice, ruleset) or fixed_setup.get("gz_deputy", vice) != vice:
		return false
	var config := fixed_setup.duplicate(true)
	config.gz_deputy = vice
	return _start(seed_value, main, config, "disabled",
		true, true, true, true, true, true, true, true, true, true,
		true, true, true, true, true, null, "", true, false, false, false, true, ruleset)


func _start(seed_value: int, hero_id: String, fixed_setup: Dictionary, opening_redraw := "disabled",
		pc_aoe := false, pc_harvest := false, pc_taoyuan := false, pc_delayed := false, pc_supply := false,
		pc_lightning := false, pc_snatch := false, pc_collateral := false, pc_fire_attack := false,
		pc_chain := false, pc_elemental_sha := false, pc_wine := false, pc_military := false, pc_skills := false,
		pc_card_rules := false, pack_catalog: Variant = null, card_lab := "", pc_guozhan := false, pc_shibei := false,
		pc_relics := false, pc_factions := false, pcgz := false, practice_ruleset := PracticeData.RULESET,
		military_mode := "", native_hero_revision_name := "") -> bool:
	var native_hero_rules := not native_hero_revision_name.is_empty()
	var pc_yongjian: bool = card_lab == Y.RULESET
	var pc_special: bool = card_lab == C.Special.RULESET
	var hulao: bool = card_lab in [V.HULAO, A.MYTH]
	var yuanshou := E.is_yuanshou(card_lab)
	var midautumn := card_lab in MA.RULESETS
	var huan_skills: bool = card_lab == MA.SKILL_RULESET
	var junwei := card_lab in J.RULESETS
	var army := Army.MODES.has(military_mode)
	var seat_count := PracticeData.SEATS if pcgz else (J.SEATS if junwei else (MA.SEATS if midautumn
		else (E.YUANSHOU_ROLES.size() if yuanshou else _seat_count)))
	if _one!=null:seat_count=2
	if army:
		seat_count = Army.seat_count(military_mode)
		if fixed_setup.keys().any(func(k: Variant) -> bool: return k not in ["roles", "heroes", "hp", "deck", "avatar_pools", "avatar_policy", "weipo_zhinang", "pregame", "god_faction"]):
			return false
	var lord_first := {}
	if fixed_setup.has("pregame") or fixed_setup.has("god_faction"):
		if not LordFirst.declared(fixed_setup,military_mode,native_hero_revision_name,hero_id):
			return false
		lord_first = LordFirst.public_opening(seed_value)
		if lord_first.is_empty() or hero_id == lord_first.lord_hero:
			return false
	if fixed_setup.has("weipo_zhinang"):
		if (not army or native_hero_revision_name != HeroBatch.REVISION_B5_V1
				or _compatible_form_revision not in [NATIVE_092_CAST_RULES, NATIVE_095_CAST_RULES, NATIVE_097_CAST_RULES, NATIVE_099_CAST_RULES, NATIVE_100_CAST_RULES, NATIVE_101_CAST_RULES, NATIVE_102_CAST_RULES, NATIVE_104_CAST_RULES, NATIVE_105_CAST_RULES, NATIVE_106_CAST_RULES, NATIVE_107_CAST_RULES, NATIVE_108_CAST_RULES, NATIVE_109_CAST_RULES, NATIVE_110_CAST_RULES, NATIVE_111_CAST_RULES, NATIVE_112_SHIDI_RULES]
				or not Advisers5.valid_weipo_names(fixed_setup.weipo_zhinang)):
			return false
	var roster := HeroBatch.roster(native_hero_revision_name) if native_hero_rules else C.identity_heroes(pc_skills)
	if _one!=null:roster=Sup.profiles().map(func(id:int)->String:return HeroBatch.key(id))
	if fixed_setup.has("avatar_policy"):
		var requested: Variant = fixed_setup.avatar_policy
		if not army or native_hero_revision_name != HeroBatch.REVISION_B5_V1 or (fixed_setup.size() != 1 and lord_first.is_empty()):
			return false
		if requested not in [Avatar.Catalog.MOBILE, Avatar.Catalog.FREE] or hero_id not in [HeroBatch.key(56),HeroBatch.key(480)]:
			return false
		if requested == Avatar.Catalog.FREE and hero_id != HeroBatch.key(480): return false
		roster.append(hero_id)
	if not lord_first.is_empty() and not lord_first.lord_hero.is_empty() and not roster.has(lord_first.lord_hero):
		return false
	var avatar_pools := {}
	if fixed_setup.has("avatar_pools"):
		# Explicit offline fixture, never silently substitute an incomplete
		# hero catalogue for the retail server's Huashen pool.
		if not army or native_hero_revision_name not in [HeroBatch.REVISION_V5, HeroBatch.REVISION_B2_V1, HeroBatch.REVISION_B2_V2, HeroBatch.REVISION_B2_V3, HeroBatch.REVISION_B2_V4, HeroBatch.REVISION_B2_V5, HeroBatch.REVISION_B2_V6, HeroBatch.REVISION_B2_V7, HeroBatch.REVISION_B2_V8, HeroBatch.REVISION_B3_V1, HeroBatch.REVISION_B4_V1, HeroBatch.REVISION_B5_V1] or not fixed_setup.get("heroes") is Array:
			return false
		avatar_pools = Avatar.fixture_pool(fixed_setup.avatar_pools, roster)
		if avatar_pools.is_empty():
			return false
		for group: String in avatar_pools:
			var key := HeroBatch.key(int(Avatar.PROFILES[group]))
			var required := 3 if group == "jie" else 2
			var count: int = avatar_pools[group].filter(func(id: int) -> bool: return HeroBatch.key(id) not in fixed_setup.heroes).size()
			if key not in fixed_setup.heroes or count < required:
				return false
			roster.append(key)
	var buchen: bool = card_lab == B.RULESET or junwei
	var country_pairs: Array = B.PAIRS if buchen else (Factions.PAIRS if pc_factions else Gz.PAIRS)
	if junwei:
		country_pairs = J.PAIRS if card_lab == J.RULESET else J.PAIRS.slice(0, J.V1_PAIR_COUNT)
	var country_hp: Array = J.HP if junwei else (B.MAX_HP if buchen else (Factions.MAX_HP if pc_factions else Gz.MAX_HP))
	var country_origins: Array = J.ORIGINS if junwei else (B.ORIGINS if buchen else (Factions.ORIGINS if pc_factions else Gz.ORIGINS))
	var country_half: Array = J.HALF if junwei else (B.HALF_FISH if buchen else (Factions.HALF_FISH if pc_factions else Gz.HALF_FISH))
	if pcgz:
		roster = PracticeData.available(practice_ruleset)
	elif pc_guozhan:
		roster.clear()
		for pair: Array in country_pairs:
			if junwei:
				roster.append(pair[0])
			else:
				roster.append_array(pair)
	if pack_catalog != null:
		# The application only supplies a catalog assembled from verified bytes.
		if (not pack_catalog is Dictionary or not PackFormat.valid_refs(pack_catalog.get("packages"))
				or not pack_catalog.get("heroes") is Dictionary or not pack_catalog.get("skills") is Dictionary):
			return false
		var added: Array = pack_catalog.heroes.keys()
		added.sort()
		for id in added:
			if not id is String or not id.begins_with("pkg_") or roster.has(id):
				return false
		roster.append_array(added)
	if not _players.is_empty() or not roster.has(hero_id) or seed_value < 1 or seed_value > Rng.STATE_COUNT:
		return false
	if not C.OPENING_REDRAW_LIMITS.has(opening_redraw):
		return false
	var setup: Dictionary = {}
	var practice_pair: Array = []
	if pcgz:
		var vice: Variant = fixed_setup.get("gz_deputy")
		if not PracticeData.valid_pair(hero_id, vice, practice_ruleset):
			return false
		practice_pair = [hero_id, vice]
		setup.gz_deputy = vice
		if fixed_setup.has("gz_roster"):
			if not PracticeData.valid_roster(fixed_setup.gz_roster, practice_pair, practice_ruleset):
				return false
			setup.gz_roster = fixed_setup.gz_roster.duplicate(true)
	if card_lab == L.RULESET:
		setup.riddles = L.normalize_bank(fixed_setup.get("riddles"))
		if setup.riddles.is_empty():
			return false
	elif fixed_setup.has("riddles"):
		return false
	if fixed_setup.has("quchong"):
		if card_lab != A.SIEGE or not _whole(fixed_setup.quchong, 0, seat_count - 1):
			return false
		setup.quchong = int(fixed_setup.quchong)
	if fixed_setup.has("quchong_faces"):
		var faces: Variant = fixed_setup.quchong_faces
		if card_lab != A.SIEGE or not faces is Dictionary or faces.size() > A.VEHICLES.size():
			return false
		setup.quchong_faces = {}
		for name in faces:
			var face: Variant = faces[name]
			if (not A.VEHICLES.has(name) or not face is Array or face.size() != 2
					or not C.SUITS.has(face[0]) or not _whole(face[1], 1, 13)):
				return false
			setup.quchong_faces[name] = [String(face[0]), int(face[1])]
	if fixed_setup.has("huan_loadout"):
		if not huan_skills:
			return false
		setup.huan_loadout = HS.loadout(fixed_setup.huan_loadout)
		if setup.huan_loadout.is_empty():
			return false
	if not fixed_setup.is_empty():
		if ((yuanshou or midautumn) and fixed_setup.keys().any(
				func(k: Variant) -> bool: return k not in ["heroes", "hp", "deck", "huan_loadout"])):
			return false
		if pc_guozhan:
			for key in fixed_setup:
				if key not in (["gz_deputy", "gz_roster", "hp", "deck", "first"] if pcgz
						else ["heroes", "hp", "deck", "first"]):
					return false
			if fixed_setup.has("first"):
				if not _whole(fixed_setup.first, 0, seat_count - 1):
					return false
				setup.first = int(fixed_setup.first)
		for key in ["roles", "heroes", "hp", "deck"]:
			if fixed_setup.has(key):
				if not fixed_setup[key] is Array:
					return false
				setup[key] = fixed_setup[key].duplicate(true)
		if setup.has("roles"):
			if hulao:
				return false
			var actual: Array = setup.roles.duplicate()
			for role in actual:
				if not role is String:
					return false
			actual.sort()
			var expected: Array = Army.roles(military_mode) if army else (C.ROLES.duplicate() if _duel_setup.is_empty() else Duel.ROLES.duplicate())
			if _one!=null:expected=[Sup.FIRST,Sup.SECOND]
			expected.sort()
			if actual != expected:
				return false
		if setup.has("heroes"):
			if setup.heroes.size() != seat_count or setup.heroes[0] != hero_id:
				return false
			var used := {}
			for id in setup.heroes:
				if not id is String or not roster.has(id):
					return false
				var key: Variant = Gz.pair_index(id, country_pairs) if pc_guozhan else id
				if used.has(key):
					return false
				used[key] = true
		if setup.has("hp"):
			if setup.hp.size() != seat_count:
				return false
			for seat in range(seat_count):
				if not _whole(setup.hp[seat], 1, 7 if native_hero_rules else (5 if army else 4)):
					return false
				setup.hp[seat] = int(setup.hp[seat])
		if setup.has("deck"):
			var minimum := seat_count * 4 + 2 if army else (26 if junwei or pcgz else (37 if midautumn else 18))
			if setup.deck.size() < minimum or setup.deck.size() > 240:
				return false
			for row in setup.deck:
				if (not row is Array or row.size() < 3 or row.size() > (5 if pc_yongjian or pc_shibei else 4)
						or not C.SUITS.has(row[0]) or not _whole(row[1], 1, 13) or not row[2] is String
						or (not C.CARDS.has(row[2]) and not (pc_yongjian and Y.CARDS.has(row[2]))
							and not (pc_special and C.Special.CARDS.has(row[2]))
							and not (pc_guozhan and Gz.CARDS.has(row[2]))
							and not (pc_shibei and Shibei.CARDS.has(row[2]))
							and not (pc_relics and Relics.CARDS.has(row[2]))
							and not (pc_factions and Factions.CARDS.has(row[2]))
							and not (buchen and B.CARDS.has(row[2]))
							and not (card_lab == L.RULESET and L.CARDS.has(row[2]))
							and not (midautumn and (MA.CARDS.has(row[2]) or row[2] == EC.PILICHE))
							and not V.allows_face(card_lab, row[2]) and not E.allows_face(card_lab, row[2])
							and not A.allows_face(card_lab, row[2]))):
					return false
				if row.size() == 5 and not row[4] is bool:
					return false
				if row.size() > 3:
					var nature: Variant = row[3]
					var typed: bool = (pc_elemental_sha and row[2] == "sha"
						and (C.SHA_NATURES.has(nature) or (pc_yongjian and nature == "stab")))
					if not nature is String or not (typed or (row.size() == 5 and nature == "")):
						return false
				if army and not _military_fixed_print_allowed(row):
					return false
				if yuanshou and not E.yuanshou_has_face(card_lab, row[2], row[3] if row.size() >= 4 else ""):
					return false
				if midautumn and not MA.has_face(card_lab, row[2], row[3] if row.size() >= 4 else ""):
					return false
				if pc_guozhan:
					var nature: String = row[3] if row.size() >= 4 else ""
					var valid_face: bool
					if buchen:
						valid_face = B.has_face(row[2], nature)
					elif pc_factions:
						valid_face = Factions.has_face(row[2], nature)
					elif pc_relics:
						valid_face = Relics.has_face(row[2], nature)
					else:
						valid_face = Shibei.has_face(row[2], nature) if pc_shibei else Gz.has_face(row[2], nature)
					if not valid_face:
						return false
				if not pc_aoe and C.PC_AOE_RESPONSES.has(row[2]):
					return false
				if not pc_harvest and row[2] == "wugu":
					return false
				if not pc_taoyuan and row[2] == "taoyuan":
					return false
				if not pc_delayed and C.definition(row[2]).kind == "delayed":
					return false
				if not pc_supply and row[2] == "bingliang":
					return false
				if not pc_lightning and row[2] == "shandian":
					return false
				if not pc_snatch and row[2] == "shunshou":
					return false
				if not pc_collateral and row[2] == "jiedao":
					return false
				if not pc_fire_attack and row[2] == "huogong":
					return false
				if not pc_chain and row[2] == "tiesuo":
					return false
				if not pc_military and M.RETAIL_ART.has(row[2]):
					return false
				if not pc_wine and row[2] == "jiu":
					return false
				row[1] = int(row[1])

	_seat_count = seat_count
	_military_mode = military_mode
	_native_hero_rules = native_hero_rules
	_hero_extra_origin = -1
	_hero_hand_losses.clear()
	_native_hero_revision = native_hero_revision_name
	_seed = seed_value
	_hero = hero_id
	if fixed_setup.has("avatar_policy"): setup.avatar_policy = fixed_setup.avatar_policy
	if not lord_first.is_empty(): setup.pregame = LordFirst.SCHEME
	if fixed_setup.has("god_faction"): setup.god_faction = fixed_setup.god_faction
	if not avatar_pools.is_empty():
		setup.avatar_pools = avatar_pools
	if fixed_setup.has("weipo_zhinang"):
		setup.weipo_zhinang = fixed_setup.weipo_zhinang.map(func(row: Dictionary) -> Dictionary:
			return {"spell": int(row.spell), "sub_type": int(row.sub_type)})
	_setup = setup
	_opening_redraw = opening_redraw
	_pc_aoe = pc_aoe
	_pc_harvest = pc_harvest
	_pc_taoyuan = pc_taoyuan
	_pc_delayed = pc_delayed
	_pc_supply = pc_supply
	_pc_lightning = pc_lightning
	_pc_snatch = pc_snatch
	_pc_collateral = pc_collateral
	_pc_fire_attack = pc_fire_attack
	_pc_chain = pc_chain
	_pc_elemental_sha = pc_elemental_sha
	_pc_wine = pc_wine
	_pc_military = pc_military
	_pc_skills = pc_skills
	_pc_card_rules = pc_card_rules
	_pc_packs = pack_catalog != null
	_pc_yongjian = pc_yongjian
	_pc_special = pc_special
	_pc_guozhan = pc_guozhan
	_pcgz = pcgz
	_practice_ruleset = practice_ruleset
	_shu = ShuFlow.fresh() if Shu.enabled(self) else {}
	_wu = WuTurn.fresh() if Wu.enabled(self) else {}
	_qun = Qun.fresh() if Qun.enabled(self) else {}
	_pc_shibei = pc_shibei
	_pc_relics = pc_relics
	_pc_factions = pc_factions
	_pc_junwei = junwei
	_advanced = card_lab in A.RULESETS
	_variant = card_lab if _advanced or card_lab in V.RULESETS or card_lab in E.RULESETS or buchen or card_lab == L.RULESET or midautumn else ""
	if midautumn:
		_ma = {"pending_spawn": -1, "wugang": -1}
	if _pc_relics:
		_rel = Rel.fresh_turn()
	if _pc_shibei:
		_sb = Sb.fresh_turn()
	_pack_catalog = pack_catalog.duplicate(true) if _pc_packs else PackFormat.EMPTY
	if _one==null:_rng = Rng.new(seed_value)
	var roles: Array = Army.roles(military_mode) if army else C.ROLES.duplicate()
	if midautumn:
		roles.clear()
		for seat in range(_seat_count):
			roles.append("ma_seat_%d" % seat)
	elif yuanshou:
		roles = E.YUANSHOU_ROLES
	elif hulao:
		roles = V.HULAO_ROLES
	elif _pc_guozhan:
		roles.resize(_seat_count)
		roles.fill("")
	elif setup.has("roles"):
		roles = setup.roles
	else:
		_rng.shuffle(roles)
	var heroes: Array = [hero_id]
	var practice_roster: Array = []
	if pcgz:
		practice_roster = setup.gz_roster if setup.has("gz_roster") else PracticeData.deal(practice_pair, _rng, practice_ruleset)
		heroes = practice_roster.map(func(pair: Array) -> String: return pair[0])
	elif setup.has("heroes"):
		heroes = setup.heroes
	elif _pc_guozhan:
		var pairs: Array = country_pairs.duplicate()
		pairs.remove_at(Gz.pair_index(hero_id, country_pairs))
		_rng.shuffle(pairs)
		for pair: Array in pairs.slice(0, _seat_count - 1):
			heroes.append(pair[0 if junwei else _rng.pick(2)])
	else:
		var pool := roster.duplicate()
		pool.erase(hero_id)
		if not lord_first.is_empty() and not lord_first.lord_hero.is_empty():
			pool.erase(lord_first.lord_hero)
			_rng.shuffle(pool)
			for seat in range(1,_seat_count):
				heroes.append(lord_first.lord_hero if seat == int(lord_first.lord_seat) else pool.pop_front())
		else:
			_rng.shuffle(pool)
			heroes.append_array(pool.slice(0, _seat_count - 1))

	for seat in range(_seat_count):
		var id: String = heroes[seat]
		var pair_id := Gz.pair_index(id, country_pairs) if _pc_guozhan and not pcgz else -1
		var hp_max := (PracticeData.half_points(practice_roster[seat]) >> 1) if pcgz else (4 if huan_skills
			else int(country_hp[pair_id] if _pc_guozhan else _hero_profile(id).hp))
		var start_hp := hp_max
		if _native_batch02_tactics():
			start_hp = int(_hero_profile(id).get("initial_hp", hp_max))
		if army and roles[seat] == "zhu":
			hp_max += 1
			start_hp += 1
		var hand: Array[int] = []
		var p := {
			"id": seat, "hero": id, "role": String(roles[seat]), "hp": start_hp, "max_hp": hp_max,
			"alive": true, "hand": hand, "weapon": -1, "armor": -1, "threat": 0,
		}
		if pcgz:
			Practice.setup_player(p, practice_roster[seat])
			if PracticeData.has_wei(practice_ruleset):
				p.wei_turned = false
		elif _pc_guozhan:
			p.gz_pair = Gz.heroes_for(id, country_pairs)
			p.gz_revealed = 0
			p.gz_origin = country_origins[pair_id]
			p.gz_half = country_half[pair_id]
		if _pc_shibei:
			p.sb_away = false
		if _pc_relics:
			p.gz_fish = 0
		if _pc_delayed:
			p.judgment = []
		if _pc_chain:
			p.linked = false
		if _pc_wine:
			p.wine_ready = false
		if _pc_military:
			for slot in _equip_slots().slice(2):
				p[slot] = -1
		if midautumn:
			Mid.initialize(p)
			if huan_skills:
				HS.initialize(self, p, setup.get("huan_loadout", []))
		if setup.has("hp"):
			p.hp = mini(int(setup.hp[seat]), hp_max)
		if p.role == "zhu" or (_one!=null and p.role==Sup.FIRST):
			_lord = seat
		if seat == 0 and setup.has("god_faction"):
			p.initial_faction = setup.god_faction
		_players.append(p)

	var duel_prints:Array=[]
	if _one!=null:
		duel_prints=Sup.T.PRINTS.keys()
		duel_prints.sort()
	var specs: Array = setup.get("deck", [])
	if _one!=null:
		specs=duel_prints.map(func(i:int)->Array:return Sup.T.face(i))
	elif specs.is_empty():
		if buchen:
			specs = B.DECK
		elif _pc_factions:
			specs = Factions.deck()
		elif _pc_relics:
			specs = Relics.deck()
		elif _pc_guozhan:
			specs = Shibei.DECK if _pc_shibei else Gz.DECK
		elif army:
			specs = Army.Prints.ROWS
		else:
			specs = C.identity_deck(_identity_ruleset())
	var printed := MA.native_prints(card_lab) if midautumn and not setup.has("deck") else []
	for spec: Array in specs:
		var id := _new_physical_card(spec)
		if _one!=null:_cards[id].native_card_id=int(duel_prints[id])
		elif not printed.is_empty():
			_cards[id].native_card_id = int(printed[id][0])
		elif pcgz and not setup.has("deck"):
			_cards[id].native_card_id = int(PracticeData.PRINT_IDS[id])
		elif army and not setup.has("deck"):
			_cards[id].native_card_id = id + 1
		_deck.append(id)
	if _one!=null and not _one_state.print_order.is_empty():
		_deck.clear()
		for id:int in _one_state.print_order:_deck.append(duel_prints.bsearch(id))
	elif not setup.has("deck"):
		_rng.shuffle(_deck)
	if _pc_guozhan:
		_gz_start_seat = int(setup.first) if setup.has("first") else _rng.pick(_seat_count)
	_active = 0 if hulao or yuanshou or midautumn else (_gz_start_seat if _pc_guozhan else _lord)
	if _native_batch02_tactics() and Diplomacy.needs_reseat(self):
		_v5_state.b41_deal_setup = setup.duplicate(true)
		_phase = "native_reseat"
	else:
		_deal_initial(setup, midautumn)
	_pump()
	return true


func _deal_initial(setup: Dictionary, midautumn: bool) -> void:
	_emit("match_start", {"actor": _active})
	if _variant == V.HULAO and not setup.has("deck"):
		for spec: Array in V.HULAO_KIT:
			var id := _new_physical_card(spec)
			_ordering.append(id)
			_equip_ordered(3, id)
	if _variant == A.SIEGE:
		var smith := int(setup.get("quchong", -1 if setup.has("deck") else _lord))
		if smith >= 0:
			_players[smith].ae_foundry = true
	if _variant == E.PVE and not setup.has("deck"):
		EC.hand_initial_wuku(self, 0)
	for offset in range(_seat_count):
		var amount := 4 if _duel_setup.is_empty() else Duel.INITIAL_HAND
		var seat := (_active + offset) % _seat_count
		if _one!=null:amount=DSkills.deal(self,seat,true)
		if _native_batch03():
			amount += SPExchange.added_hand(self, seat)
		if _native_batch05():
			var initial_ids:Array=[]
			_draw(seat,amount+int(midautumn and offset>=5),initial_ids)
			# Ju Jia #292: actual extra opening cards, not a later hand-limit read.
			if _native_condition_hero_rules() and _has_skill(seat,SPExchange.JU) and initial_ids.size()>amount-SPExchange.added_hand(self,seat)+int(midautumn and offset>=5):
				Ledger.skill(self,seat,SPExchange.JU)
			Wen12.opening_hand(self,seat,initial_ids)
		else:_draw(seat, amount + int(midautumn and offset >= 5))
	if _native_v4():
		NativeTurn.initial_marks(self)
	if _native_batch02_advanced():
		Charge.init_pools(self)
	if _native_batch02_shi():
		Shi.initialize(self)
	if _native_batch02_bingshi():
		WeiYan.setup(self)
	if _native_batch02_tactics():
		Zhong.initialize(self)
		MouDaobing.setup(self)
		for seat: int in range(_seat_count):
			MouArmor.starting_shield(self, seat)
	if _native_batch05():Cao15.setup(self)
	_phase = "hero_setup" if _native_v5() else ("opening_hand" if _opening_redraw != "disabled" else "prepare")


func _new_physical_card(spec: Array) -> int:
	var id := _cards.size()
	var card := {"id": id, "suit": String(spec[0]), "rank": int(spec[1]), "type": String(spec[2])}
	if spec.size() > 3 and not String(spec[3]).is_empty():
		card.nature = spec[3]
	if spec.size() == 5 and spec[4]:
		card["lianheng" if _pc_shibei else "gift"] = true
	_cards.append(card)
	return id


## Presentation-only recipe built from the outstanding legal request. Keep
## it out of _choice, frame fingerprints, AI offers and old command IDs.
func _pc_target_draft(d: Dictionary) -> Dictionary:
	if not _native_batch05() or _frames.is_empty(): return {}
	if _native_111_skill_cast_rules() and MouXunYu.quhu_target_open(d):
		return MouXunYu.quhu_target_draft(self, _frames.back(), d)
	if _native_111_skill_cast_rules() and (Campaign.zhan_first(d) or Campaign.zhan_second(d)):
		return Campaign.zhan_target_draft(self, _frames.back(), d)
	if _native_108_skill_cast_rules() and d.kind == Frontier11.ASK and d.effect == Frontier11.HUI:
		return Frontier11.huiyao_draft(self, _frames.back(), d)
	if _native_108_skill_cast_rules() and d.kind == MouCoop.ASK and d.effect == MouCoop.XIE:
		return MouCoop.xieji_draft(self, _frames.back(), d)
	if _native_097_skill_cast_rules() and d.kind == Shi.ASK and d.effect == Shi.TAN: return Shi.tan_targets(d)
	if d.kind == Deng.ASK: return Deng.target_draft(_frames.back(), d)
	if d.kind == MouCrowd.ASK: return MouCrowd.target_draft(_frames.back(), d)
	if _native_081_skill_cast_rules() and d.kind == Tempest.ASK:
		if _native_086_skill_cast_rules() and d.get("effect") == Tempest.TAO:
			return Tempest.wave_targets(_frames.back(), d)
		return Tempest.tingwei_target_draft(_frames.back(), d)
	if _native_082_skill_cast_rules() and d.kind == Cao.ASK: return Cao.target_draft(_frames.back(), d)
	if _native_088_skill_cast_rules() and d.kind == Round4.ASK: return Round4.bi_target_draft(_frames.back(), d)
	return {}


func _phase_discard_edit(actor: int) -> Dictionary:
	if not _native_114_phase_discard_rules() \
			or _choice.get("kind") != "discard" or _choice.get("actor") != actor or _hero_turn.has(Zhao.LIMIT_BATCH):
		return {}
	var n := int(_choice.get("limit_remaining", 0))
	if n <= 0:
		return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(_choice, "discard"), 1, n)
	if not spec.is_empty():
		spec.can_cancel = false
		spec.hint = "弃牌阶段，请弃置%d张手牌" % int(spec.max)
	return spec


func _pc_material_edit(actor: int) -> Dictionary:
	if _choice.get("kind") == "discard":
		return _phase_discard_edit(actor)
	if _choice.get("kind") == "play":
		return Ledger.shenshi_yang_edit(self, actor, _choice)
	if _native_115_equip_material_rules() and _choice.get("kind") in ["axe_pay", "spear_pay"] and int(_choice.actor) == actor:
		return _choice.get("equipment_edit", {})
	if not _native_batch05() or _frames.is_empty() \
			or int(_choice.get("actor", -1)) != actor:
		return {}
	var f: Dictionary = _frames.back()
	if _native_113_hand_exchange_rules() and _choice.kind == NativeHero.CHOICE and _choice.get("effect") == "yiji":
		return NativeHero.yiji_edit(f, _choice)
	if _native_111_skill_cast_rules() and _choice.kind == MouXunYu.ASK and f.step == "quhu_seal":
		return MouXunYu.quhu_seal_edit(self, actor, f, _choice)
	if _native_111_skill_cast_rules() and _choice.kind == Dong11.ASK and f.step == Dong11.X_DISCARD:
		return Dong11.xiongjin_edit(self, actor, f, _choice)
	if _native_111_skill_cast_rules() and _choice.kind == MouStrategy.ASK and f.step == "ming_gift":
		return MouStrategy.mingce_edit(self, f, _choice)
	if _native_110_skill_cast_rules() and _choice.kind == Bells10.ASK and _choice.get("effect") == Bells10.JIN:
		return Bells10.jinfan_edit(self, actor, f, _choice)
	if _native_109_skill_cast_rules() and _choice.kind == MouArmor.ASK and f.step == "ku_gift":
		return MouArmor.kurou_edit(self, f, _choice)
	if _native_109_skill_cast_rules() and _choice.kind == Phases5.ASK and _choice.get("effect") == Phases5.ZHI:
		return Phases5.zhiyan_edit(self, actor, f, _choice)
	if _native_108_skill_cast_rules() and _choice.kind == MouArmor.ASK and f.step == "xia_pay":
		return MouArmor.xiayuan_edit(self, f, _choice)
	if _native_107_skill_cast_rules() and DivineRage.is_fen_hand(_choice):
		return DivineRage.fen_edit(self, f, _choice)
	if _native_107_skill_cast_rules() and _choice.kind == Dong11.ASK and f.step == "joint":
		return Dong11.baoxi_edit(self, actor, f)
	if _native_106_skill_cast_rules() and _choice.kind == Bells10.ASK and f.step == "shoot_spear":
		return Bells10.spear_edit(self, actor, f)
	if _native_105_skill_cast_rules() and DivineCourt.is_pinghe_pay(_choice):
		return DivineCourt.pinghe_edit(self, f, _choice)
	if _native_079_skill_cast_rules() and Zhao.is_fix(_choice):
		return Zhao.forced_material(f, _choice)
	if _native_081_skill_cast_rules() and _choice.kind == Tempest.ASK:
		return Tempest.tingwei_gift_edit(f, _choice)
	if _native_095_skill_cast_rules() and _choice.kind == MouBonds.ASK and _choice.get("effect") == MouBonds.ZW:
		return MouBonds.zhenwei_discard_edit(f, _choice)
	if _native_099_skill_cast_rules() and _choice.kind == MouBonds.ASK and _choice.get("effect") == MouBonds.HY:
		return MouBonds.heyuan_edit(self, f, _choice)
	if _native_082_skill_cast_rules() and _choice.kind == MouBonds.ASK:
		return MouBonds.material_edit(f, _choice)
	if _native_088_skill_cast_rules() and _choice.kind == Round4.ASK:
		return Round4.bi_give_spec(self, f, _choice)
	if _choice.kind == Deng.ASK:
		return Deng.own_cost(f, _choice)
	if _choice.kind == SPGrant.ASK and _phase == "end" and actor == _active and int(f.get("source", -1)) == actor:
		return SPGrant.bijing_edit(f, _choice)
	if _phase != "play" or actor != _active:
		return {}
	if int(f.get("source", -1)) != actor:
		return {}
	match _choice.kind:
		NativeBattle.ASK: return NativeBattle.material_edit(self, actor, f, _choice)
		MouCrowd.ASK: return MouCrowd.material_edit(self, actor, f, _choice)
		MouGovern.ASK: return MouGovern.material_edit(f, _choice)
		SPExchange.ASK: return SPExchange.material_edit(self, actor, f, _choice)
		YJHand.ASK: return YJHand.material_edit(self, actor, f, _choice)
		SPJudge.ASK: return SPJudge.material_edit(self, actor, f, _choice)
		SPStrike.ASK: return SPStrike.material_edit(self, actor, f, _choice)
		SPLegacy.ASK: return SPLegacy.material_edit(self, actor, f, _choice)
		Contest4.ASK: return Contest4.material_edit(self, actor, f, _choice)
		Records4.ASK: return Records4.kujian_edit(self, actor, f, _choice)
		Fu4.ASK: return Fu4.pojiang_edit(self, actor, f, _choice)
		SPPosts.ASK: return SPPosts.mail_edit(self, actor, f, _choice)
		Book4.ASK: return Book4.gift_edit(self, actor, f, _choice)
		Design4.ASK: return Design4.jiaozhao_edit(self, actor, f, _choice)
		YJField.ASK: return YJField.material_edit(f, _choice)
	return {}


func _pc_zone_group(actor: int) -> Dictionary:
	if not _native_batch05() or _frames.is_empty() or int(_choice.get("actor", -1)) != actor:
		return {}
	if _native_088_skill_cast_rules() and _choice.kind == Round4.ASK:
		return Round4.bi_take_spec(self, _frames.back(), _choice)
	if _native_102_skill_cast_rules() and MouGan.is_qixi_strip(_choice):
		return MouGan.qixi_strip_spec(self, _frames.back(), _choice)
	if _native_104_skill_cast_rules() and MouFlow.is_deng_equip(_choice):
		return MouFlow.deng_equip_spec(self, _frames.back(), _choice)
	var target := int(_choice.get("target", -1))
	if target < 0 or target >= _seat_count:
		return {}
	return SkillZone.group_spec(_choice, _frames.back(), _players[target].hand.size())


func _pc_deck_order(actor: int) -> Dictionary:
	if not _native_batch05() or _frames.is_empty() or int(_choice.get("actor", -1)) != actor:
		return {}
	var f: Dictionary = _frames.back()
	if int(f.get("source", -1)) != actor or not f.has("effect") or f.effect != _choice.get("effect", ""):
		return {}
	if f.kind == NativeHero.FRAME and f.step == "arrange" and f.effect in ["guanxing", "jie_guanxing"] \
			and _choice.kind == "pc_hero_skill" and f.top.is_empty() and f.bottom.is_empty():
		var spell := DeckOrder.GUANXING if f.effect == "guanxing" else DeckOrder.JIE_GUANXING
		return {"ids": f.unplaced, "spell": spell, "min_top": 0, "max_top": f.unplaced.size(),
			"end_phase": f.get("end_phase", false)}
	if f.kind == SPStock.FRAME and f.step == "xun_top" and f.effect == SPStock.XUN \
			and _choice.kind == SPStock.ASK and f.top.is_empty() and f.peeked.size() == 4:
		return {"ids": f.peeked, "spell": DeckOrder.XUNXUN, "min_top": 2, "max_top": 2}
	if f.kind == Deck4.FRAME and f.step == "yu_top" and f.effect == Deck4.YU \
			and _choice.kind == Deck4.ASK and f.top.is_empty() and f.bottom.is_empty():
		return {"ids": f.seen, "spell": DeckOrder.YUHUA, "min_top": 0, "max_top": f.seen.size()}
	return {}


func submit(actor: int, request_id: int, revision: int, option_id: String) -> Dictionary:
	if _choice.is_empty() or revision != int(_choice.revision) or request_id != int(_choice.request_id):
		return {"ok": false, "reason": "stale_request"}
	var cohort: bool = _variant == L.RULESET and _choice.kind == LR.ANSWER
	if not (_choice.rl_pending.has(actor) if cohort else actor == int(_choice.actor)):
		return {"ok": false, "reason": "wrong_actor"}
	if _variant in MA.RULESETS and _players[actor].ma_npc:
		return {"ok": false, "reason": "npc_actor"}
	var selected: Dictionary = {}
	if _choice.kind == Wind.BOARD:
		selected = Wind.input_option(_frames.back(), option_id)
	elif _choice.kind == Book.BOARD:
		selected = Book.input_option(_frames.back(), option_id)
	elif _choice.kind == Majun.BOARD:
		selected = Majun.input_option(_frames.back(), option_id)
	elif _choice.kind == Hanhua.BOARD:
		selected = Hanhua.input_option(_frames.back(), option_id)
	elif _choice.kind == Pang.BOARD:
		selected = Pang.input_option(_frames.back(), option_id)
	elif _native_110_skill_cast_rules() and not _frames.is_empty() and option_id.begins_with(NativeTurn.GONGXIN_MOVE_PREFIX):
		selected = NativeTurn.gongxin_receipt(self, _frames.back(), _choice, option_id)
	elif _native_110_skill_cast_rules() and _choice.kind == Wang11.ASK and not _frames.is_empty() and option_id.begins_with(Wang11.BET_PREFIX):
		selected = Wang11.bet_receipt(self, _frames.back(), _choice, option_id)
	elif _native_109_skill_cast_rules() and not _frames.is_empty() and option_id.begins_with(Raiders.POXI_BATCH_PREFIX):
		selected = Raiders.poxi_receipt(self, _frames.back(), _choice, option_id)
	elif _native_108_skill_cast_rules() and option_id.begins_with(Divine.YE_CAST_PREFIX):
		selected = Divine.yeyan_receipt(self, actor, _choice, option_id)
	elif _native_shi_zhouyu_forms() and _choice.kind == Zhou.ASK and option_id.begins_with(Zhou.GROUP):
		selected = Zhou.input_group(self, actor, _frames.back(), option_id)
	elif _native_shi_weiyan_forms() and _choice.kind == WeiYan.ASK and _choice.stage == WeiYan.HAO_OFFER and option_id.begins_with(WeiYan.PAY):
		selected = WeiYan.input_hao(self, actor, option_id)
	elif _native_batch05() and _choice.kind == Dress.ASK and not _frames.is_empty() and option_id.begins_with(Dress.TAKE_PREFIX):
		selected = Dress.checked_dongjiao(self, _frames.back(), _choice, option_id)
	elif _native_084_skill_cast_rules() and option_id.begins_with(Yu.DAO_PREFIX):
		selected = Yu.input_dao(self, _choice, actor, option_id)
	elif _native_086_skill_cast_rules() and not _frames.is_empty() and option_id.begins_with(Guo.QING_PREFIX):
		selected = Guo.input_qing(self, _frames.back(), _choice, actor, option_id)
	elif _native_087_skill_cast_rules() and not _frames.is_empty() and option_id.begins_with(JiTrio.KAI_SELF_PREFIX):
		selected = JiTrio.input_kaigong_self(self, _frames.back(), _choice, actor, option_id)
	elif _native_092_skill_cast_rules() and Advisers5.weipo_handles(option_id):
		selected = Advisers5.checked_weipo(self, actor, _choice, option_id)
	elif (_native_095_skill_cast_rules() and _choice.kind == MouBonds.ASK and not _frames.is_empty()
			and option_id.begins_with(MouBonds.ZW_EFFECT_PREFIX)):
		selected = MouBonds.zhenwei_effect_receipt(self, _frames.back(), _choice, option_id)
	elif _native_097_skill_cast_rules() and _choice.kind == Shi.ASK and option_id.begins_with(Shi.TAN_STRIP_PREFIX):
		selected = Shi.tan_strip_receipt(self, _choice, option_id)
	elif _native_100_skill_cast_rules() and not _frames.is_empty() and option_id.begins_with(DivineCourt.PO_DAMAGE_PREFIX):
		selected = DivineCourt.powei_damage_receipt(self, _frames.back(), _choice, option_id)
	elif _native_089_skill_cast_rules() and _choice.kind == Ordinance5.ASK and not _frames.is_empty() and Ordinance5.handles(option_id):
		selected = Ordinance5.checked_choice(self, _frames.back(), _choice, option_id)
	elif _native_082_skill_cast_rules() and _choice.kind == Cao.ASK and _choice.stage == "si_assign":
		selected = Cao.input_distribution(self, _frames.back(), _choice, option_id)
	elif _native_083_skill_cast_rules() and _choice.kind == Cao.ASK and _choice.stage == Cao.SI_RECOVER:
		selected = Cao.input_recovery(self, _frames.back(), _choice, option_id)
	elif option_id.begins_with(MaterialEdit.PREFIX):
		var spec := Dress.caiqiu_material_edit(_frames.back(), _choice) \
				if _choice.kind == Dress.ASK and not _frames.is_empty() and int(_frames.back().source) == actor \
				else _pc_material_edit(actor)
		selected = MaterialEdit.checked_choice(spec, option_id)
		if _choice.kind == "play":
			var diplomatic := Diplomacy.dingzhou_receipt(self, actor, _choice, option_id) if _native_106_skill_cast_rules() else {}
			if not diplomatic.is_empty():
				# Untagged material IDs cannot distinguish two simultaneously
				# legal skills; never accidentally pay or cast the other one.
				selected = diplomatic if selected.is_empty() else {}
			elif not selected.is_empty():
				# 151 has one material and a required target; 1571 has no target.
				selected.action = Ledger.PLAY
				selected.skill = "shenshi"
				selected.card = int(selected.materials[0])
			elif _native_090_skill_cast_rules():
				selected = MaterialEdit.checked_choice(SPCharge.huan_recast_edit(self, actor, _choice), option_id)
				if not selected.is_empty():
					selected.action = SPCharge.HUAN_RECAST
					selected.skill = SPCharge.HUAN
	elif option_id.begins_with(SkillZone.GROUP):
		selected = SkillZone.checked_group(_pc_zone_group(actor), option_id)
	elif TargetDraft.handles(option_id):
		if _native_091_skill_cast_rules() and _choice.kind == "play":
			selected = Advisers5.checked_jian_pair(self, actor, _choice, option_id)
			if _native_095_skill_cast_rules() and selected.is_empty():
				selected = MouBonds.zhenwei_target_receipt(_choice, option_id)
		else:
			selected = TargetDraft.checked_choice(_pc_target_draft(_choice), option_id)
	elif DeckOrder.matches_key(option_id):
		selected = DeckOrder.checked_choice(_pc_deck_order(actor), option_id)
	elif (_native_102_skill_cast_rules() and MouGan.is_qixi_strip(_choice)) \
			or (_native_104_skill_cast_rules() and MouFlow.is_deng_equip(_choice)):
		# Zone rows advertise eligibility; only the validated group pays.
		return {"ok": false, "reason": "not_offered"}
	elif _native_079_skill_cast_rules() and Zhao.is_fix(_choice):
		# Single-card options describe eligibility; only the batch receipt pays.
		return {"ok": false, "reason": "not_offered"}
	else:
		for opt: Dictionary in _choice.options:
			if opt.id == option_id:
				if (_native_111_skill_cast_rules() and opt.action == "choose_peer"
						and (MouXunYu.quhu_target_open(_choice) or Campaign.zhan_first(_choice) or Campaign.zhan_second(_choice))):
					break
				if (_native_097_skill_cast_rules() and _choice.kind == Shi.ASK and _choice.effect == Shi.TAN
						and _choice.stage in ["tan_strip_target", "tan_fire_peer"]):
					break # portraits describe eligibility; only an explicit grouped receipt can commit
				if _native_084_skill_cast_rules() and opt.action == Yu.DAO:
					break # old declaration alone is not a legal live command
				if _native_086_skill_cast_rules() and ((opt.action == "strip" and _choice.kind == Guo.ASK
						and _choice.get("stage") == "qing_choice" and _choice.get("effect") == Guo.QING)
						or (opt.action == "wave_target" and _choice.kind == Tempest.ASK
								and _choice.get("stage") == "wave_peers" and _choice.get("effect") == Tempest.TAO)):
					break # portrait/branch drafts may not commit an intermediate choice
				if _native_087_skill_cast_rules() and _choice.kind == JiTrio.ASK and _choice.get("effect") == JiTrio.KAI \
						and _choice.get("stage") == "kai_cards" and opt.action in ["sp_ji_kai_pick", "sp_ji_kai_swap"]:
					break # new self draft never accepts partial card selections
				if _native_088_skill_cast_rules() and _choice.kind == Round4.ASK and _choice.get("effect") == Round4.BI \
						and opt.action in ["sp4_campaign_peer", "sp4_campaign_go", "sp4_campaign_take", "sp4_campaign_card"]:
					break # no transmission or mutation of partial target/material choices
				if _native_089_skill_cast_rules() and _choice.kind == Ordinance5.ASK and not Ordinance5.allows_raw(_choice, opt):
					break # stock Sun Shao effect/portrait drafts are local until committed
				if _native_090_skill_cast_rules() and opt.action == SPCharge.HUAN_EDIT:
					break # play affordance cannot start or commit a recast by itself
				if _native_091_skill_cast_rules() and opt.action == Advisers5.PLAY and opt.get("skill") == Advisers5.JIAN:
					break # the play affordance is only local; no partial receipt
				if _native_092_skill_cast_rules() and opt.action == Advisers5.PLAY and opt.get("skill") == Advisers5.WEI:
					break # the portrait / attached button is only a local draft
				if _native_095_skill_cast_rules() and opt.action == MouBonds.PLAY and opt.get("skill") == MouBonds.ZW:
					break # target previews are not confirmed portrait receipts
				if (_native_095_skill_cast_rules() and _choice.kind == MouBonds.ASK
						and _choice.get("effect") == MouBonds.ZW and _choice.get("stage") == "zw_seal"
						and opt.action != "pass"):
					break # legal candidate IDs are not intermediate receipts
				selected = opt
				break
	if selected.is_empty():
		return {"ok": false, "reason": "not_offered"}

	var kind: String = _choice.kind
	_commands.append({"actor": actor, "request_id": request_id, "revision": revision, "option": option_id})
	_revision += 1
	_private_hand_departures.clear()
	if cohort:
		LR.answer(self, _frames.back(), actor, selected)
	elif _native_batch03() and selected.action == SPGrant.AO_ACTION:
		var previous := _choice
		_choice = {}
		SPGrant.begin_ao(self, actor, selected, previous)
	else:
		_choice = {}
		_apply(kind, actor, selected)
	_pump()
	return {"ok": true, "revision": _revision}


# The native client switches among seats owned by the same two players. Use
# these entry points for a controller-facing table; the base seat API is
# also used by the replay and trusted AI controllers.
func view_for_yuanshou_player(player_index: int, focused_seat: int) -> Dictionary:
	if not _owns_yuanshou_seat(player_index, focused_seat):
		return {}
	var projection := view_for(focused_seat)
	projection.owned_seats = [player_index, player_index + 2, player_index + 4]
	return projection


func submit_yuanshou(player_index: int, actor: int, request_id: int, revision: int, option_id: String) -> Dictionary:
	if not _owns_yuanshou_seat(player_index, actor):
		return {"ok": false, "reason": "seat_owner"}
	return submit(actor, request_id, revision, option_id)


func _owns_yuanshou_seat(player_index: int, seat: int) -> bool:
	return E.is_yuanshou(_variant) and player_index in [0, 1] and seat >= 0 and seat < _seat_count and seat % 2 == player_index


## Advice for the AI only. Reconstruct from this seat's accepted, local input,
## not hidden cards, random retries or new serialized game state. A player may
## immediately reopen a canceled skill; a bot tries its other legal plays first.
func _recently_canceled_openers(seat: int) -> Array[String]:
	var result: Array[String] = []
	var canceled := false
	for i in range(_commands.size()-1, -1, -1):
		var cmd: Dictionary = _commands[i]
		if int(cmd.actor) != seat:
			break
		var id := String(cmd.option)
		var action := id.get_slice(":", 0)
		if action == "pass":
			canceled = true
		elif ((action.begins_with("pc_native_") and action.ends_with("_play"))
				or (_native_batch04() and action == MouXunYu.PLAY)):
			if not canceled:
				break
			if id not in result:
				result.append(id)
			canceled = false
		elif not canceled or action in ["use","respond","end","discard","aim"]:
			break
	return result


func _note_turn_hand_red_tag(actor: int, id: int, spell: int) -> void:
	if actor != _active or id < 0 or not _players[actor].hand.has(id):
		return
	if _turn_hand_red_epoch != _turn:
		_turn_hand_red_epoch = _turn
		_turn_hand_red_tags.clear()
	var tags: Array = _turn_hand_red_tags.get(id, [])
	if spell not in tags:
		tags.append(spell)
		_turn_hand_red_tags[id] = tags


func view_for(seat: int) -> Dictionary:
	if _one!=null and _players.is_empty():return Sup.draft_view(self,seat)
	var visible: Array[Dictionary] = []
	if _players.is_empty():
		return {}
	var hand: Array[Dictionary] = []
	var cargo: Array[Dictionary] = []
	var major: Array = Sb.major_camps(self) if _pc_shibei else []
	for p in _players:
		var owned := int(p.id) == seat and (_variant not in MA.RULESETS or not bool(p.ma_npc))
		var show_role: bool = (_variant in [V.HULAO, A.MYTH] or _variant in MA.RULESETS or E.is_yuanshou(_variant)
			or _one!=null or not _duel_setup.is_empty() or owned or (not p.alive and not Court.waiting(p)) or p.role == "zhu" or not _winner.is_empty())
		var state := {
			"id": p.id, "hero": p.hero, "role": p.role if show_role else "",
			"alive": p.alive, "hp": p.hp, "max_hp": p.max_hp, "hand_count": p.hand.size(),
			"weapon": _public_card(int(p.weapon)), "armor": _public_card(int(p.armor)), "threat": p.threat,
		}
		if _native_shi_zhouyu_forms():
			Zhou.project_portrait(self, p, state)
		if _native_batch04():
			Stupa4.project_portrait(self, p, state)
		if _pc_guozhan:
			Country.project_player(p, state, owned)
			if _pcgz:
				Practice.project_player(p, state, owned)
				if Shu.enabled(self):
					ShuFlow.project_player(p, state)
				if WeiRules.enabled(self):
					state.wei_turned = bool(p.wei_turned)
				if Qun.enabled(self):
					state.qun_severed = int(p.get("qun_severed", 0))
				var basic: int = WuTurn.limit(self, int(p.id), int(p.hp)) if Wu.enabled(self) else int(p.hp)
				state.hand_limit = basic + int(_practice.get("fish_bonus", 0) if int(p.id) == _active else 0)
				if Wu.enabled(self):
					for pile: String in ["wu_jie", "wu_chuang"]:
						if p.has(pile):
							state[pile] = p[pile].map(func(id: int) -> Dictionary: return _public_card(id))
		if _pc_shibei:
			state.away = p.sb_away
			state.major = not p.sb_away and p.alive and major.has(p.role)
			state.reveal_locked = Sb.reveal_locked(self, int(p.id))
		if _pc_relics:
			state.gz_fish = p.gz_fish
			state.hand_limit = Rel.hand_limit(self, int(p.id))
		if _pc_delayed:
			state.judgment = []
			for pending: Dictionary in p.judgment:
				state.judgment.append({"card": _judgment_face(int(pending.id), _pending_effect(pending)), "source": int(pending.source)})
		if _pc_chain:
			state.linked = p.linked
			if state.linked and _native_tingwei_link_sources.has(int(p.id)):
				state.pc_tingwei_link_source = _native_tingwei_link_sources[int(p.id)]
		if _pc_wine:
			state.wine_ready = p.wine_ready
		if _pc_military:
			var stored := _cargo_for(int(p.id))
			for slot in _equip_slots().slice(2):
				state[slot] = _public_card(int(p[slot]))
			state.cargo_count = stored.size()
			if owned:
				for id: int in stored:
					cargo.append(_public_card(id))
		if _native_hero_rules:
			state.profile = HeroBatch.profile(p.hero)
			if _native_batch03() and p.alive:
				ShanJia.project(self, int(p.id), state)
			if _native_batch02_shi():
				Shi.project(self, p, state)
			if _native_batch02_bingshi():
				Yu.project(self, p, state, owned)
				WeiYan.project(self, p, state, owned)
			if _native_batch02_routes():
				if p.has("b6_si_tax"):
					state.sijian_tax = p.b6_si_tax
				if p.has("b6_xiu_limit"):
					state.xiugeng_limit_bonus = p.b6_xiu_limit
				if not p.get("b6_xiu_records", {}).is_empty():
					state.xiugeng = p.b6_xiu_records.duplicate()
				if p.get("b6_chenshe_lost", false):
					state.lost_skills = state.get("lost_skills", []) + [Guo.CHEN]
				var kept := Ledger.pile(self, int(p.id), Huang.PILE)
				if not kept.is_empty():
					state.duanyang = kept.map(_public_card)
			if _native_batch02_advanced():
				if p.has("initial_faction"):
					state.profile.faction = _effective_faction(int(p.id))
				if p.has("charge_cap"):
					state.charge = p.charge
					state.charge_cap = p.charge_cap
				if p.has("b3_yanyan_yin"):
					state.juzhan = {"side": "yin" if p.b3_yanyan_yin else "yang", "count": p.b3_yanyan_count,
						"extra_sha": p.get("b3_yanyan_extra_sha", 0)}
			if _native_batch02_tactics():
				MouTong.project(p, state)
				MouStrategy.project(self, p, state)
				MouShu.project(p, state)
				MouWei.project(p, state)
				MouArcher.project(p, state)
				MouArmor.project(p, state)
				MouGovern.project(p, state)
				MouRenQi.project(p, state)
				MouDaobing.project(p, state)
				MouDaqiao.project(self, int(p.id), state)
				MouLiuBei.project(p, state)
				MouYangWei.project(self, int(p.id), state)
				MouZhuge.project(p, state, owned)
				MouJiang.project(self, int(p.id), state)
				MouMartial.project(self, int(p.id), state)
				MouCoop.project(self, int(p.id), state)
				Divine.project(self, int(p.id), state)
				DivineRage.project(self, int(p.id), state)
				if p.has("b41_wuqin"):
					state.wuling = p.b41_wuqin.duplicate()
				if p.has("b43_camp"):
					state.raid_camp = int(p.b43_camp)
				if p.has("b43_duo_loan"):
					state.duorui_loan = p.b43_duo_loan.duplicate()
				if p.has("b42_jun"):
					state.stratagem_marks = int(p.b42_jun)
				if p.has("b39_ren"):
					state.endurance_marks = int(p.b39_ren)
				MouMarks.project(self, int(p.id), state)
				MouDeck.project(self, int(p.id), state, owned)
				MouJia.project(self, int(p.id), state)
				MouShang.project(self, int(p.id), state)
				if p.has("b9_yin_skill"):
					state.replicated_skill = HeroBatch.skill_row(int(p.b9_yin_skill))[0]
				if p.has("b9_he_lost"):
					state.lost_skills = state.get("lost_skills", []) + p.b9_he_lost
				if p.has("b9_xiong_branch"):
					state.xiongzi_branch = p.b9_xiong_branch
				if p.has("b9_wu_names"):
					state.wuyi_types = p.b9_wu_names.duplicate()
					if Zhao.has_native_presentation(self, int(p.id)):
						state.pc_wuyi_library = state.wuyi_types.duplicate()
						if Zhao.names(self, int(p.id)) >= 4:
							state.pc_wuyi_face_frame = true
							if owned:
								state.pc_wuyi_hand_longlin = true
				if p.has("b8_gong_skills"):
					state.temporary_skills = p.b8_gong_skills.keys()
				if p.has("b8_ke_level"):
					state.kechang = p.b8_ke_level
				if p.has("b8_si_left"):
					state.sizi_turns = p.b8_si_left
				if p.has("b8_xie_bonus"):
					state.xiezhi = p.b8_xie_bonus
				if p.get("b8_ni_turn", -1) == _turn:
					state.nigu = p.b8_ni_left
			if _native_v5():
				Avatar.project(self, p, state, owned)
				if p.has("v5_closed"):
					state.closed_areas = p.v5_closed.duplicate()
				if p.get("v5_nonlocked_off", -1) == _turn or (_native_batch02_tactics() and p.has("b44_wei_lock_from")):
					state.nonlocked_disabled = true
				if _native_batch02_tactics() and p.has("b44_ting"):
					state.ting = int(p.b44_ting)
				if p.get("v5_no_hand_turn", -1) == _turn:
					state.hand_use_locked = true
				for key: String in p.get("v5_piles", {}):
					var cards: Array = p.v5_piles[key]
					if not cards.is_empty():
						if not state.has("general_piles"):
							state.general_piles = {}
						state.general_piles[key] = {"count": cards.size()}
						var secret_si := _native_batch02_tactics() and key.begins_with(Cao.PREFIX)
						var show_pile_faces := (seat == int(key.trim_prefix(Cao.PREFIX))) if secret_si else (
							owned or key == "rong" or (_native_batch02_tactics() and (key.begins_with(MouGan.PILE) or key in [MouZhuge.PILE, MouMartial.PILE, MouMarks.PILE, MouDeck.JING_PILE, Book.PILE]))
							or (_native_batch02_advanced() and ZhouFei.can_see_pile(key, seat)))
						if _native_batch05() and key==Zhou13.PILE:show_pile_faces=true
						if _native_batch04() and key in [Classics4.PILE,Front4.BREW,FieldCards4.PILE,Decree4.PILE,Letter4.PILE]:show_pile_faces=true
						if _native_batch03() and key in [SPParcel.PEN, SPJudge.CURSE, SPWard.PIN]:
							show_pile_faces = false
						if _native_batch03() and key in [SPJudge.RICE, SPWard.DANCE, SPWard.BLADE, SPChambers.WATCH, SPChambers.CHOU, SPRecon.SQUARE]:
							show_pile_faces = true
						if _native_batch05() and key in [Books5.PI,Bells10.PILE]:show_pile_faces=true
						if _native_batch04() and key in [Fu4.JUE,Piles4.JI,Piles4.SI,Piles4.QUAN,War4.MU]:
							show_pile_faces=true
						if _native_batch04() and key==YJSeal.KUANG:
							show_pile_faces=false
						var library := Stupa4.project_library(key) if _native_batch04() else {}
						if secret_si and _native_083_skill_cast_rules():
							# Public BuffArea number totals every source. Opening the
							# library additionally needs an effective skill AND known
							# IDs. Merely acquiring 1642 cannot deanonymize other buckets.
							state.pc_sifeng_count = int(state.get("pc_sifeng_count", 0)) + cards.size()
							show_pile_faces = show_pile_faces and _has_skill(seat, Cao.SI)
							if show_pile_faces:
								library = {"label": "伺锋", "tag": 0, "separate_count": true}
						if not library.is_empty():
							state.general_piles[key].library = {"label": library.label, "tag": library.tag}
							if library.get("separate_count", false):
								state.general_piles[key].library.separate_count = true
						if show_pile_faces or library.get("public_faces", false):
							state.general_piles[key].faces = cards.map(func(id: int) -> Dictionary: return _public_card(id))
			if p.get("hero_face_down", false):
				state.face_down = true
			if _native_mou_fanjian_declaration():
				MouDisclose.project_fanjian(self, int(p.id), state)
			if _native_v3():
				for pile: String in ["hero_buqu", "hero_wounds"]:
					if p.has(pile):
						state[pile] = p[pile].map(func(id: int) -> Dictionary: return _public_card(id))
				if p.get("hero_severed", false):
					state.skills_disabled = true
				if _native_batch04():
					if _native_batch05():
						Sima22.project(p,state)
						Forecast20.project(self,int(p.id),seat,state)
						if Rulers4.lost(p,Household19.YAN):
							state.lost_skills=state.get("lost_skills",[])+[Household19.YAN]
							state.xingxue_level=2
						if p.has("j19_an_holder"):state.anguo_holder=int(p.j19_an_holder)
					if Rulers4.lost(p,Rulers4.YAN):state.lost_skills=state.get("lost_skills",[])+[Rulers4.YAN]
					if Mission4.lost(p,Mission4.XUE):state.lost_skills=state.get("lost_skills",[])+[Mission4.XUE]
					if p.has("sp4_mission_result"):state.weiming_result=p.sp4_mission_result
					if _native_100_skill_cast_rules(): DivineCourt.project_powei_mission(p, state)
					if p.has("sp4_mission_seats"):state.weiming_seats=p.sp4_mission_seats.duplicate()
					if p.has("sp4_luan_sources"):state.luanqun_sources=p.sp4_luan_sources.duplicate()
				if _native_batch04() and p.has("sp4_shen_lost"):
					state.lost_skills = state.get("lost_skills", []) + p.sp4_shen_lost.filter(func(key:String)->bool:return Court4.lost(p,key))
				if p.has("hero_gained"):
					state.gained_skills = p.hero_gained.duplicate()
					# PlayerBuffExtend.lua:611–620. Recovery removes the live seal, not the curse.
					if _native_condition_hero_rules() and p.alive and int(p.hp)==1 and _has_skill(int(p.id),"chanyuan"):
						state.chanyuan_seal=true
				if _native_batch03() and p.alive:
					SPExchange.project(self, int(p.id), state)
					SPVitals.project(self, int(p.id), state)
					SPTalisman.project(self, int(p.id), state)
					SPAccord.project(self, int(p.id), state, owned)
					SPRaid.project(self, int(p.id), state)
					SPParcel.project(self, int(p.id), state)
					SPMomentum.project(self, int(p.id), state)
					SPWard.project(self, int(p.id), state)
					SPField.project(self, int(p.id), state)
					SPLinks.project(self, int(p.id), state)
					SPTargets.project(self, int(p.id), state)
				SPRecon.project(self, int(p.id), seat, state)
				SPPosts.project(self, int(p.id), seat, state)
				SPPhase.project(self, int(p.id), state)
				SPView.project(self, int(p.id), state)
				SPGrant.project(self, int(p.id), seat, state)
				SPKin.project(self, int(p.id), state)
				SPTrial.project(self, int(p.id), state)
				SPCharge.project(self, int(p.id), state)
				Court.project(self, int(p.id), state)
				Dress.project(self, int(p.id), seat, state)
				Hanhua.project(self, int(p.id), state)
				Foundry.project(self, int(p.id), state)
				if _native_batch04():
					if p.has("b4_wu"):state.wu_marks=p.b4_wu.duplicate()
					Book4.project(p,state)
					Commission4.project(p,state)
					Seal4.project(p,state)
					Gold4.project(self,int(p.id),state)
					if _native_batch05():
						Diligence5.project(self, int(p.id), state)
						Transforms5.project(self, int(p.id), state)
						Court5.project(self, int(p.id), state)
						Ordinance5.project(self, int(p.id), state)
						if _native_089_skill_cast_rules():
							ChenQun.project_status(self, int(p.id), state)
						Advisers5.project(self, int(p.id), state, owned)
						Life5.project(self, int(p.id), state)
						Res5.project(self,int(p.id),state)
						Drill6.project(self,int(p.id),state)
						Parley7.project(self,int(p.id),state)
						Vanguard7.project(self,int(p.id),state)
						Wild7.project(self,int(p.id),state)
						Envoy8.project(self,int(p.id),state)
						Appraise8.project(self,int(p.id),state)
						Mission8.project(self,int(p.id),state)
						Star10.project(self,int(p.id),state)
						Post9.project(self,int(p.id),state)
						Jewels9.project(self,int(p.id),state,owned)
						Province9.project(self,int(p.id),state)
						Wen9.project(self,int(p.id),state)
						Frontier11.project(self,int(p.id),state)
						Front12.project(self,int(p.id),state)
						Min12.project(self,int(p.id),state)
						if p.has("jie_wine_total"):state.chengzhang_total=int(p.jie_wine_total)
						if p.get("jie_wine_awake",false):state.jiushi_level=2
						Hand16.project(self,int(p.id),state)
						Cao15.project(self,int(p.id),state)
						if owned and not state.profile.is_empty():
							state.native_skill_buttons = _own_native_skill_buttons(int(p.id), state.profile)
						Turns14.public_marks(self,int(p.id),state)
						Fa11.project(self,int(p.id),state)
						Dong11.project(self,int(p.id),state)
						Wang11.project(self,int(p.id),state)
						Regent9.project(self,int(p.id),state)
						Command6.project(self,int(p.id),state)
						Conduct6.project(self,int(p.id),state)
						Ren5.project(self,int(p.id),state)
						Oath5.project(self,int(p.id),state)
					Design4.project(self,int(p.id),state)
					Records4.project(self,int(p.id),state)
					Round4.project(self,int(p.id),state)
					Decree4.project(self,int(p.id),state)
					Mobil4.project(self,int(p.id),state)
					Omens4.project(self, int(p.id), state)
					SPFour.project(self, int(p.id), state)
				Counsel.project(self, int(p.id), seat, state)
				JiTrio.project(self, int(p.id), state)
				SPSchemes.project(self, int(p.id), state)
				if _native_batch02_tactics() and p.has("b45_emote"):
					state.interaction_set = String(p.b45_emote)
				if _native_batch02_tactics() and p.has("b46_yufeng_pending"):
					state.wind_pending = int(p.b46_yufeng_pending)
				state.hand_limit = _native_hand_limit(int(p.id), int(p.hp))
				if _native_v4():
					if p.has("hero_fields"):
						state.field_cards = p.hero_fields.map(func(id: int) -> Dictionary: return _public_card(id))
					if p.has("hero_orange"):
						state.oranges = int(p.hero_orange)
					if p.has("v4_qianxun_cards"):
						state.set_aside_count = p.v4_qianxun_cards.size()
		elif _pc_packs and _pack_catalog.heroes.has(p.hero):
			state.profile = _pack_catalog.heroes[p.hero].duplicate(true)
		elif _pc_junwei and J.HEROES.has(state.hero):
			state.profile = J.HEROES[state.hero].duplicate(true)
		elif (_variant == B.RULESET or _pc_junwei) and B.HEROES.has(state.hero):
			state.profile = B.HEROES[state.hero].duplicate(true)
		elif _pc_factions and Factions.HEROES.has(state.hero):
			state.profile = Factions.HEROES[state.hero].duplicate(true)
		if not _variant.is_empty():
			CV.project_player(self, int(p.id), state)
		if _advanced or _pc_junwei or _native_batch03():
			AE.project(self, int(p.id), state)
		if E.is_yuanshou(_variant):
			state.player_index = int(p.id) % 2
			state.native_seat = E.native_seat(int(p.id))
			state.post = "commander" if E.is_commander(int(p.id)) else "vanguard"
		if _variant in MA.RULESETS:
			Mid.project(p, state, _hero_profile(p.hero))
			if _variant == MA.SKILL_RULESET:
				state.huan_skills = HS.project(p)
		if p.has("ec_resources"):
			state.event_resources = p.ec_resources.duplicate()
		visible.append(state)
		if owned:
			var hand_hongyan: bool = _native_batch02_board() and _has_skill(seat, "jie_hongyan")
			for id: int in p.hand:
				var card := Wu.face(self, int(p.id), id) if _native_v3() else _public_card(id)
				if hand_hongyan and card.get("printed_suit") == "spade" and card.suit == "heart":
					card.pc_hongyan_hand = true
				if _native_batch02_tactics():
					if HeQi.marked(self, id):
						card.yingji = true
					var converted := Campaign.hand_convert_nature(self, seat, id)
					if converted.is_empty():
						converted = MouLiuBei.hand_convert_nature(self, seat, id)
					if not converted.is_empty():
						card.native_convert_nature = converted
				if _native_shi_zhouyu_forms() and Zhou.shown_mark(self, id):
					card.yanhui = true
				# Native RED tags describe a physical card in its current
				# holder's hand, not the face shared with other views/zones.
				var tags: Array[int] = []
				if seat == _active and _turn_hand_red_epoch == _turn:
					tags.append_array(_turn_hand_red_tags.get(id, []))
				if _native_v5() and Ledger.shenshi_marked(self, seat, id):
					tags.append(151)
				if _native_batch02_tactics() and SPExchange.fuman_marked(self, seat, id):
					tags.append(360)
				if _native_batch04() and not Design4._decree(self, seat, id).is_empty():
					tags.append(762)
				if _native_batch04() and Supply4.fulin_marked(self, seat, id):
					tags.append(765)
				if _native_batch05() and Van18.zhongyong_marked(self, seat, id):
					tags.append(855)
				if _native_batch03() and SPPosts.qianxin_marked(self, seat, id):
					tags.append(11135)
				if _native_batch04() and Fu4.ignore_limit(self, seat, id):
					tags.append(890)
				if _native_batch05() and Mission8.exempt(self, seat, id):
					tags.append(924)
				if _native_batch05() and Wild7.zaoli_marked(self, seat, id):
					tags.append(1005)
				if _native_batch04() and Records4.kujian_marked(self, seat, id):
					tags.append(1179)
				if _native_batch04() and Book4.barred(self, seat, String(_cards[id].type)):
					tags.append(1192)
				if _native_batch03() and SPGrant.bijing_marked(self, seat, id):
					tags.append(1315)
				if _native_batch05() and Xue5.funan_marked(self, seat, id):
					tags.append(1371)
				if _native_batch02_shi():
					if Shi.jiyu_marked(self, seat, id):
						tags.append(1387)
					if Shi.kuangxiang_marked(self, seat, id):
						tags.append(1391)
					if ShiAttack.marked(self, seat, id):
						tags.append(1392)
				if not tags.is_empty():
					card.native_red_tags = tags
				hand.append(card)
	var current: Dictionary = {}
	if not _choice.is_empty():
		if _variant == L.RULESET and _choice.kind == LR.ANSWER:
			if _choice.rl_pending.has(seat):
				current = _choice.duplicate(true)
				current.erase("rl_pending")
				current.actor = seat
		elif int(_choice.actor) == seat:
			current = _choice.duplicate(true)
			if _native_089_skill_cast_rules():
				if current.kind == Ordinance5.ASK and not _frames.is_empty():
					Ordinance5.project_ui(self, _frames.back(), current)
				elif current.kind == ChenQun.ASK:
					ChenQun.project_ui(current, visible)
			if _native_090_skill_cast_rules() and current.kind == Shi.ASK and current.effect == Shi.MIAO \
				and current.stage == "miao_choice" and not _frames.is_empty():
				Shi.project_miaolue(current, _frames.back())
			if _native_097_skill_cast_rules() and current.kind == Shi.ASK:
				Shi.project_tanfeng(self, current)
			if _native_091_skill_cast_rules() and current.kind == Advisers5.ASK and current.effect == Advisers5.SHENG \
				and not _frames.is_empty():
				Advisers5.project_shengxi(current, _frames.back())
			if _native_092_skill_cast_rules() and current.kind == Advisers5.ASK and current.effect == Advisers5.CHEN and not _frames.is_empty():
				Advisers5.project_chenshi(self, current, _frames.back())
			if _native_084_skill_cast_rules():
				Yu.project_dao(self, current)
			if _native_086_skill_cast_rules() and current.kind == Guo.ASK and not _frames.is_empty():
				Guo.project_qing(self, _frames.back(), current, visible)
			if _native_086_skill_cast_rules() and not _frames.is_empty():
				if current.kind == Xin.ASK:
					Xin.project_qingshi(self, _frames.back(), current)
				elif current.kind == JiTrio.ASK:
					JiTrio.project_kaigong(self, _frames.back(), current)
			if current.kind in ["dodge", "collateral_sha"] and current.options.any(
					func(op: Dictionary) -> bool: return op.get("pc_wuyi", false)):
				# ShiWuYi:383–395 restores this response's existing countdown on cancel.
				current.pc_reply_clock = true
			if current.kind == Zhao.ASK and current.stage == "cui_offer" and current.effect == Zhao.CUI:
				current.pc_reply_clock = true
			if _native_081_skill_cast_rules() and current.kind == Qiao.ASK:
				Qiao.project_picker(self, current)
			if _native_mou_luoshen_anchor() and current.kind == MouDisclose.ASK and current.stage == "luo_anchor":
				current.pc_portrait_action = "choose_peer"
				current.pc_reply_clock = true
				current.hint = MouDisclose.luoshen_anchor_hint(self, seat)
			if _native_batch05() and current.kind == Xue5.ASK:
				Xue5.project_funan_collect(self, current)
			if _native_076_skill_cast_rules():
				SPRaid.project_beizhu_award(self, current)
				if current.kind == Design4.ASK and not _frames.is_empty():
					var declaration := Design4.declaration_view(self, current, _frames.back())
					if not declaration.is_empty():
						current.pc_magic_declare = declaration
						current.pc_reply_clock = true
			if _native_batch05() and current.kind == Van18.ASK and not _frames.is_empty():
				Van18.project_zhongyong(self, _frames.back(), current)
			if _native_110_skill_cast_rules() and current.kind == NativeTurn.ASK and not _frames.is_empty():
				var gongxin := NativeTurn.gongxin_edit(self, _frames.back(), current)
				if not gongxin.is_empty():
					current.pc_gongxin_edit = gongxin
			if _native_110_skill_cast_rules() and current.kind == Wang11.ASK and not _frames.is_empty():
				var bet := Wang11.bet_edit(self, _frames.back(), current)
				if not bet.is_empty():
					current.pc_zhanshi_edit = bet
			if _native_109_skill_cast_rules() and current.kind == Raiders.ASK and not _frames.is_empty():
				var poxi := Raiders.poxi_edit(self, _frames.back(), current)
				if not poxi.is_empty():
					current.pc_poxi_edit = poxi
			var order := _pc_deck_order(seat)
			if not order.is_empty():
				current.pc_deck_order = {"spell": order.spell, "min_top": order.min_top,
					"max_top": order.max_top, "end_phase": order.get("end_phase", false),
					"faces": order.ids.map(_public_card)}
				current.pc_reply_clock = true
			Ledger.project_shenshi(self, current)
			if _native_081_skill_cast_rules(): Tempest.project_tingwei(current)
			if _native_082_skill_cast_rules() and current.kind == Cao.ASK and not _frames.is_empty():
				Cao.project_distribution(_frames.back(), current)
			if _native_083_skill_cast_rules() and current.kind == Cao.ASK:
				if current.stage == "si_finish":
					current.pc_sifeng_finish = true
					current.pc_reply_clock = true
					current.hint = "你已触发伺锋，请选择一项"
				elif current.stage == "si_discard":
					var discard_edit := MaterialEdit.make(MaterialEdit.cards(current, "discard"), 1, 1)
					if not discard_edit.is_empty():
						discard_edit.can_cancel = false
						current.pc_material_edit = discard_edit
						current.pc_sifeng_discard = true
						current.pc_reply_clock = true
						current.hint = "你已触发伺锋，请弃置1张牌"
			if _native_082_skill_cast_rules() and current.kind == MouBonds.ASK and not _frames.is_empty():
				MouBonds.project_bique(_frames.back(), current)
				if _native_095_skill_cast_rules():
					MouBonds.project_zhenwei(self, _frames.back(), current)
			var material_edit := _pc_material_edit(seat)
			if not material_edit.is_empty() and current.kind == "play":
				current.pc_material_play = {"shenshi": material_edit}
			elif not material_edit.is_empty():
				current.pc_material_edit = material_edit
				if _native_099_skill_cast_rules() and current.kind == MouBonds.ASK and current.stage == MouBonds.HY_JOINT:
					current.pc_heyuan_edit = true
					current.pc_reply_clock = true
					current.hint = MouBonds.heyuan_hint(int(material_edit.min))
				if Zhao.is_fix(current):
					current.pc_wuyi_fix = true
					current.pc_reply_clock = true
				if current.kind == Deng.ASK:
					current.pc_reply_clock = true
					current.hint = "你可以发动急袭，弃置自己1张牌并执行后续效果"
				if _native_088_skill_cast_rules() and current.kind == Round4.ASK and current.effect == Round4.BI:
					current.pc_reply_clock = true
					current.hint = material_edit.hint
			if _native_107_skill_cast_rules() and current.kind == DivineAwake.ASK:
				DivineAwake.project_huishi_reward(current)
			if _native_108_skill_cast_rules() and current.kind == "play":
				var fire_draft := Divine.yeyan_edit(self, seat, current)
				if not fire_draft.is_empty():
					current.pc_yeyan_cast = fire_draft
			if _native_090_skill_cast_rules() and current.kind == "play":
				var wines := SPCharge.huan_recast_edit(self, seat, current)
				if not wines.is_empty():
					if not current.has("pc_material_play"): current.pc_material_play = {}
					current.pc_material_play[SPCharge.HUAN] = wines
			if _native_106_skill_cast_rules() and current.kind == "play":
				var diplomacy := Diplomacy.dingzhou_edit(self, seat, current)
				if not diplomacy.is_empty():
					if not current.has("pc_material_play"): current.pc_material_play = {}
					current.pc_material_play[Diplomacy.DING] = diplomacy
			if _native_091_skill_cast_rules() and current.kind == "play":
				var peers := Advisers5.jian_play_targets(self, seat, current)
				if not peers.is_empty():current.pc_target_play = {Advisers5.JIAN: peers}
			if _native_092_skill_cast_rules() and current.kind == "play":
				Advisers5.project_weipo_play(self, seat, current)
			if _native_095_skill_cast_rules() and current.kind == "play":
				var rivals := MouBonds.zhenwei_targets(current)
				if not rivals.is_empty():
					if not current.has("pc_target_play"): current.pc_target_play = {}
					current.pc_target_play[MouBonds.ZW] = rivals
			var draft := _pc_target_draft(current)
			if not draft.is_empty():
				current.pc_target_draft = draft
				current.pc_reply_clock = true
				current.hint = draft.hint
			if _native_batch05() and current.kind == MouCrowd.ASK and not _frames.is_empty():
				var zai_reply := MouCrowd.zai_answer(_frames.back(), current)
				if not zai_reply.is_empty():
					current.pc_zai_answer = zai_reply
					current.pc_reply_clock = true
			if _native_batch05() and current.kind == Deng.ASK and not _frames.is_empty():
				var charge := Deng.charge_choice(_frames.back(), current)
				if not charge.is_empty():
					current.pc_charge_amount = charge
					current.pc_reply_clock = true
					current.hint = charge.hint
			if _native_088_skill_cast_rules() and current.kind == Round4.ASK and not _frames.is_empty():
				var number := Round4.bi_number(self, _frames.back(), current)
				if not number.is_empty():
					current.pc_charge_amount = number
					current.pc_reply_clock = true
					current.hint = number.hint
			if current.kind == Bureau4.ASK and current.effect == Bureau4.BING and current.stage == "bing_suit":
				current.pc_reply_clock = true
			if _native_batch05():
				if current.kind == Dress.ASK and not _frames.is_empty():
					Dress.project_dongjiao(self, _frames.back(), current, visible)
				var zone := SkillZone.project(current, visible, _pc_zone_group(seat))
				if zone.is_empty() and _native_086_skill_cast_rules() and not _frames.is_empty():
					match String(current.kind):
						Tempest.ASK: zone = Tempest.wave_zone(_frames.back(), current, visible)
						Xin.ASK: zone = Xin.qingshi_zone(_frames.back(), current, visible)
						JiTrio.ASK:
							if _native_104_skill_cast_rules():
								zone = JiTrio.chonglei_zone(_frames.back(), current, visible)
								if not zone.is_empty():
									zone.title_asset = "original_pc/hero_skill_titles/1518.png"
							if zone.is_empty():
								zone = JiTrio.kaigong_zone(_frames.back(), current, visible)
						Round4.ASK:
							if _native_088_skill_cast_rules():
								zone = Round4.bi_take_view(self, _frames.back(), current, visible)
				if zone.is_empty() and _native_083_skill_cast_rules() and current.kind == Cao.ASK and not _frames.is_empty():
					zone = Cao.project_recovery(self, _frames.back(), current)
				if zone.is_empty():
					zone = SPRaid.project_beizhu_discard(self, current, visible)
				if not zone.is_empty():
					if _native_102_skill_cast_rules() and MouGan.is_qixi_strip(current):
						MouGan.project_qixi_strip(self, current, zone)
					elif _native_104_skill_cast_rules() and MouFlow.is_deng_equip(current):
						zone.no_cancel = true
						zone.title_asset = "original_pc/hero_skill_titles/1346.png"
					current.pc_skill_zone = zone
					if zone.has("group") or zone.get("clock", false):
						# The room owns the deadline; the picker decides whether
						# to display it. Hidden group bars still expire.
						current.pc_reply_clock = true
			if _native_100_skill_cast_rules() and current.kind == DivineCourt.ASK and not _frames.is_empty():
				DivineCourt.project_powei(self, _frames.back(), current, visible)
			if _native_101_skill_cast_rules() and current.kind == MouArmor.ASK:
				MouArmor.project_duojing(self, current, visible)
			if _native_102_skill_cast_rules() and current.kind == MouGan.ASK:
				MouGan.project_qixi_retry(current)
			if _native_batch05() and current.kind == YJField.ASK and not _frames.is_empty():
				YJField.project_picker(_frames.back(), current)
			if _native_batch04() and current.kind == Stupa4.ASK and not _frames.is_empty():
				Stupa4.project_choice(self, current, _frames.back())
			if _native_shi_zhouyu_forms() and current.kind == Zhou.ASK and not _frames.is_empty() and _frames.back().kind == Zhou.FRAME:
				Zhou.present_choice(self, current, _frames.back())
			if current.kind == Lords.RENDE and not _frames.is_empty() and _frames.back().kind == Lords.RENDE:
				# Private presentation data, never an option, recorded command or public material list.
				var gift: Dictionary = _frames.back()
				if gift.step != "basic":
					current.gift_picker = {"frame": int(gift.id), "locked": gift.materials.duplicate(),
						"targets": Lords._rende_targets(self, seat, String(gift.effect)),
						"given": int(_hero_turn.used.get("rende_count", 0))}
			if current.kind == "gf_gu_assign":
				# These were discarded publicly. Only the decision projection
				# needs a face for selecting the material, not replay state.
				var materials: Dictionary = {}
				for op: Dictionary in current.options:
					if op.action == "gf_gu_give" and _discard.has(int(op.card)):
						materials[int(op.card)] = _public_card(int(op.card))
				current.materials = materials.values()
	if Army.MODES.has(_military_mode) and current.get("kind") == "play" and int(current.actor) == seat:
		Gear.project_physical_sha_distance(self, seat, current)
	if _native_batch03() and current.get("kind") == "play" and int(current.actor) == seat:
		var prior := _recently_canceled_openers(seat)
		if not prior.is_empty():
			current.recently_canceled_openers = prior
	var view := {
		"viewer": seat, "players": visible, "hand": hand, "decision": current,
		"active": _active, "waiting_for": waiting_seat(), "lord": _lord,
		"phase": _phase, "turn": _turn, "round": _round, "seed": _seed, "winner": _winner,
		"revision": _revision, "deck_count": _deck.size(), "discard_count": _discard.size(),
		"events": _events.duplicate(true),
		"public_ordering_ids": _public_ordering_ids(),
		"public_card_routes": _public_card_routes(),
		"hand_moves": _project_hand_moves(seat),
		"card_cast_faces": _public_cast_faces.duplicate(),
		"mode_id": Gz.ID if _pc_guozhan else (Duel.ID if not _duel_setup.is_empty() else C.card_lab_mode(_variant)),
	}
	if _native_092_skill_cast_rules():
		view.events = view.events.filter(func(e: Dictionary) -> bool: return e.kind != Advisers5.WEIPO_NOTICE or e.actor == seat)
	if _native_095_skill_cast_rules():
		MouBonds.project_zhenwei_show(self, seat, view)
	if _one!=null:Sup.battle_view(self,view,seat)
	if _native_stupa_jiebian() and not _frames.is_empty():
		var compare := Stupa4.project_compare(_frames.back())
		if not compare.is_empty(): view.pc_compare = compare
	if Army.MODES.has(_military_mode):
		view.mode_id = _military_mode
		view.military_ruleset = _military_ruleset()
		if _native_hero_rules:
			view.native_hero_batch = _native_hero_revision
	if not _variant.is_empty():
		view.variant_ruleset = _variant
		view.removed_count = _removed.size()
	if _pc_shibei or _pcgz:
		view.country_ruleset = _country_ruleset()
	if PracticeData.has_fierce(_practice_ruleset):
		view.country_fierce = _gz_fierce
	if WeiComplete.enabled(self):
		WeiComplete.project(self, view, seat)
	if Shu.enabled(self):
		Shu.project(self, view, seat)
	if Wu.enabled(self):
		WuPlay.project(self, view, seat)
	if Qun.enabled(self):
		QunPlay.project(self, view, seat)
	if _pc_packs:
		view.packs = _pack_catalog.packages.duplicate(true)
	if _native_batch05() and _v5_state.has("dx_aura"):view.xiangsi_cunwei=true
	if _pc_military:
		view.cargo = cargo
	if _native_batch02_sharing() and seat >= 0 and seat < _seat_count and _v5_state.has("b7_lenders"):
		var borrowed := Lusu.project(self, seat)
		if not borrowed.is_empty():
			view.borrowed_hand = borrowed
	if _native_batch02_tactics():
		var kindness := Diplomacy.repository(self)
		if not kindness.is_empty():
			view.renku = kindness.map(func(id: int) -> Dictionary: return _public_card(id))
	if _native_batch02_tactics() and _v5_state.has("b45_seating"):
		view.seating = _v5_state.b45_seating.duplicate()
	if _opening_redraw != "disabled":
		view.opening_redraw = _opening_redraw
	if _pc_aoe:
		view.pc_group_tricks = true
		if not _pc_guozhan:
			view.pc_identity_ruleset = _identity_ruleset()
	if _pc_aoe and not _frames.is_empty() and _frames[0].has("targets"):
		# This token belongs to a publicly-used card, not to any private hand
		# or individual seat response. It survives nested damage and rescue.
		view.card_use = int(_frames[0].id)
		if _frames[0].has("harvest_cards"):
			view.harvest = _harvest_view(_frames[0])
	if _native_batch03():
		for i in range(_frames.size() - 1, -1, -1):
			var pick_frame: Dictionary = _frames[i]
			if pick_frame.get("effect", "") == "wugu" and pick_frame.has("harvest_cards"):
				view.card_use = int(pick_frame.id)
				view.harvest = _harvest_view(pick_frame)
				break
	if _pc_delayed and not _frames.is_empty() and _frames[0].get("delay_resolution", false):
		var f: Dictionary = _frames[0]
		var pending_judge := {}
		for i in range(1, _frames.size()):
			var child: Dictionary = _frames[i]
			if child.kind == "judge" and child.effect == f.effect and int(child.target) == int(f.target):
				pending_judge = child
				break
		# A hit can leave a child rescue or Jianxiong decision. At that
		# point the Lightning face is a public result, no longer pending.
		if not pending_judge.is_empty() or f.step == "counter":
			view.delayed_judgment = {"card": _judgment_face(int(f.material), f.effect), "source": int(f.source),
				"target": int(f.target), "frame": int(f.id), "negated": bool(f.get("negated", false))}
			if int(pending_judge.get("judged", -1)) >= 0:
				var judged := int(pending_judge.judged)
				view.delayed_judgment.revealed = Wu.face(self, int(f.target), judged, true) if _native_v3() else _public_card(judged)
	if _pc_collateral and not _frames.is_empty():
		var f: Dictionary = _frames[0]
		if f.has("collateral_victim") and f.step != "finish":
			view.collateral = {"source": int(f.source), "holder": int(f.target),
				"victim": int(f.get("j19_collateral",{}).get(str(int(f.target)),f.collateral_victim)), "stage": String(f.step)}
		# The projected face has already been shown to everyone. It is
		# not in ordering and only its owner's normal hand includes it.
		if f.step == "fire_pay":
			view.fire_reveal = {"seq": int(f.fire_reveal_seq), "shown": _public_card(int(f.fire_face)),
				"actor": int(f.target), "source": int(f.source)}

	if _pc_skills and not _frames.is_empty() and _frames.back().kind == "judge":
		var check: Dictionary = _frames.back()
		view.judge_check = {"id": check.id, "actor": check.target, "effect": check.effect, "shown": Wu.face(self, int(check.target), int(check.judged), true) if _native_v3() else _public_card(int(check.judged))}
	return view


func _harvest_view(f: Dictionary) -> Dictionary:
	var slots: Array[Dictionary] = []
	for id: int in f.harvest_cards:
		slots.append({"card": _public_card(id), "taken_by": int(f.harvest_picks.get(id, -1))})
	return {"card_use": int(f.id), "source": int(f.source), "target": int(f.target),
		"stage": String(f.step), "slots": slots, "blocked": f.harvest_blocked.duplicate()}


func _public_ordering_ids() -> Array[int]:
	# Projection only: never reveal an ID without its earlier public use/response.
	# It says nothing about the deck, discard order or where a card goes next.
	var result: Array[int] = []
	if _ordering.is_empty():
		return result
	var private_xun := {}
	if _native_batch05():
		for frame: Dictionary in _frames:
			if frame.kind == SPStock.FRAME and frame.effect == SPStock.XUN:
				for id: int in frame.get("peeked", []):
					private_xun[id] = true
	for i in range(_events.size() - 1, -1, -1):
		var event := _events[i]
		if event.kind not in ["use", "respond"]:
			continue
		var shown: Array = _revealed_materials(event)
		for j in range(shown.size() - 1, -1, -1):
			var id := int(shown[j].id)
			if private_xun.has(id):
				continue
			if _native_batch04() and id in _v5_state.get("b4_private_order",[]):continue
			if _ordering.has(id) and not result.has(id):
				result.push_front(id)
		if result.size() == _ordering.size():
			break
	return result


func _public_card_routes() -> Dictionary[int, Dictionary]:
	var public: Dictionary[int, Dictionary] = {}
	for route: Dictionary in _shown_routes.values():
		public[int(route.seq)] = {"to": route.to, "seat": route.seat}
	return public


func _settle_shown_material(id: int, destination: StringName, seat := -1) -> void:
	if _native_batch05() and destination!=&"discard":Conduct6.left_discard(self,id)
	if _native_batch05() and destination != &"discard":Phases5.leave_ordering(self, id, false)
	var route: Dictionary = _shown_routes.get(id, {})
	if not route.is_empty() and route.to == &"stack":
		route.to = destination
		route.seat = seat


func waiting_seat() -> int:
	return -1 if _choice.is_empty() else int(_choice.actor)


func finished() -> bool:
	return not _winner.is_empty()


func audit_zones() -> Array[String]:
	var counts: Array[int] = []
	counts.resize(_cards.size())
	counts.fill(0)
	var zones: Array = [_deck, _discard, _ordering, _harvest, _removed]
	if _native_batch03():
		for frame: Dictionary in _frames:
			if frame.has("b89_previous_harvest"):
				zones.append(frame.b89_previous_harvest)
	if _native_batch02_tactics():
		zones.append(Diplomacy.repository(self))
	if _native_hero_rules:
		for f: Dictionary in _frames:
			zones.append(f.get("hero_private", []))
	for p in _players:
		zones.append(p.hand)
		if _native_v3():
			zones.append(p.get("hero_buqu", []))
			zones.append(p.get("hero_wounds", []))
		if _native_v5():
			for ids: Array in p.get("v5_piles", {}).values():
				zones.append(ids)
		if _native_v4():
			zones.append(p.get("hero_fields", []))
			zones.append(p.get("v4_qianxun_cards", []))
		for slot in _equip_slots():
			if int(p.get(slot, -1)) >= 0:
				zones.append([int(p[slot])])
		if _pc_military:
			zones.append(_cargo_for(int(p.id)))
		if _pc_delayed:
			zones.append(p.judgment.map(func(row: Dictionary) -> int: return int(row.id)))
	if Shu.enabled(self):
		for p in _players:
			zones.append(p.get("shu_kongcheng", []))
		for frame in _frames:
			zones.append(frame.get("shu_private", []))
	if Wu.enabled(self):
		for p in _players:
			zones.append(p.get("wu_jie", []))
			zones.append(p.get("wu_chuang", []))
	var issues: Array[String] = []
	for zone: Array in zones:
		for id: int in zone:
			if id < 0 or id >= counts.size():
				issues.append("Invalid card id %s" % id)
			else:
				counts[id] += 1
	for id in range(counts.size()):
		if counts[id] != 1:
			issues.append("Card %s has %s locations" % [id, counts[id]])
	return issues


func fingerprint() -> String:
	var state := {
		"ruleset": C.RULESET, "seed": _seed, "rng": _rng.state if _rng != null else 0,
		"players": _players, "cards": _cards, "deck": _deck, "discard": _discard, "ordering": _ordering,
		"active": _active, "turn": _turn, "round": _round, "sha_used": _sha_used, "phase": _phase,
		"winner": _winner, "choice": _choice, "frames": _frames, "event_serial": _event_serial,
		"frame_serial": _frame_serial, "request_serial": _request_serial, "revision": _revision,
	}
	if not _duel_setup.is_empty():
		state.ruleset = Duel.RULESET
		state.mode_setup = _duel_setup
	elif _pc_aoe or _opening_redraw != "disabled":
		state.ruleset = _identity_ruleset()
		state.opening = {"policy": _opening_redraw, "used": _opening_used}
		if _pc_harvest:
			state.harvest = _harvest
		if _pc_delayed:
			state.skip_play = _skip_play
		if _pc_supply:
			state.skip_draw = _skip_draw
		if _pc_wine:
			state.wine_used = _wine_used
		if _pc_military:
			state.ox_used = _ox_used
			state.ox_cargo = _ox_cargo
		if _pc_packs:
			state.packs = _pack_catalog.packages
		if _pc_yongjian:
			state.yongjian_moves = _yj_moves
	if _pc_guozhan:
		state.ruleset = _practice_ruleset if _pcgz else Gz.RULESET
		state.gz_start = _gz_start_seat
		state.gz_first = _gz_first_reveal
	if _pc_shibei:
		state.ruleset = Shibei.RULESET
		state.shibei_turn = _sb
	if _pc_relics:
		state.ruleset = _country_ruleset()
		state.relic_turn = _rel
		state.relic_losses = _rel_losses
	if not _variant.is_empty():
		state.cv_prepared_turn = _cv_prepared_turn
		state.removed = _removed
	if _variant in MA.RULESETS:
		state.midautumn = _ma
	if _pc_junwei:
		state.jw_pearl_pending = _jw_pearl_pending
	if _pcgz:
		state.practice = _practice
	if PracticeData.has_fierce(_practice_ruleset):
		state.gz_fierce = _gz_fierce
	if WeiRules.enabled(self):
		state.wei = _wei
	if Shu.enabled(self):
		state.shu = _shu
	if Wu.enabled(self):
		state.wu = _wu
	if Qun.enabled(self):
		state.qun = _qun
	if Army.MODES.has(_military_mode):
		state.ruleset = _military_ruleset()
		state.deck_sha256 = Army.Prints.SHA256
		if _native_v5():
			state.native_v5 = _v5_state
		if _native_hero_rules:
			state.hero_turn = _hero_turn
			state.hero_pending = _hero_pending
			if _native_v4():
				state.hero_extra_origin = _hero_extra_origin
				state.hero_hand_losses = _hero_hand_losses
	if _one!=null:
		state.ruleset=Sup.RULESET;state.duel_input=_one_input;state.duel_mode_state=_one_state
		state.duel_private=[_one.view_for(0),_one.view_for(1)];state.hero_turn=_hero_turn
		state.native_v5=_v5_state;state.hero_pending=_hero_pending;state.hero_extra_origin=_hero_extra_origin
		state.hero_hand_losses=_hero_hand_losses
	return JSON.stringify(state, "", true, true).sha256_text()


func _country_ruleset() -> String:
	if _pcgz:
		return _practice_ruleset
	if _pc_junwei:
		return _variant
	if _variant == B.RULESET:
		return B.RULESET
	if _pc_factions:
		return Factions.RULESET
	if _pc_relics:
		return Relics.RULESET
	return Shibei.RULESET if _pc_shibei else Gz.RULESET


func _identity_ruleset() -> String:
	if _one!=null:return Sup.RULESET
	if not _variant.is_empty():
		return _variant
	if _pc_special:
		return C.Special.RULESET
	if _pc_yongjian:
		return Y.RULESET
	if _pc_packs:
		return C.PC_PACKS_RULESET
	if _pc_card_rules:
		return C.PC_CARD_RULES
	if _pc_skills:
		return C.PC_SKILLS_RULESET
	if _pc_military:
		return C.PC_MILITARY_RULESET
	if _pc_wine:
		return C.PC_WINE_RULESET
	if _pc_elemental_sha:
		return C.PC_ELEMENTAL_SHA_RULESET
	if _pc_chain:
		return C.PC_CHAIN_RULESET
	if _pc_fire_attack:
		return C.PC_FIRE_ATTACK_RULESET
	if _pc_collateral:
		return C.PC_COLLATERAL_RULESET
	if _pc_snatch:
		return C.PC_SNATCH_RULESET
	if _pc_lightning:
		return C.PC_LIGHTNING_RULESET
	if _pc_supply:
		return C.PC_SUPPLY_RULESET
	if _pc_delayed:
		return C.PC_DELAY_RULESET
	if _pc_taoyuan:
		return C.PC_TAOYUAN_RULESET
	if _pc_harvest:
		return C.PC_HARVEST_RULESET
	return C.PC_AOE_RULESET if _pc_aoe else C.OPENING_RULESET


func replay_record() -> Dictionary:
	if _one!=null:
		return {"schema":2,"mode":Sup.ID,"ruleset":Sup.RULESET,"hero":Sup.TOKEN,"seed":_seed,
			"print_sha256":Sup.T.PRINT_SHA256,"setup":_one_input.duplicate(true),"commands":_commands.duplicate(true),"hash":fingerprint()}
	if Army.MODES.has(_military_mode):
		var military_record:={"schema": 2, "mode": _military_mode, "ruleset": _military_ruleset(),
			"seed": _seed, "hero": _hero, "deck_sha256": Army.Prints.SHA256, "setup": _setup.duplicate(true),
			"commands": _commands.duplicate(true), "hash": fingerprint()}
		if _native_form_rules():military_record.form_rules=_military_form_revision
		if _opening_redraw != "disabled":
			military_record.setup.opening_redraw = _opening_redraw
		return military_record
	if _pc_guozhan:
		var deck_pin := B.DECK_SHA if (_variant == B.RULESET or _pc_junwei) else (Factions.DECK_SHA if _pc_factions else (
			Relics.DECK_SHA if _pc_relics else (Shibei.DECK_SHA if _pc_shibei else Gz.DECK_SHA)))
		if _pcgz:
			deck_pin = PracticeData.DECK_SHA
		return {"schema": 2, "mode": Gz.ID, "ruleset": _country_ruleset(),
			"seed": _seed, "hero": _hero, "deck_sha256": deck_pin, "setup": _setup.duplicate(true),
			"commands": _commands.duplicate(true), "hash": fingerprint()}
	if not _duel_setup.is_empty():
		return {
			"schema": 2, "mode": Duel.ID, "ruleset": Duel.RULESET, "seed": _seed, "hero": _hero,
			"setup": _duel_setup.duplicate(), "commands": _commands.duplicate(true), "hash": fingerprint(),
		}
	if _pc_aoe or _opening_redraw != "disabled":
		var config := _setup.duplicate(true)
		config.opening_redraw = _opening_redraw
		var record := {
			"schema": 2, "mode": C.card_lab_mode(_variant), "ruleset": _identity_ruleset(),
			"seed": _seed, "hero": _hero,
			"setup": config, "commands": _commands.duplicate(true), "hash": fingerprint(),
		}
		if _pc_packs:
			record.packs = _pack_catalog.packages.duplicate(true)
		if E.is_yuanshou(_variant):
			record.deck_sha256 = E.DECK_SHA[_variant]
		elif _variant in MA.RULESETS:
			record.deck_sha256 = MA.deck_pin(_variant)
		return record
	return {
		"schema": 1, "ruleset": C.RULESET, "seed": _seed, "hero": _hero,
		"setup": _setup.duplicate(true), "commands": _commands.duplicate(true),
		"hash": fingerprint(),
	}


static func _whole(value: Variant, lo: int, hi: int) -> bool:
	if not (value is int or value is float):
		return false
	return value >= lo and value <= hi and float(int(value)) == float(value)


func _public_card(id: int) -> Dictionary:
	if id < 0:
		return {}
	return _cards[id].duplicate()


func _project_hand_route(raw: Dictionary, viewer: int) -> Dictionary:
	var move := {"from": raw.from, "to": raw.to, "amount": raw.ids.size()}
	if raw.get("reserve", false):
		move.reserve = true
	# Resolve artwork only against an authorized old slot or current hand.
	if viewer == raw.to or viewer == raw.from:
		move.own_ids = raw.ids.duplicate()
	return move


func _project_hand_moves(viewer: int) -> Dictionary:
	var result := {}
	for seq: int in _hand_move_receipts:
		var raw := _hand_move_receipts[seq]
		if raw.has("legs"):
			var legs: Array[Dictionary] = []
			for leg: Dictionary in raw.legs:
				legs.append(_project_hand_route(leg, viewer))
			result[seq] = {"legs": legs}
		else:
			result[seq] = _project_hand_route(raw, viewer)
	return result


func _observed_hand_departures(source: int, dest: int) -> Array[int]:
	var ids: Array[int] = []
	for id: int in _players[dest].hand:
		if _private_hand_departures.get(id, -1) == source:
			ids.append(id)
	return ids


func _note_hand_exchange(seq: int, kind: String, fields: Dictionary) -> void:
	var a := int(fields.get("actor", -1))
	var b := int(fields.get("target", -1))
	var counts: Array = []
	match kind:
		"hand_swap":
			if fields.get("skill") != Shi.KUANG: return
			counts = [fields.give, fields.take]
		"skill_exchange":
			match fields.get("skill", ""):
				"dimeng", "shi_dimeng":
					a = b
					b = int(fields.second)
				"shi_gongmou": pass
				_: return
			counts = fields.counts
		"wu_hand_swap":
			a = b
			b = int(fields.second)
			counts = [fields.second_count, fields.first_count]
	if a == b or not a in range(_players.size()) or not b in range(_players.size()) or counts.size() != 2:
		return
	var from_a := _observed_hand_departures(a, b)
	var from_b := _observed_hand_departures(b, a)
	# Confirm both directions before projecting either. No guess from a count.
	if from_a.size() != int(counts[0]) or from_b.size() != int(counts[1]):
		return
	var legs: Array[Dictionary] = []
	if not from_a.is_empty(): legs.append({"from": a, "to": b, "ids": from_a})
	if not from_b.is_empty(): legs.append({"from": b, "to": a, "ids": from_b})
	if not legs.is_empty():
		_hand_move_receipts[seq] = {"legs": legs}
		for leg: Dictionary in legs:
			for id: int in leg.ids:
				_private_hand_departures.erase(id)


func _note_private_hand_move(seq: int, kind: String, fields: Dictionary, drawn: Array[int], reserve: Array[int]) -> void:
	if kind == "draw" and not drawn.is_empty():
		_hand_move_receipts[seq] = {"from": -1, "to": int(fields.actor), "ids": drawn.duplicate()}
		for id: int in drawn:
			_private_hand_departures.erase(id)
		return
	if kind == "skill_given" and not reserve.is_empty():
		# Already removed from the reserve by the rule; not a hand loss.
		var target := int(fields.target)
		if reserve.size() == int(fields.amount) and reserve.all(func(id: int) -> bool: return id in _players[target].hand):
			_hand_move_receipts[seq] = {"from": int(fields.actor), "to": target, "ids": reserve.duplicate(), "reserve": true}
		return
	if kind in ["hand_swap", "skill_exchange", "wu_hand_swap"]:
		_note_hand_exchange(seq, kind, fields)
		return
	if not kind in ["skill_given", "skill_taken", "snatch_taken"]:
		return
	if (kind != "skill_given" and fields.get("zone") != "hand") or fields.has("shown") \
			or fields.has("shown_cards") or fields.has("cards"):
		return # public, pile, equipment and special notifications are not dark hand moves
	var source := int(fields.get("actor" if kind == "skill_given" else "target", -1))
	var dest := int(fields.get("target" if kind == "skill_given" else "actor", -1))
	var count := int(fields.get("amount", 0))
	if source == dest or not source in range(_players.size()) or not dest in range(_players.size()) or count < 1:
		return
	var confirmed := _observed_hand_departures(source, dest)
	if confirmed.size() != count:
		return
	for id: int in confirmed:
		_private_hand_departures.erase(id)
	_hand_move_receipts[seq] = {"from": source, "to": dest, "ids": confirmed}


func _emit(kind: String, fields: Dictionary = {}, announce_mark_gain := false, drawn: Array[int] = [],
		cast_face := "", reserve: Array[int] = []) -> void:
	_event_serial += 1
	var event := {"kind": kind, "seq": _event_serial, "turn": _turn}
	if not _frames.is_empty():
		event.frame = _frames.back().id
	event.merge(fields, true)
	if _one!=null and kind in ["skill","death"] and int(event.get("actor",-1)) in range(_players.size()):
		event.duel30_hero=_players[int(event.actor)].hero # capture the owner before a replacement changes this seat
	if _native_batch05() and kind=="phase_skipped" and event.get("phase","")=="draw" and int(event.get("actor",-1))>=0:
		_players[int(event.actor)].erase("j17_wu_skip_draw")
	if _native_batch04():
		Stupa4.observe(self,kind,event)
		Slander4.observe(self,kind,event)
		Merit4.observe(self,kind,event)
		if _native_batch05():Ben21.observe(self,kind,event)
		if _native_batch05():Forecast20.observe(self,kind,event)
		if _native_batch05():Council19.observe(self,kind,event)
		Design4.observe(self,kind,event)
		if kind=="respond" and event.get("card","")=="shan" and not _frames.is_empty():
			_frames.back().b4_fei_round=int(_frames.back().get("b4_fei_round",0))+1
		Records4.observe(self,kind,event)
		Round4.observe(self,kind,event)
		Decree4.observe(self,kind,event)
		Front4.observe(self,kind,event)
		Classics4.response(self,kind,event)
		Gate4.observe(self,kind,event)
		Gift4.observe(self,kind,event)
		Strat4.observe(self,kind,event)
		Deck4.observe(self,kind,event)
		Counsel4.observe(self,kind,event)
		Piles4.observe(self,kind,event)
		Bureau4.observe(self, kind, event)
		YJHand.observe(self, kind, event)
	if _native_batch02_tactics() and kind in ["skill", "awaken"] and int(event.get("actor", -1)) >= 0:
		DivineAwake.mark_awake(self, int(event.actor), String(event.get("skill", "")))
	if _native_batch02_tactics() and kind in ["use", "respond"]:
		MouJia.observe(self, kind, event)
		if kind == "respond":
			MouStrike.observe_response(self, event)
	if _native_batch03():
		SPPosts.observe(self, kind, event)
		SPKin.observe(self, kind, event)
		SPCharge.observe(self, kind, event)
		JiTrio.observe(self, kind, event)
		SPSchemes.observe(self, kind, event)
		Foundry.observe(self, kind, event)
		Att.observe(self, kind, event)
		Dress.observe(self, kind, event)
		Counsel.observe(self, kind, event)
		SPPhase.observe_use(self, kind, event)
		SPView.observe(self, kind, event)
	if _native_v5() and kind in ["use", "respond"] and not _v5_state.get("guhuo_concealed", {}).is_empty():
		_native_bluff_redact(event)
	if _native_hero_rules:
		NativeHero.record_card(self, kind, event)
		if _native_batch02():
			Second.on_card_event(self, kind, event)
		if _native_batch02_board() and kind == "turn_over":
			SecondBoard.on_turn_over(self, event)
		if _native_batch02_advanced():
			Charge.on_use(self, kind, event)
			ZhouFei.on_vitals(self, kind, event)
		if _native_batch02_shi():
			Shi.on_event(self, kind, event)
		if _native_batch02_bingshi():
			WeiYan.on_event(self, kind, event)
		if _native_batch02_routes() and kind in ["use", "respond"]:
			Tian.observe_use(self, event, kind)
		if _native_batch02_sharing():
			if kind in ["use", "respond"]:
				Chen.observe_sha(self, event)
			elif kind == "discard":
				Chen.note_discard(self, String(event.get("reason", "")))
		if _native_v3():
			NativeReaction.note_card(self, kind, event)
		if _native_v4():
			NativeCard.record_event(self, kind, event)
		if _native_batch03():
			SPStrike.observe_use(self, kind, event)
			SPExchange.observe_use(self, kind, event)
			SPVitals.observe_use(self, kind, event)
			SPBlood.observe(self, kind, event)
			SPTempo.observe_use(self, kind, event)
			SPJudge.observe(self, kind, event)
			SPTalisman.observe(self, kind, event)
			SPAccord.observe(self, kind, event)
			SPMomentum.observe(self, kind, event)
			SPSupply.observe(self, kind, event)
			SPWard.observe(self, kind, event)
			SPLinks.life_event(self, kind, event)
		if _native_v5():
			Cycle.record(self, kind, event)
			if kind == "respond":
				Ledger.on_response(self, event)
		# 自谋's successful find is one public gain, not a second rules
		# activation. Tag that same event so old replay sequences stay valid.
		var acquired_gain: bool = kind == "gain" and _native_batch05() and event.get("skill", "") == Att.ZI
		# Mark amounts are absolute public totals. Only the rule that applied a
		# positive delta may announce it (极略 spends a mark under 忍戒's key).
		var mark_gain := kind == "skill_mark" and announce_mark_gain and _native_batch05()
		if (kind == "skill" or acquired_gain or mark_gain) and event.has("actor") and int(event.actor) >= 0:
			# Attached lord skills can be used by an ally. Do not reattribute
			# their payment, damage or public action to the printed skill owner.
			var binding_seat := int(event.get("native_skill_owner",event.actor))
			var profile := HeroBatch.profile(_players[binding_seat].hero)
			var idx: int = profile.skills.find(event.get("skill", ""))
			if idx >= 0:
				event.skill_label = profile.skill_names[idx]
				event.native_spell_id = profile.spell_ids[idx]
			elif _native_v3() and (_native_batch05() or event.get("skill") in _players[binding_seat].get("hero_gained", [])):
				# Party partners, equipment-count and HP-dependent grants need
				# not be in hero_gained. Only translate the holder's declared
				# acquired IDs, and only while the rules recognize the grant.
				var holder := binding_seat
				var invoked := String(event.get("skill", ""))
				for spell_id: int in HeroBatch.acquired_spells(int(profile.native_id)):
					var spell := HeroBatch.skill_row(spell_id)
					if spell[0] == invoked and (invoked in _players[holder].get("hero_gained", [])
							or (_native_batch05() and (Battle17.given(self, holder, invoked) or _has_skill(holder, invoked)))):
						event.skill_label = spell[1]
						event.native_spell_id = spell_id
			if _native_batch05() and ((int(profile.native_id)==685 and event.get("native_spell_id")==741) or (int(profile.native_id)==680 and event.get("native_spell_id")==744)):event.native_voice_unmapped=true
			if _native_batch02_tactics():
				var owner := binding_seat
				var invoked := String(event.get("skill", ""))
				if Qiao.present_copy(self, owner, invoked):
					event.native_spell_id = int(_players[owner].b9_yin_skill)
					event.skill_label = HeroBatch.skill_row(event.native_spell_id)[1]
				elif Huan.GRANTS.has(invoked) and Huan.temporary(self, owner, invoked):
					event.native_spell_id = Huan.GRANTS[invoked]
					event.skill_label = HeroBatch.skill_row(event.native_spell_id)[1]
			if _native_batch05() and not event.has("native_spell_id"):
				var p: Dictionary=_players[binding_seat]
				var granted: Dictionary=p.get("b5_string_grants",{})
				if granted.has(event.skill) and event.skill in p.get("hero_gained",[]):
					event.native_spell_id=int(granted[event.skill])
					event.skill_label=HeroBatch.skill_row(int(event.native_spell_id))[1]
			if _native_batch04() and not event.has("native_spell_id"):
				for spell_id:int in HeroBatch.Batch04.AUX_SPELLS:
					var aux:Array=HeroBatch.skill_row(spell_id)
					if aux[0]==event.get("skill",""):
						event.skill_label=aux[1]
						event.native_spell_id=spell_id
						break
			if _native_v5() and not event.has("native_spell_id"):
				var p := _players[binding_seat]
				if p.get("avatar_ability", "") == event.skill:
					var form := HeroBatch.profile(HeroBatch.key(int(p.avatar_public)))
					var spec: int = form.skills.find(event.skill)
					event.skill_label = form.skill_names[spec]
					event.native_spell_id = form.spell_ids[spec]
				elif event.skill == "chanyuan" and p.get("hero_gained", []).has("chanyuan"):
					event.skill_label = HeroBatch.SPELLS[470][1]
					event.native_spell_id = 470
			if (acquired_gain and event.get("native_spell_id", -1) == 1163) or (mark_gain and event.has("native_spell_id")):
				event.native_skill_cue = true
	if Wu.enabled(self) and (kind == "use" or (kind == "respond" and event.get("card") in ["wuxie", "gz_wuxie", "tao", "jiu"])):
		WuTurn.record_used(self, event)
	if kind == "heal":
		ShuFlow.note_recover(self, int(event.target), int(event.amount))
	if _pc_packs and kind == "skill" and _pack_catalog.skills.has(event.get("skill")):
		event.skill_label = _pack_catalog.skills[event.skill].name
	elif _pcgz and kind == "skill":
		var spell := PracticeData.spell(event.get("skill", ""))
		if not spell.is_empty():
			event.skill_label = spell.name
			event.native_spell_id = spell.id
	_events.append(event)
	_note_private_hand_move(int(event.seq), kind, fields, drawn, reserve)
	if not cast_face.is_empty():
		_public_cast_faces[int(event.seq)] = cast_face
	if kind == "use" and event.get("card") == "sha":
		var frame_id := int(event.get("frame", -1))
		if _pending_cast_faces.has(frame_id):
			_public_cast_faces[int(event.seq)] = _pending_cast_faces[frame_id]
			_pending_cast_faces.erase(frame_id)
	# Only committed public actions with an actual changed face. Inspecting the hand,
	# a private transfer, a failed response and revealing to Fire Attack are not casts.
	if kind in ["use","respond","judge","discard"] and _native_condition_hero_rules():
		var face41:Dictionary=event.get("shown",{})
		var speaker:=int(event.get("provider",event.get("actor",-1)))
		if (speaker in range(_players.size()) and face41.get("printed_suit","")=="spade" and face41.get("suit","")=="heart"
				and _has_skill(speaker,"hongyan") and (kind!="judge" or _native_judgment_override(int(face41.id)).is_empty())):
			Ledger.skill(self,speaker,"hongyan")
	if _native_batch05() and kind=="turn_over":
		Cao15.turned(self,int(event.actor));FieldCards4.jie_turned(self,int(event.actor))
	if _native_batch02_tactics():
		Raiders.observe(self, kind, event)
		DivineCourt.record_play(self, kind, event)
		if kind == "phase":
			MouYangWei.phase_entered(self, int(event.actor), String(event.phase))
		if kind == "phase" and event.phase not in ["play_end", "finished"]:
			_v5_state.b9_phase = int(_v5_state.get("b9_phase", 0)) + 1
			if event.phase == "play" and _native_batch02_shi() and _native_108_skill_cast_rules():
				Shi.kuangxiang_play_entered(self, int(event.actor))
			if event.phase == "prepare":
				if _native_batch05():Star10.clear(self,int(event.actor))
				MouDaobing.note_turn(self, int(event.actor))
				MouJiang.clear_owner(self, int(event.actor))
		Zhong.observe(self, kind, event)
		Zhao.observe(self, kind, event)
		MouArcher.observe_cast(self, kind, event)
		MouArmor.observe(self, kind, event)
		MouGovern.note_peach(self, kind, event)
		MouRenQi.observe(self, kind, event)
		MouZhuge.observe(self, kind, event)
		MouJiang.observe(self, kind, event)
		MouCrowd.observe(self, kind, event)
		MouCoop.observe(self, kind, event)
		MouElite.observe(self, kind, event)
		if kind == "damage":
			MouMarks.observe_damage(self, event)
			MouPhases.after_damage(self, event)
		elif kind == "death":
			_players[int(event.actor)].erase("b29_tian_suit")
		elif kind in ["judgment_attach", "judgment_transfer"] and event.has("shown"):
			MouDeck.note_gain(self, int(event.target), int(event.shown.id))
		MouShang.observe(self, kind, event)
		Zhou.note_reveal(self, kind, event)
		match kind:
			"equip": HeQi.note_field(self, int(event.actor))
			"judgment_attach", "judgment_transfer": HeQi.note_field(self, int(event.target))
		if kind == "use" or (kind == "respond" and event.get("card") in ["shan", "tao", "jiu", "wuxie"]):
			ChenQun.note_card(self, event)
			Cao.observe(self, kind, event)
	if _native_batch02_sharing() and kind in ["use", "respond"]:
		Sun.note_use(self, kind, event)
	if kind in ["use", "respond"]:
		for item: Dictionary in _revealed_materials(event):
			var id := int(item.id)
			_shown_routes[id] = {"seq": _event_serial,
				"to": &"stack" if _ordering.has(id) else &"discard", "seat": -1}
	if _events.size() > MAX_EVENTS:
		var expired: Dictionary = _events.pop_front()
		_hand_move_receipts.erase(int(expired.seq))
		_public_cast_faces.erase(int(expired.seq))
		for item: Dictionary in _revealed_materials(expired):
			var id := int(item.id)
			if int(_shown_routes.get(id, {}).get("seq", -1)) == int(expired.seq):
				_shown_routes.erase(id)
	if _native_batch05():Wild7.observe(self,kind,event)
	if _native_batch05() and kind=="shuffle":
		# Do not reuse newly reshuffled discards in the same FuZhu chain.
		for pending: Dictionary in _frames:
			if pending.kind==House5.FRAME and pending.effect==House5.FU and pending.step=="fu_resolve":pending.washed=true
	if _native_batch05() and kind=="phase_skipped":Envoy8.skipped(self,int(event.actor),event.phase)
	if _native_batch05() and kind=="phase_skipped" and event.phase=="draw":
		_players[int(event.actor)].erase("b5_li_skip")
		_players[int(event.actor)].erase("b7_zhi_skip")
	if _native_batch05() and kind == "heal":
		Court5.healed(self,event)
		Ren5.healed(self,event)
	if _native_batch05() and kind in ["use", "respond"]:
		Post9.observe(self,event)
		Advisers5.observe(self,kind,event)
		if kind=="use":
			Star10.used(self,event)
			Mission8.observe(self,event)
			Pursuit8.observe(self,event)
		Drill6.observe(self,kind,event)
		Zhou13.observe(self,kind,event)
		Vanguard7.note_response(self,kind,event)
		Res5.observe(self,kind,event)
		Ren5.observe(self,kind,event)
		Phases5.observe_jing(self, kind, event)
		Books5.observe(self, kind, event)
		Xue5.observe(self,kind,event)
		Diligence5.observe(self, event)
		if kind == "use":
			Transforms5.equip_used(self, event)
		else:
			Transforms5.scheduled(self, int(event.actor), String(event.get("skill_form", "")), String(event.card))


func _revealed_materials(event: Dictionary) -> Array:
	return event.get("materials", []) if not event.has("shown") else [event.shown]


func _open(kind: String, actor: int, options: Array[Dictionary], frame: Dictionary = {}) -> void:
	if _native_batch02_tactics():
		options = MouArcher.filter_reply(self, kind, actor, options, frame)
	assert(not options.is_empty())
	if _native_batch05():
		if frame.get("kind")=="card":Zhou13.window(frame,kind,actor)
		elif kind=="duel" and not _frames.is_empty() and _frames.back().kind=="card" and _frames.back().effect==frame.get("effect"):
			# This public duel prompt carries the other duelist as source, not the owning card-frame object.
			Zhou13.window(_frames.back(),kind,actor)
	_request_serial += 1
	_choice = {
		"kind": kind, "actor": actor, "request_id": _request_serial, "revision": _revision, "options": options,
		"source": int(frame.get("source", -1)), "target": int(frame.get("target", -1)),
		"effect": String(frame.get("effect", "")), "negated": bool(frame.get("negated", false)),
	}
	if _native_batch03():
		var budget := SPSchemes.timed(self, actor, kind)
		if budget >= 0:
			_choice.decision_seconds = budget
	if kind in ["counter", "harvest_pick"] and frame.has("targets"):
		_choice.card_use = int(frame.id)
	elif kind == "counter" and frame.get("delay_resolution", false):
		_choice.judgment_frame = int(frame.id)
	if frame.has("collateral_victim"):
		_choice.collateral_victim = int(frame.get("j19_collateral",{}).get(str(int(frame.target)),frame.collateral_victim))
	if kind == "fire_pay":
		_choice.suit = frame.fire_suit
	if kind == "ice_pick":
		_choice.effect = "hanbing"
	if kind == "axe_pay":
		_choice.material_count = int(frame.has("paid_first"))
	if kind == "dodge" and frame.has("nature"):
		_choice.nature = frame.nature


func _opt(action: String, card: int = -1, target: int = -1, effective: String = "", skill: String = "") -> Dictionary:
	return {
		"id": "%s:%d:%d:%s:%s" % [action, card, target, effective, skill], "action": action,
		"card": card, "target": target, "effective": effective, "skill": skill,
	}


func _sha_option(action: String, id: int, target: int, skill: String, actor := -1) -> Dictionary:
	var option := _opt(action, id, target, "sha", skill)
	var suit := Wu.suit(self, actor, id) if id >= 0 and actor >= 0 and skill == MouLiuBei.ZHANG else ""
	var nature := _natural_sha(id, "sha", skill, suit, actor)
	if not nature.is_empty():
		option.nature = nature
	return option


func _response_sha_option(action: String, actor: int, target: int, reply: Dictionary) -> Dictionary:
	var op := _sha_option(action, int(reply.card), target, String(reply.skill), actor)
	if Dragon.pair(reply):
		op.b38_pair = true
		op.materials = reply.materials
		op.id += ":lh:%d" % int(reply.materials[1])
	if _native_batch03():
		SPView.copy_pair(op, reply)
	if reply.get("pc_wuyi", false):
		op.pc_wuyi = true
	if (reply.skill == MouLiuBei.DE or reply.get("pc_wuyi", false)) and not String(reply.get("nature", "")).is_empty():
		op.nature = reply.nature
		op.id += ":" + String(reply.nature)
	return op


func _natural_sha(id: int, effect: String, skill: String, suit := "", actor := -1) -> String:
	if effect == "sha" and skill == Design4.ZHAO: return Design4.decree_nature(self, actor, id)
	if effect=="sha" and _native_batch05() and skill==Van18.JIN:return ""
	if effect=="sha" and _native_batch05() and skill==Battle17.HUN:return ""
	if effect=="sha" and _native_batch05() and Hand16.form(skill):return "fire" if skill==Hand16.FIRE else "thunder" if skill==Hand16.THUNDER else ""
	if effect == "sha" and _native_batch03() and (Morph.is_tao(skill) or skill == Morph.MIAO):
		return Morph.nature(skill)
	if effect == "sha" and _native_batch03() and skill == Hanhua.MIAO:
		return "stab"
	if effect == "sha" and _native_batch03() and not SPView.nature(skill).is_empty():
		return SPView.nature(skill)
	if effect == "sha" and skill in [Campaign.FIRE, Campaign.THUNDER]:
		return Campaign.nature(skill)
	if effect == "sha" and skill == Dragon.Fire:
		return "fire"
	if effect == "sha" and MouPhases.is_liaoshi(skill) and _native_batch02_tactics():
		return MouPhases.nature(skill)
	if effect == "sha" and MouCoop.longdan_form(skill) and _native_batch02_tactics():
		return MouCoop.nature(skill)
	if id < 0:
		return ""
	if _native_batch03() and effect == "sha" and not SPKin.copy_nature(skill).is_empty():
		return SPKin.copy_nature(skill)
	if _native_batch03() and skill == SPGrant.AO and effect == "sha":
		return String(_cards[id].get("nature", ""))
	# View-as uses the declared subtype, never mutating the physical card.
	if effect == "sha" and skill == MouLiuBei.ZHANG and _native_batch02_tactics():
		return "fire" if C.is_red(_cards[id].suit if suit.is_empty() else suit) else "thunder"
	if effect == "sha" and skill in ["guhuo", "jie_guhuo"]:
		var payment: Dictionary = _v5_state.get("guhuo_payment", {})
		if int(payment.get("card", -1)) == id:
			return String(payment.get("nature", ""))
	return _cards[id].get("nature", "") if effect == "sha" and skill.is_empty() else ""


func _new_frame(kind: String, fields: Dictionary) -> void:
	_frame_serial += 1
	var frame := {
		"kind": kind, "id": _frame_serial, "parent": -1 if _frames.is_empty() else int(_frames.back().id),
		"step": "start",
	}
	frame.merge(fields, true)
	# An omitted damage amount means one, including in pre-damage and after-damage skill windows.
	if _native_batch04() and kind == "damage" and not frame.has("amount"):
		frame.amount = 1
	if _native_batch05() and kind == "damage":
		Sima22.stamp_hit(self,frame)
		Ben21.stamp(self,frame)
		Advisers5.stamp_damage(self,frame)
		frame.amount=int(frame.get("amount",1))+Vanguard7.counter_damage(self,frame)
	if _native_batch05() and kind=="card" and not frame.get("delay_resolution",false):Pursuit8.stamp_use(self,frame)
	if _native_batch04() and kind in ["card","damage"]:Challenge4.created(self,kind,frame)
	if _native_batch04() and kind=="card":Mission4.stamp(self,frame)
	if _native_batch04() and kind=="card" and not frame.get("delay_resolution",false):Debate4.stamp(self,frame,int(frame.source))
	if _native_batch03() and kind == "damage" and not _frames.is_empty():
		var card_use: Dictionary = _frames.back()
		if card_use.kind == "card":
			SPRaid.decorate_damage(frame, card_use)
			SPRecon.decorate_damage(frame, card_use)
			SPPhase.mark_damage(self, frame, card_use)
			SPView.decorate_damage(frame, card_use)
			SPCharge.decorate_damage(frame, card_use)
			var bonus := int(card_use.get("b52_han_bonus", 0)) + int(card_use.get("b54_feng_damage", 0))
			if bonus > 0 and card_use.get("effect") == frame.get("effect") and int(card_use.get("material", -1)) == int(frame.get("material", -1)):
				frame.amount = int(frame.get("amount", 1)) + bonus
	_frames.append(frame)
	if _native_batch04() and kind=="card":Gift4.created(self,frame)
	if _native_batch04() and kind=="card":Deck4.opening(self,frame)
	if kind == "card" and _native_batch03():
		SPTempo.decorate_card(self, frame)
		SPRaid.card_begun(self, frame)
		SPTactics.add_sha_targets(self, frame)
		SPLinks.card_begun(self, frame)
	if kind == "card" and _native_batch02_tactics():
		if frame.effect == "sha" and MouYangWei.live(self, int(frame.source)):
			frame.ignore_armor = true
		MouArmor.start_card(self, frame)
	if kind == "card" and _native_batch02_bingshi():
		WeiYan.decorate_card(self, frame)
		Yu.card_started(self, frame)


func _advance_phase(next_phase: String) -> void:
	if _native_batch02_routes() and Huang.phase_pending(self, next_phase):
		_v5_state.b6_next_phase = next_phase
		return
	if _native_batch02_tactics() and Zhou.phase_pending(self, next_phase):
		_v5_state.b9_next_phase = next_phase
		return
	if _native_batch04() and Gate4.intercept(self,next_phase):return
	if _native_batch05() and _phase=="prepare" and next_phase!="prepare" and not _native_sp_hidden_phases(_active) and not _hero_turn.get("turned_skip",false):Res5.left_prepare(self,_active)
	if _native_batch04() and _phase=="discard":Testimony4.end_discard(self,_active)
	var after_discard := _phase == "discard"
	if after_discard and next_phase != "discard":
		_hero_turn.erase(Zhao.LIMIT_BATCH)
	if next_phase == "play" and _phase != "play" and _native_jie_fanjian_pair():
		# 713 is once per play phase, including an extra play phase within the same turn.
		_hero_turn.get("used", {}).erase("jie_fanjian")
	_phase = next_phase
	if not (_phase in ["prepare", "judge", "end"] and _native_sp_hidden_phases(_active)):
		_emit("phase", {"phase": _phase, "actor": _active, "round": _round})
	if _variant == A.SIEGE:
		if _phase == "play":
			AE.begin_foundry(self, _active)
		elif _phase == "end":
			AE.salvage(self)
	if _variant == V.TREASURES and _phase == "discard":
		CV.discard_begin(self, _active)
	if _pc_shibei and _phase == "play":
		Sb.queue_play_start(self)
	if _pc_packs and _phase == "end" and _players[_active].alive:
		PackRules.queue_end(self, _active)
	if _variant in MA.RULESETS and _phase == "end":
		Mid.begin_end(self, after_discard)


func _pump() -> void:
	if _one!=null and _players.is_empty():return # Await the actual draft/deployment request.
	var steps := 0
	while _winner.is_empty():
		if not _choice.is_empty():
			if _variant not in MA.RULESETS or not _players[int(_choice.actor)].ma_npc:
				return
			var npc_choice := _choice
			_choice = {}
			_apply(String(npc_choice.kind), int(npc_choice.actor), Mid.npc_option(npc_choice))
		if Qun.enabled(self):
			Qun.flush(self)
		if Shu.enabled(self) and ShuFlow.needs_flush(self):
			ShuFlow.flush(self)
		if Wu.enabled(self) and not _wu.loose_equipment.is_empty():
			WuTurn.flush(self)
		steps += 1
		if steps > 192:
			push_error("Identity kernel failed to reach a decision or terminal state")
			_finish("draw")
			return
		if _pc_relics and not _rel_losses.is_empty():
			Rel.resolve_armor_loss(self)
			continue
		if _pc_junwei and not _jw_pearl_pending.is_empty():
			JW.pearl_draw(self)
			continue
		if _pc_yongjian and not _yj_moves.is_empty():
			_new_frame("yj_move", {"moves": _yj_moves})
			_yj_moves = []
		if _native_v4() and not _hero_hand_losses.is_empty():
			for seat: int in _hero_hand_losses.keys():
				_native_finish_hand_loss(seat, int(_hero_hand_losses[seat]))
			_hero_hand_losses.clear()
		if _native_hero_rules and not _hero_pending.is_empty():
			NativeHero.drain_losses(self)
		if _native_batch05() and Fields18.flush(self):continue
		if _native_batch05() and (Wang11.flush(self) or Dong11.flush(self) or Bells10.flush(self) or Post9.flush(self)):continue
		if _native_batch05() and Ren5.flush(self):continue
		if _native_batch02() and Second.flush(self):
			continue
		if _native_batch02_board() and SecondBoard.flush(self):
			continue
		if _native_batch02_advanced() and (Charge.flush(self) or ZhouFei.flush(self)):
			continue
		if _native_batch02_shi() and Shi.flush(self):
			continue
		if _native_v5() and (_frames.is_empty() or _frames.back().kind != Ledger.FRAME) and Ledger.flush(self):
			continue
		if _native_batch02_sharing():
			Lusu.flush(self)
			if Chen.flush(self):
				continue
		if _native_batch02_tactics():
			Deng.flush_losses(self)
			if (MouDaobing.flush(self) or MouLiuBei.flush(self) or MouShang.flush(self) or MouRenQi.flush(self) or MouShu.flush(self) or Cheng.flush(self) or Cao.flush(self) or Zhou.flush(self) or HeQi.flush(self)
					or ((_frames.is_empty() or _frames.back().kind != ChenQun.FRAME) and ChenQun.flush(self))):
				continue
			if MouDeck.flush(self) or MouFlow.flush(self) or Raiders.flush(self):
				continue
			if Zhao.normalize(self):
				continue
		if _native_batch02_routes():
			if Tian.flush(self) or Huang.flush(self):
				continue
			if _frames.is_empty() and _v5_state.has("b6_next_phase"):
				if Huang.phase_tail(self):
					continue
				var resume_phase := String(_v5_state.b6_next_phase)
				_v5_state.erase("b6_next_phase")
				_advance_phase(resume_phase)
				continue
		if _native_batch02_tactics() and _frames.is_empty() and _v5_state.has("b9_next_phase"):
			if Zhou.phase_end(self):
				continue
			var next_phase := String(_v5_state.b9_next_phase)
			_v5_state.erase("b9_next_phase")
			_advance_phase(next_phase)
			continue
		if _native_batch03():
			if _native_batch05() and (Forecast20.flush(self) or Council19.flush(self) or Xue5.flush(self) or Transforms5.flush(self) or Court5.flush(self) or Books5.flush(self)):
				continue
			SPExchange.flush(self)
			SPTalisman.flush(self)
			SPMomentum.flush(self)
			if _native_batch04() and (Testimony4.flush(self) or Slander4.flush(self) or Orders4.flush(self) or Design4.flush(self) or Records4.flush(self) or Decree4.flush(self) or FieldCards4.flush(self) or Classics4.flush(self) or Gift4.flush(self) or Strat4.flush(self) or Deck4.flush(self) or Judges4.flush(self) or Counsel4.flush(self) or Court4.flush(self) or Piles4.flush(self) or YJHand.flush(self)):
				continue
			if SPStrike.flush(self) or SPVitals.flush(self) or SPHand.flush(self) or SPBlood.flush(self) or SPJudge.flush(self) or SPSupply.flush(self) or SPWard.flush(self) or SPLegacy.flush(self) or SPLinks.flush(self) or SPPosts.flush(self) or SPKin.flush(self) or SPCharge.flush(self) or JiTrio.flush(self) or SPSchemes.flush(self) or Foundry.flush(self) or Counsel.flush(self) or Dress.flush(self) or Att.flush(self):
				continue
		if _one!=null and Sup.commit_ready(self):continue
		if not _frames.is_empty():
			var frame: Dictionary = _frames.back()
			match frame.kind:
				NativeHero.FRAME: NativeHero.step(self, frame)
				Pindian.FRAME: Pindian.step(self, frame)
				NativeBattle.FRAME: NativeBattle.step(self, frame)
				NativeReaction.FRAME: NativeReaction.step(self, frame)
				NativeTurn.FRAME: NativeTurn.step(self, frame)
				NativeCard.FRAME: NativeCard.step(self, frame)
				Restrict.FRAME: Restrict.step(self, frame)
				Avatar.FRAME: Avatar.step(self, frame)
				Bluff.FRAME: Bluff.step(self, frame)
				Ledger.FRAME: Ledger.step(self, frame)
				Cycle.FRAME: Cycle.step(self, frame)
				Second.FRAME: Second.step(self, frame)
				SecondBoard.FRAME: SecondBoard.step(self, frame)
				Charge.FRAME: Charge.step(self, frame)
				ZhouFei.FRAME: ZhouFei.step(self, frame)
				YanYan.FRAME: YanYan.step(self, frame)
				Shi.FRAME: Shi.step(self, frame)
				ShiAttack.FRAME: ShiAttack.step(self, frame)
				Yu.FRAME: Yu.step(self, frame)
				WeiYan.FRAME: WeiYan.step(self, frame)
				Yang.FRAME: Yang.step(self, frame)
				Lu.FRAME: Lu.step(self, frame)
				Tian.FRAME: Tian.step(self, frame)
				Huang.FRAME: Huang.step(self, frame)
				Guo.FRAME: Guo.step(self, frame)
				Zhang.FRAME: Zhang.step(self, frame)
				Lusu.FRAME: Lusu.step(self, frame)
				Sun.FRAME: Sun.step(self, frame)
				Xin.FRAME: Xin.step(self, frame)
				Chen.FRAME: Chen.step(self, frame)
				Huan.FRAME: Huan.step(self, frame)
				Deng.FRAME: Deng.step(self, frame)
				Zhong.FRAME: Zhong.step(self, frame)
				SunChen.FRAME: SunChen.step(self, frame)
				Cheng.FRAME: Cheng.step(self, frame)
				Cao.FRAME: Cao.step(self, frame)
				ChenQun.FRAME: ChenQun.step(self, frame)
				Zhou.FRAME: Zhou.step(self, frame)
				Qiao.FRAME: Qiao.step(self, frame)
				HeQi.FRAME: HeQi.step(self, frame)
				Zhao.FRAME: Zhao.step(self, frame)
				MouTong.FRAME: MouTong.step(self, frame)
				MouStrategy.FRAME: MouStrategy.step(self, frame)
				MouShu.FRAME: MouShu.step(self, frame)
				MouWei.FRAME: MouWei.step(self, frame)
				MouArcher.FRAME: MouArcher.step(self, frame)
				MouArmor.FRAME: MouArmor.step(self, frame)
				MouDisclose.FRAME: MouDisclose.step(self, frame)
				MouGovern.FRAME: MouGovern.step(self, frame)
				MouRenQi.FRAME: MouRenQi.step(self, frame)
				MouDaobing.FRAME: MouDaobing.step(self, frame)
				MouDaqiao.FRAME: MouDaqiao.step(self, frame)
				MouLiuBei.FRAME: MouLiuBei.step(self, frame)
				MouXunYu.FRAME: MouXunYu.step(self, frame)
				MouZhuge.FRAME: MouZhuge.step(self, frame)
				MouJiang.FRAME: MouJiang.step(self, frame)
				MouCrowd.FRAME: MouCrowd.step(self, frame)
				MouMartial.FRAME: MouMartial.step(self, frame)
				MouCoop.FRAME: MouCoop.step(self, frame)
				MouElite.FRAME: MouElite.step(self, frame)
				MouMarks.FRAME: MouMarks.step(self, frame)
				MouDeck.FRAME: MouDeck.step(self, frame)
				MouJia.FRAME: MouJia.step(self, frame)
				MouFlow.FRAME: MouFlow.step(self, frame)
				MouPhases.FRAME: MouPhases.step(self, frame)
				MouStrike.FRAME: MouStrike.step(self, frame)
				MouBonds.FRAME: MouBonds.step(self, frame)
				Divine.FRAME: Divine.step(self, frame)
				DivineRage.FRAME: DivineRage.step(self, frame)
				Dragon.FRAME: Dragon.step(self, frame)
				DivineAwake.FRAME: DivineAwake.step(self, frame)
				DivineCourt.FRAME: DivineCourt.step(self, frame)
				Diplomacy.FRAME: Diplomacy.step(self, frame)
				Campaign.FRAME: Campaign.step(self, frame)
				Raiders.FRAME: Raiders.step(self, frame)
				Tempest.FRAME: Tempest.step(self, frame)
				ShanLi.FRAME: ShanLi.step(self, frame)
				Wind.FRAME: Wind.step(self, frame)
				Book.FRAME: Book.step(self, frame)
				Majun.FRAME: Majun.step(self, frame)
				ShanJia.FRAME: ShanJia.step(self, frame)
				SPStrike.FRAME: SPStrike.step(self, frame)
				SPExchange.FRAME: SPExchange.step(self, frame)
				SPVitals.FRAME: SPVitals.step(self, frame)
				SPContest.FRAME: SPContest.step(self, frame)
				SPHand.FRAME: SPHand.step(self, frame)
				SPStock.FRAME: SPStock.step(self, frame)
				SPBlood.FRAME: SPBlood.step(self, frame)
				SPTempo.FRAME: SPTempo.step(self, frame)
				SPJudge.FRAME: SPJudge.step(self, frame)
				SPTalisman.FRAME: SPTalisman.step(self, frame)
				SPAccord.FRAME: SPAccord.step(self, frame)
				SPRaid.FRAME: SPRaid.step(self, frame)
				SPParcel.FRAME: SPParcel.step(self, frame)
				SPMomentum.FRAME: SPMomentum.step(self, frame)
				YJHand.FRAME: YJHand.step(self, frame)
				Letter4.FRAME: Letter4.step(self,frame)
				Testimony4.FRAME: Testimony4.step(self,frame)
				Book4.FRAME: Book4.step(self,frame)
				Slander4.FRAME: Slander4.step(self,frame)
				Commission4.FRAME: Commission4.step(self,frame)
				Seal4.FRAME: Seal4.step(self,frame)
				Stupa4.FRAME: Stupa4.step(self,frame)
				Merit4.FRAME: Merit4.step(self,frame)
				Books5.FRAME: Books5.step(self, frame)
				Strings5.FRAME: Strings5.step(self,frame)
				Debate5.FRAME: Debate5.step(self,frame)
				Fortune5.FRAME: Fortune5.step(self,frame)
				Xue5.FRAME: Xue5.step(self,frame)
				House5.FRAME: House5.step(self,frame)
				Phases5.FRAME: Phases5.step(self, frame)
				Ordinance5.FRAME: Ordinance5.step(self,frame)
				Advisers5.FRAME: Advisers5.step(self,frame)
				Life5.FRAME: Life5.step(self,frame)
				Res5.FRAME: Res5.step(self,frame)
				Drill6.FRAME: Drill6.step(self,frame)
				Parley7.FRAME: Parley7.step(self,frame)
				Vanguard7.FRAME: Vanguard7.step(self,frame)
				Wild7.FRAME: Wild7.step(self,frame)
				Envoy8.FRAME: Envoy8.step(self,frame)
				Appraise8.FRAME: Appraise8.step(self,frame)
				Pursuit8.FRAME: Pursuit8.step(self,frame)
				Mission8.FRAME: Mission8.step(self,frame)
				Star10.FRAME: Star10.step(self,frame)
				Bells10.FRAME: Bells10.step(self,frame)
				Post9.FRAME: Post9.step(self,frame)
				Jewels9.FRAME: Jewels9.step(self,frame)
				Province9.FRAME: Province9.step(self,frame)
				Wen9.FRAME: Wen9.step(self,frame)
				Front12.FRAME: Front12.step(self,frame)
				Min12.FRAME: Min12.step(self,frame)
				Fields18.FRAME: Fields18.step(self,frame)
				Sup.FRAME: Sup.choose_options(self,int(frame.target),_one.available(int(frame.target)),Sup.DEPLOY,frame)
				DSkills.FRAME: DSkills.step(self,frame)
				Sima22.FRAME: Sima22.step(self,frame)
				Ben21.FRAME: Ben21.step(self,frame)
				Forecast20.FRAME: Forecast20.step(self,frame)
				Council19.FRAME: Council19.step(self,frame)
				Household19.FRAME: Household19.step(self,frame)
				Van18.FRAME: Van18.step(self,frame)
				Battle17.FRAME: Battle17.step(self,frame)
				Plans17.FRAME: Plans17.step(self,frame)
				Hand16.FRAME: Hand16.step(self,frame)
				Cao15.FRAME: Cao15.step(self,frame)
				Turns14.FRAME: Turns14.step(self,frame)
				Zhou13.FRAME: Zhou13.step(self,frame)
				Martial13.FRAME: Martial13.step(self,frame)
				Wen12.FRAME: Wen12.step(self,frame)
				Frontier11.FRAME: Frontier11.step(self,frame)
				Fa11.FRAME: Fa11.step(self,frame)
				Dong11.FRAME: Dong11.step(self,frame)
				Wang11.FRAME: Wang11.step(self,frame)
				Regent9.FRAME: Regent9.step(self,frame)
				Command6.FRAME: Command6.step(self,frame)
				Conduct6.FRAME: Conduct6.step(self,frame)
				Ren5.FRAME: Ren5.step(self,frame)
				Gifts5.FRAME: Gifts5.step(self,frame)
				Oath5.FRAME: Oath5.step(self,frame)
				Court5.FRAME: Court5.step(self, frame)
				Transforms5.FRAME: Transforms5.step(self, frame)
				Pact5.FRAME: Pact5.step(self, frame)
				Gold4.FRAME: Gold4.step(self,frame)
				Orders4.FRAME: Orders4.step(self,frame)
				Design4.FRAME: Design4.step(self,frame)
				Records4.FRAME: Records4.step(self,frame)
				Round4.FRAME: Round4.step(self,frame)
				Decree4.FRAME: Decree4.step(self,frame)
				Mobil4.FRAME: Mobil4.step(self,frame)
				FieldCards4.FRAME: FieldCards4.step(self,frame)
				Front4.FRAME: Front4.step(self,frame)
				Classics4.FRAME: Classics4.step(self,frame)
				Rulers4.FRAME: Rulers4.step(self,frame)
				Contest4.FRAME: Contest4.step(self,frame)
				Gate4.FRAME: Gate4.step(self,frame)
				Gift4.FRAME: Gift4.step(self,frame)
				Challenge4.FRAME: Challenge4.step(self,frame)
				Strat4.FRAME: Strat4.step(self,frame)
				Mission4.FRAME: Mission4.step(self,frame)
				War4.FRAME: War4.step(self,frame)
				Deck4.FRAME: Deck4.step(self,frame)
				Judges4.FRAME: Judges4.step(self,frame)
				Counsel4.FRAME: Counsel4.step(self,frame)
				Sha4.FRAME: Sha4.step(self,frame)
				Supply4.FRAME: Supply4.step(self,frame)
				Handplay4.FRAME: Handplay4.step(self,frame)
				Court4.FRAME: Court4.step(self, frame)
				Debate4.FRAME: Debate4.step(self, frame)
				Piles4.FRAME: Piles4.step(self, frame)
				Fu4.FRAME: Fu4.step(self, frame)
				Bureau4.FRAME: Bureau4.step(self, frame)
				YJSeal.FRAME: YJSeal.step(self, frame)
				YJField.FRAME: YJField.step(self, frame)
				YJDraw.FRAME: YJDraw.step(self, frame)
				Omens4.FRAME: Omens4.step(self, frame)
				SPFour.FRAME: SPFour.step(self, frame)
				SPTactics.FRAME: SPTactics.step(self, frame)
				SPSupply.FRAME: SPSupply.step(self, frame)
				SPWard.FRAME: SPWard.step(self, frame)
				SPLegacy.FRAME: SPLegacy.step(self, frame)
				SPField.FRAME: SPField.step(self, frame)
				SPChambers.FRAME: SPChambers.step(self, frame)
				SPPolicy.FRAME: SPPolicy.step(self, frame)
				SPLinks.FRAME: SPLinks.step(self, frame)
				SPEdict.FRAME: SPEdict.step(self, frame)
				SPTargets.FRAME: SPTargets.step(self, frame)
				SPRecon.FRAME: SPRecon.step(self, frame)
				SPPosts.FRAME: SPPosts.step(self, frame)
				SPPhase.FRAME: SPPhase.step(self, frame)
				SPView.FRAME: SPView.step(self, frame)
				SPGrant.FRAME: SPGrant.step(self, frame)
				SPKin.FRAME: SPKin.step(self, frame)
				SPTrial.FRAME: SPTrial.step(self, frame)
				SPCharge.FRAME: SPCharge.step(self, frame)
				JiTrio.FRAME: JiTrio.step(self, frame)
				SPSchemes.FRAME: SPSchemes.step(self, frame)
				Court.FRAME: Court.step(self, frame)
				Att.FRAME: Att.step(self, frame)
				Dress.FRAME: Dress.step(self, frame)
				Hanhua.FRAME: Hanhua.step(self, frame)
				Pang.FRAME: Pang.step(self, frame)
				Foundry.FRAME: Foundry.step(self, frame)
				Counsel.FRAME: Counsel.step(self, frame)
				MouShang.FRAME: MouShang.step(self, frame)
				MouGan.FRAME: MouGan.step(self, frame)
				Lords.LOAN: Lords.loan_step(self, frame)
				Lords.RENDE: Lords.rende_step(self, frame)
				"card": _card_step(frame)
				"damage": _damage_step(frame)
				"rescue": _rescue_step(frame)
				"jizhi": _jizhi_step(frame)
				"judge": Skills.judge_step(self, frame)
				Practice.FRAME: Practice.step(self, frame)
				WeiRules.FRAME: WeiRules.step(self, frame)
				WeiComplete.FRAME: WeiComplete.step(self, frame)
				Shu.FRAME: Shu.step(self, frame)
				ShuFlow.FRAME: ShuFlow.step(self, frame)
				Wu.FRAME: Wu.step(self, frame)
				WuTurn.FRAME: WuTurn.step(self, frame)
				WuPlay.FRAME: WuPlay.step(self, frame)
				Qun.FRAME: Qun.step(self, frame)
				QunPlay.FRAME: QunPlay.step(self, frame)
				QunBattle.FRAME: QunBattle.step(self, frame)
				"pack_end": PackRules.end_step(self, frame)
				"spear": Gear.spear_step(self, frame)
				"ox": _open("ox_transfer", int(frame.source), frame.options, frame)
				"yj_move": Yongjian.move_step(self, frame)
				"sb_lianheng": Sb.lianheng_step(self, frame)
				"sb_seal": _open("sb_seal", int(frame.source), frame.options, frame)
				"gz_pearl": Rel.pearl_step(self, frame)
				JW.DEATH_FRAME: JW.death_step(self, frame)
				Mid.POSSESS: Mid.pick_step(self, frame)
				Mid.RAGE: Mid.rage_step(self, frame)
			continue
		if _variant in MA.RULESETS and int(_ma.pending_spawn) >= 0:
			Mid.spawn_pending(self)
			continue
		if _pcgz:
			Country.check_end(self)
			if finished():
				return
		match _phase:
			"native_reseat":
				if Diplomacy.offer_reseat(self):
					continue
				var original_setup: Dictionary = _v5_state.get("b41_deal_setup", {})
				_v5_state.erase("b41_deal_setup")
				_deal_initial(original_setup, false)
			"hero_setup":
				if _native_batch02_advanced() and YanYan.setup(self):
					continue
				if _native_batch02_tactics() and (MouGovern.setup(self) or MouRenQi.setup(self) or MouShang.setup(self)):
					continue
				if _native_batch03():
					SPTalisman.setup(self)
					SPMomentum.setup(self)
					SPField.setup(self)
					if _native_batch04():Commission4.setup(self)
					if _native_batch04():Gold4.setup(self)
					if _native_batch04():Challenge4.setup(self)
					if _native_batch05() and (Household19.setup(self) or Front12.setup(self) or Wen12.setup(self) or Ordinance5.setup(self) or Oath5.setup(self)):continue
					if _native_batch04() and (Records4.setup(self) or Decree4.setup(self) or Mobil4.setup(self) or SPFour.setup(self)):
						continue
					if Court.setup(self) or Dress.setup(self) or SPBlood.setup(self) or Foundry.setup(self):
						continue
				if not (Avatar.setup(self) or Ledger.setup(self)):
					_phase = "opening_hand" if _opening_redraw != "disabled" else "prepare"
			"opening_hand":
				var left := int(C.OPENING_REDRAW_LIMITS[_opening_redraw]) - _opening_used
				var held: int = _players[0].hand.size()
				if left <= 0 or held == 0 or _deck.size() + _discard.size() < held:
					_phase = "prepare"
				else:
					_open("opening_hand", 0, [_opt("redraw"), _opt("pass")])
					_choice.redraw_left = left
			"prepare":
				if _native_batch03():
					if Court.return_if_due(self, _active):
						continue
					if _native_batch04():
						if _native_batch05():
							Parley7.turn_open(self,_active)
							Appraise8.turn_open(self,_active)
							if Council19.turn_open(self,_active):continue
							if Province9.turn_open(self,_active):continue
							if Wild7.turn_open(self,_active):continue
						if _native_batch05() and Conduct6.turn_open(self,_active):continue
						if _native_batch05() and Ren5.turn_open(self,_active):continue
						if Records4.round_open(self):continue
						if Round4.round_open(self):continue
						if Decree4.round_open(self):continue
						if Seal4.turn_open(self,_active):continue
						if Commission4.turn_open(self,_active):continue
						if Gold4.turn_open(self,_active):continue
						if Records4.turn_open(self,_active):continue
						YJSeal.turn_open(self, _active)
						Omens4.turn_start(self, _active)
					SPAccord.turn_open(self, _active)
					SPParcel.turn_open(self, _active)
					SPWard.turn_open(self, _active)
					SPLegacy.turn_open(self, _active)
					SPPolicy.turn_open(self, _active)
					SPRecon.turn_open(self, _active)
					if Dress.round_open(self) or Counsel.round_open(self) or SPTargets.turn_open(self, _active):
						continue
				if _native_batch02_tactics():
					if Tempest.round_open(self):
						continue
					DivineRage.setup(self)
					DivineCourt.setup(self)
					Campaign.setup(self)
					Raiders.turn_open(self, _active)
					DivineCourt.boundary(self, _active)
					Divine.prepare(self, _active)
					if Divine.setup(self):
						continue
				if _native_batch02_tactics() and (MouJia.round_open(self) or Qiao.round_open(self) or MouZhuge.round_open(self) or MouMartial.round_open(self)):
					continue
				if _native_batch02_sharing() and Chen.turn_begin(self, _active):
					continue
				if _native_v5() and Avatar.boundary(self, _active, true):
					continue
				if _native_hero_rules and int(_hero_turn.get("turn", 0)) == _turn:
					if _native_batch02_tactics() and _hero_turn.get("b17_prepare_pending", false):
						_hero_turn.erase("b17_prepare_pending")
						if NativeHero.prepare_after_start(self, _active):
							continue
					if not _native_prepare_abilities(_active):
						_advance_phase("judge")
					continue
				if Shu.enabled(self) and _shu.phase.get("reveal_done", false):
					if ShuFlow.offer_prepare(self, _active) or (Wu.enabled(self) and WuTurn.offer_prepare(self, _active)):
						continue
					_shu.phase.erase("reveal_done")
					_advance_phase("judge")
					continue
				if not _variant.is_empty() and _cv_prepared_turn == _turn:
					_advance_phase("judge")
					continue
				if _pc_shibei:
					_sb = Sb.fresh_turn()
				if _pc_relics:
					_rel = Rel.fresh_turn()
				_sha_used = 0
				_wine_used = false
				_ox_used = false
				_skip_play = false
				_skip_draw = false
				if _pcgz:
					Practice.prepare(self, _active)
				if Shu.enabled(self):
					ShuFlow.prepare(self)
				if Wu.enabled(self):
					WuTurn.new_turn(self)
				if Qun.enabled(self):
					_qun.turn = {}
				if not _native_sp_hidden_phases(_active):
					_emit("phase", {"phase": "prepare", "actor": _active, "round": _round})
				if PracticeData.has_fierce(_practice_ruleset) and not _gz_fierce and Practice.fierce_endgame(_players):
					_gz_fierce = true
					_emit("gz_fierce", {"actor": _active})
				if WeiRules.enabled(self) and WeiRules.prepare(self, _active):
					continue
				if _pc_junwei:
					AE.prepare(self, _active)
					if _variant == J.RULESET:
						JW.prepare_book(self, _active)
				if _pc_guozhan:
					Country.prepare(self, _active)
				elif not _variant.is_empty():
					_cv_prepared_turn = _turn
					CV.prepare(self, _active)
					if _variant in MA.RULESETS:
						Mid.prepare(self, _active)
					if _advanced:
						AE.prepare(self, _active)
				elif not (_native_hero_rules and NativeHero.start_turn(self, _active)):
					if not _native_prepare_abilities(_active):
						_advance_phase("judge")
			"judge":
				if _one!=null and _present(_active) and DSkills.skip_judge(self,_active):continue
				if not _players[_active].alive:
					_advance_phase("end")
					continue
				if not _native_sp_hidden_phases(_active):
					if _native_batch02_tactics() and MouPhases.skip_phase(self, "judge"):
						continue
					if _native_hero_rules:
						if _hero_turn.get("shensu_skip_judge", false):
							var shensu := String(_hero_turn.get("shensu_name", "shensu"))
							_emit("phase_skipped", {"actor": _active, "phase": "judge", "skill": shensu})
							_emit("phase_skipped", {"actor": _active, "phase": "draw", "skill": shensu})
							NativeHero.after_draw_skipped(self, _active)
							_enter_play_or_discard()
							continue
						if NativeHero.offer_shensu(self, _active, "judge"):
							continue
					if _pcgz and Practice.begin_judge_phase(self, _active):
						continue
					if _native_v4() and NativeTurn.offer_phase(self, _active, "judge"):
						continue
					if WeiComplete.offer_phase(self, _active, "judge"):
						continue
					if WeiRules.enabled(self) and WeiRules.before_sha_skip(self, _active, true):
						continue
					if _native_batch04() and (FieldCards4.judge_open(self,_active) or Court4.judge_open(self,_active)):
						continue
					var pending := _latest_pending_judgment()
					if not pending.is_empty():
						# Latest eligible material resolves first. Each frame owns its Wuxie chain.
						_new_frame("card", {"source": int(pending.source), "target": _active,
							"material": int(pending.id), "effect": _pending_effect(pending),
							"step": "begin_judgment", "delay_resolution": true})
						if pending.get("v4_no_response", false):
							_frames.back().v4_no_response = true
						continue
				if _native_batch02_tactics() and MouPhases.planned(self, "draw"):
					_advance_phase("draw")
				elif _native_batch03() and Att.skip_draw(self, _active):
					_emit("phase_skipped", {"actor": _active, "phase": "draw", "skill": Att.YAO})
					NativeHero.after_draw_skipped(self, _active)
					_enter_play_or_discard()
				elif _native_batch04() and Gold4.skip(self,_active,"draw"):
					_native_skip_draw(_active)
				elif _skip_draw or (_native_batch02_shi() and _hero_turn.get("b4_tan_skip_draw", false)):
					var skip_event := {"actor": _active, "phase": "draw"}
					if _skip_draw:
						skip_event.card = "bingliang"
					else:
						skip_event.skill = "shi_tanfeng"
					_emit("phase_skipped", skip_event)
					if _native_hero_rules:
						NativeHero.after_draw_skipped(self, _active)
					_enter_play_or_discard()
				else:
					_advance_phase("draw")
			"draw":
				if _native_batch02_tactics() and MouPhases.skip_phase(self, "draw"):
					continue
				if _native_batch05() and Plans17.skip_draw(self,_active):continue
				if _native_batch05() and Conduct6.skip_draw(self,_active):continue
				if _native_batch05() and Parley7.skip_draw(self,_active):continue
				if _native_batch02_routes():
					Guo.draw_begin(self, _active)
				if _native_v4():
					if _hero_turn.get("v4_draw_done", false):
						if _native_batch05() and _hero_turn.get("j18_draw_tail",false):
							_hero_turn.erase("j18_draw_tail")
							_native_yj4_replaced_draw(_active)
							continue
						if _native_batch03() and (SPStock.finish_draw(self, _active) or SPField.finish_draw(self, _active) or SPChambers.draw_end(self, _active) or (_native_batch05() and Books5.draw_end(self, _active)) or (_native_batch04() and Bureau4.qing(self, _active, true))):
							continue
						_enter_play_or_discard()
						continue
					if NativeTurn.offer_phase(self, _active, "draw"):
						continue
				if WeiComplete.offer_phase(self, _active, "draw"):
					continue
				if Shu.enabled(self) and ShuFlow.offer_draw(self, _active):
					continue
				if _pcgz and Practice.begin_draw(self, _active):
					continue
				if _native_batch03():
					if SPField.skips_draw(self, _active):
						_emit("phase_skipped", {"actor": _active, "phase": "draw", "skill": SPField.YI})
						_native_skip_draw(_active)
						continue
					if SPParcel.skips_draw(self, _active):
						_emit("phase_skipped", {"actor": _active, "phase": "draw", "skill": SPParcel.KUAN})
						_native_skip_draw(_active)
						continue
					if SPStock.skipped_draw(self):
						_emit("phase_skipped", {"actor": _active, "phase": "draw", "skill": SPStock.BI})
						_native_skip_draw(_active)
						continue
					if _native_batch04():Supply4.draw_open(self,_active)
					if _native_batch05() and (Fields18.draw_open(self,_active) or Zhou13.draw_open(self,_active) or Conduct6.draw_start(self,_active) or Ren5.draw_start(self,_active)):continue
					if _native_batch05() and House5.draw_open(self,_active):continue
					if _native_batch04() and (Deck4.draw_open(self,_active) or Piles4.draw_open(self,_active) or YJDraw.draw_open(self, _active)):
						continue
					if SPStock.draw_open(self, _active) or SPVitals.offer_draw(self, _active) or SPJudge.draw_offer(self, _active):
						continue
				var amount := 3 if _pc_shibei and Sb.seal_active(self, _active) else 2
				if _native_batch02_tactics():
					amount += Raiders.camp_bonus(self, _active)
				if _native_batch02_tactics() and Divine.draw_offer(self, _active):
					continue
				if _native_v3() and NativeBattle.draw_offer(self, _active):
					continue
				if _native_hero_rules:
					amount = NativeHero.draw_amount(self, _active, amount)
					if amount < 0:
						continue
				if _native_v5():
					amount = Cycle.draw_amount(self, _active, amount)
				if _native_v4():
					amount = NativeTurn.draw_count(self, _active, amount)
				if _native_batch02_tactics():
					amount += MouArmor.draw_bonus(self, _active) + MouDisclose.draw_bonus(self, _active)
				if Wu.enabled(self):
					if WuTurn.offer_draw(self, _active):
						continue
					amount += WuTurn.draw_bonus(self)
				if _native_batch03():
					if _native_batch04():
						if Gold4.mark(self,_active)==1093:amount+=4
						amount += YJDraw.delta(self, _active) + int(_hero_turn.get("yj4_du_draw_bonus",0))
						if _native_batch05():amount += Front12.drawn(self,_active) + Appraise8.draw_bonus(self,_active) + Fortune5.draw_bonus(self,_active) + Ordinance5.bonus(self,_active,0) + Conduct6.bonus(self,_active)
					amount = SPJudge.draw_count(self, SPVitals.draw_amount(self, _active, amount) + SPStock.draw_bonus(self))
					if _native_batch04() and 2 in Omens4.stars(self, _active):
						amount += 2
					amount = maxi(0, amount + Dress.stat(self, _active, 0))
					amount = SPField.mark_draw(self, _active, amount)
				if WeiRules.enabled(self):
					if WeiRules.draw(self, _active, amount):
						continue
				else:
					_draw(_active, AE.draw_amount(self, _active, amount) if _variant == A.MYTH else amount)
				if _native_v4():
					_hero_turn.v4_draw_done = true
					if _native_batch03():
						SPJudge.draw_tail(self)
					if NativeTurn.after_draw(self, _active):
						continue
				if Wu.enabled(self) and WuTurn.after_draw(self, _active):
					continue
				if _native_batch03() and (SPStock.finish_draw(self, _active) or SPField.finish_draw(self, _active) or SPChambers.draw_end(self, _active) or (_native_batch05() and Books5.draw_end(self, _active)) or (_native_batch04() and Bureau4.qing(self, _active, true))):
					continue
				_enter_play_or_discard()
			"play":
				if not _players[_active].alive:
					_advance_phase("end")
				elif (_native_batch05() and Envoy8.skip(self,_active,"play")) or (_native_batch04() and Gold4.skip(self,_active,"play")):
					if not _finish_extra_liuli_play():_advance_phase("discard")
				elif _native_batch02_tactics() and MouPhases.skip_phase(self, "play"):
					continue
				elif _native_batch02_tactics() and MouLiuBei.skip_due(self, _active):
					if not _finish_extra_liuli_play():
						_advance_phase("discard")
				elif _native_hero_rules and _hero_turn.get("shensu_skip_play", false):
					var shensu := String(_hero_turn.get("shensu_name", "shensu"))
					_emit("phase_skipped", {"actor": _active, "phase": "play", "skill": shensu})
					if not _finish_extra_liuli_play():
						_advance_phase("discard")
				elif _native_hero_rules and NativeHero.offer_shensu(self, _active, "play"):
					continue
				elif _native_v4() and NativeTurn.offer_phase(self, _active, "play"):
					continue
				elif WeiComplete.offer_phase(self, _active, "play"):
					continue
				elif Shu.enabled(self) and ShuFlow.offer_play_skip(self, _active):
					continue
				elif Qun.enabled(self) and QunPlay.offer_shuangren(self, _active):
					continue
				elif Wu.enabled(self) and WuTurn.offer_fenxun(self, _active):
					continue
				elif WeiRules.enabled(self) and WeiRules.before_sha_skip(self, _active, false):
					continue
				else:
					if _native_batch05() and Cao15.play_open(self,_active):continue
					if _native_batch05():Ordinance5.play_open(self,_active)
					if _native_batch02_tactics():
						MouCrowd.play_open(self, _active)
						MouWei.play_open(self, _active)
						MouLiuBei.play_open(self, _active)
						if Campaign.play_begin(self, _active) or DivineAwake.play_begin(self, _active) or Wind.play_open(self, _active):
							continue
						if (MouShang.play_open(self, _active) or MouTong.play_open(self, _active) or MouStrategy.play_open(self, _active)
								or MouArcher.play_open(self, _active) or MouArmor.play_open(self, _active) or MouGovern.play_open(self, _active)
								or MouMartial.play_open(self, _active) or MouDeck.play_open(self, _active)):
							continue
					if _native_batch05():Front12.play_open(self,_active)
					if _native_batch05() and (Dong11.play_open(self,_active) or Court5.play_open(self, _active) or Phases5.play_open(self, _active) or Drill6.play_open(self,_active) or Vanguard7.play_open(self,_active) or Appraise8.play_open(self,_active) or Province9.play_open(self,_active)):
						continue
					if _native_batch05() and Ben21.play_open(self,_active):continue
					if _native_batch05() and Household19.play_open(self,_active):continue
					if _native_batch04() and (Commission4.play_open(self,_active) or Gold4.play_open(self,_active) or Orders4.play_open(self,_active) or Design4.play_open(self,_active) or Classics4.play_open(self,_active) or Gift4.play_open(self,_active) or Challenge4.play_open(self,_active) or Mission4.play_open(self,_active) or Piles4.play_open(self,_active) or Bureau4.play_open(self, _active)):
						continue
					if _native_batch02_bingshi() and WeiYan.play_open(self, _active):
						continue
					if _native_batch02_shi():
						Shi.play_opening(self, _active)
						if ShiAttack.play_opening(self, _active):
							continue
					if _native_batch03() and (Foundry.foundry(self, _active) or SPSchemes.kuang_open(self, _active) or SPPhase.play_open(self, _active)):
						continue
					if _native_batch03() and (SPPhase.wants_end(self, _active) or SPSchemes.timed(self, _active, "play") == 0):
						_apply("play", _active, _opt("end"))
						continue
					if _native_batch03() and (SPBlood.play_open(self, _active) or SPStock.play_open(self, _active) or SPTempo.play_open(self, _active) or SPParcel.play_open(self, _active) or SPMomentum.play_open(self, _active) or SPTactics.play_open(self, _active) or SPSupply.play_open(self, _active) or SPWard.play_open(self, _active) or SPChambers.play_open(self, _active) or SPPolicy.play_open(self, _active) or SPLinks.play_open(self, _active)):
						continue
					_open("play", _active, _play_options(_active))
			"play_end":
				if _native_batch05() and _present(_active) and (Ren5.play_end(self,_active) or Res5.play_end(self,_active) or Command6.play_end(self,_active)):continue
				if _native_batch05() and _present(_active) and Piles4.jie_play_end(self, _active):
					continue
				if _native_batch04() and _present(_active) and (Stupa4.play_end(self,_active) or Decree4.play_end(self,_active) or Mobil4.play_end(self,_active) or Gate4.play_end(self,_active) or Gift4.play_end(self,_active) or Supply4.play_end(self,_active) or YJHand.play_end(self, _active)):
					continue
				if _native_batch03() and (SPHand.play_end(self, _active) or SPContest.play_end(self, _active) or SPTempo.play_end(self, _active) or SPTactics.play_end(self, _active) or SPTargets.play_end(self, _active) or Counsel.end_play(self, _active)):
					continue
				if _native_batch02_tactics() and (MouLiuBei.at_play_end(self, _active) or MouShang.at_play_end(self, _active) or MouCoop.at_play_end(self, _active) or MouMarks.at_play_end(self, _active) or Tempest.play_end(self, _active)):
					continue
				if _present(_active) and (ShiAttack.at_play_end(self, _active) or Shi.at_play_end(self, _active)):
					continue
				if _native_batch02_bingshi() and _present(_active):
					Lu.finish_play(self, _active)
				if _native_batch03() and SPTempo.extra_play(self, _active):
					continue
				if (not _native_batch02_tactics() or not MouPhases.finish_extra(self)) and not _finish_extra_liuli_play():
					_advance_phase("discard")
			"discard":
				if (_native_batch05() and Envoy8.skip(self,_active,"discard")) or (_native_batch04() and Gold4.skip(self,_active,"discard")):
					_advance_phase("end")
					continue
				if _native_batch04() and _hero_turn.get("b4_ice_skip",false):
					_hero_turn.erase("b4_ice_skip")
					_emit("phase_skipped",{"actor":_active,"phase":"discard","skill":Mobil4.ICE})
					_advance_phase("end")
					continue
				if _native_batch04() and _present(_active) and 1 in Omens4.stars(self, _active):
					_emit("phase_skipped", {"actor": _active, "phase": "discard", "skill": Omens4.XING})
					_advance_phase("end")
					continue
				if _present(_active) and _native_batch02_tactics() and MouPhases.skip_phase(self, "discard"):
					continue
				if _native_batch03() and (SPWard.discard_open(self, _active) or SPTempo.discard_open(self, _active) or SPGrant.discard_open(self, _active)):
					continue
				var player := _players[_active]
				if player.alive and _native_batch02():
					if _hero_turn.get("shensu_skip_discard", false):
						_emit("phase_skipped", {"actor": _active, "phase": "discard", "skill": "jie_shensu"})
						_advance_phase("end")
						continue
					if NativeHero.offer_shensu(self, _active, "discard"):
						continue
				if _native_hero_rules and player.alive and NativeHero.offer_discard(self, _active):
					continue
				if player.alive and _native_v5() and Cycle.discard_start(self, _active):
					continue
				if player.alive and _native_v4() and NativeTurn.offer_phase(self, _active, "discard"):
					continue
				if player.alive and WeiComplete.offer_phase(self, _active, "discard"):
					continue
				if player.alive and _native_batch05() and Dong11.discard_phase(self,_active):continue
				if player.alive and _native_batch05() and Bells10.discard_phase(self,_active):continue
				var limit := Rel.hand_limit(self, _active)
				if _native_hero_rules:
					limit = _native_hand_limit(_active, limit)
				if Wu.enabled(self):
					limit = WuTurn.limit(self, _active, limit)
					if player.alive and WuTurn.offer_limit(self, _active, limit + int(_practice.fish_bonus)):
						continue
				if _pcgz:
					limit += int(_practice.fish_bonus)
				if _variant == V.TREASURES:
					limit += int(player.get("cv_seal_bonus", 0))
				var exhausted: bool = _native_batch03() and not player.hand.any(func(id: int) -> bool:
					return (_native_sp_discard_allowed(_active, id) and not _native_sp_prior_limit_exempt(_active, id)
						and not SPChambers.heart_exempt(self, _active, id) and not SPLinks.exempt(self, _active, id)))
				if exhausted or not player.alive or player.hand.size() <= limit or (_hero_turn.has(Zhao.LIMIT_BATCH) and Zhao.limit_paid(self)) or (_native_v4() and _hero_turn.get("v4_limit_complete", false)):
					if _native_condition_hero_rules() and player.alive and player.hand.size()<=limit and not _hero_turn.get("v4_limit_complete",false):
						_announce_retained_cards(_active,limit)
					if _native_batch05() and Dong11.limit_done(self):continue
					if _native_batch05() and Fields18.discard_tail(self,_active):continue
					if _native_batch03() and SPWard.discard_tail(self, _active):
						continue
					if _native_batch02_tactics() and MouFlow.finish_limit(self, _active):
						continue
					if _native_batch03() and (SPCharge.finish_limit(self, _active) or SPSchemes.discard_tail(self, _active)):
						continue
					if _native_v4():
						_hero_turn.v4_limit_complete = true
						if player.alive and NativeTurn.after_discard(self, _active):
							continue
					if _native_v5() and player.alive and (Restrict.after_discard(self, _active) or Cycle.discard_end(self, _active)):
						continue
					if _native_batch02_tactics() and (Diplomacy.discard_end(self, _active) or Divine.discard_end(self, _active)):
						continue
					if _native_batch02_tactics() and player.alive and MouCrowd.discard_end(self, _active):
						continue
					if _native_v3() and player.alive and NativeBattle.after_discard(self, _active):
						continue
					if Wu.enabled(self) and player.alive and WuTurn.offer_guzheng(self, _active):
						continue
					if _native_batch04() and _present(_active) and (Rulers4.discard_done(self,_active) or Judges4.limit_done(self,_active) or Deck4.discard_end(self,_active) or Omens4.discard_end(self, _active)):
						continue
					if _native_batch05() and _present(_active) and (Min12.discard_end(self,_active) or Res5.discard_done(self,_active) or Drill6.discard_done(self,_active) or Conduct6.discard_done(self,_active)):continue
					_advance_phase("end")
				elif Qun.enabled(self) and QunPlay.offer_limit(self, _active, player.hand.size() - maxi(0, limit)):
					continue
				elif Shu.enabled(self) and _has_skill(_active, "shushen") and player.hand.size() - maxi(0, limit) > 1:
					# A normal multi-card discard is one loss for 淑慎.
					ShuFlow.start_limit(self, _active, player.hand.size() - maxi(0, limit))
				else:
					var options: Array[Dictionary] = []
					for id: int in player.hand:
						if _native_batch04() and (Fu4.ignore_limit(self,_active,id) or Supply4.exempt(self,_active,id) or Deck4.exempt(self,_active,id) or (_native_batch05() and (Mission8.exempt(self,_active,id) or Contest4.exempt(self,_active,id)))):continue
						if (not _native_hero_rules or not _hero_turn.luoshen_cards.has(id)) and (
								not _native_batch02_tactics() or not MouDisclose.uncounted(self, _active, id)):
							if not _native_batch03() or (_native_sp_discard_allowed(_active, id) and not SPChambers.heart_exempt(self, _active, id) and not SPLinks.exempt(self, _active, id)):
								options.append(_opt("discard", id))
					if _native_batch02_tactics() and player.has("b9_wu_names") and Zhao.names(self, _active) >= 4 and _has_skill(_active, Zhao.WU):
						Zhao.prepare_limit_options(self, player.hand.size() - maxi(0, limit), options)
						if Zhao.limit_paid(self):
							continue
					if _pcgz and int(player.pcgz_marks.gz_fish) > 0:
						options.append(_opt("pcgz_fish_keep", -1, _active, "gz_fish", "gz_fish"))
					if _pc_relics and int(player.gz_fish) > 0:
						options.append(_opt("gz_fish_keep", -1, _active, "", "gz_fish"))
					_open("discard", _active, options)
					if _native_114_phase_discard_rules():
						_choice.limit_remaining = player.hand.size() - maxi(0, limit)
			"end":
				if _native_batch04() and _present(_active):Slander4.end_phase(self,_active)
				if not _hero_turn.get("b33_extra_done", false):
					if not _native_sp_hidden_phases(_active):
						if _native_batch05() and _present(_active) and (Sima22.end_phase(self,_active) or Battle17.end_phase(self,_active) or Zhou13.end_phase(self,_active) or Frontier11.end_phase(self,_active) or Jewels9.end_phase(self,_active) or Appraise8.end_phase(self,_active) or Parley7.end_phase(self,_active) or Wild7.end_phase(self,_active) or Life5.end_phase(self,_active) or Res5.end_phase(self,_active) or Gifts5.end_phase(self,_active)):continue
						if _native_batch05() and _present(_active) and (Advisers5.end_phase(self,_active) or Fortune5.end_phase(self,_active) or Xue5.end_phase(self,_active) or House5.end_phase(self,_active) or Transforms5.end_phase(self, _active) or Court5.end_phase(self, _active) or Phases5.end_phase(self, _active)):
							continue
						if _native_batch03() and (SPVitals.offer_end(self, _active) or SPExchange.offer_end(self, _active) or SPStrike.offer_end(self, _active) or SPHand.offer_end(self, _active)
								or SPStock.offer_end(self, _active) or SPContest.offer_end(self, _active)
								or (_native_batch04() and (Merit4.end_phase(self,_active) or Records4.end_phase(self,_active) or Round4.end_phase(self,_active) or Decree4.end_phase(self,_active) or Mobil4.end_phase(self,_active) or Front4.end_phase(self,_active) or Rulers4.end_phase(self,_active) or Contest4.end_phase(self,_active) or Gate4.end_phase(self,_active) or War4.end_phase(self,_active) or Deck4.end_phase(self,_active) or Judges4.phase(self,_active,true) or Supply4.end_phase(self,_active) or Handplay4.end_phase(self,_active) or Court4.end_phase(self,_active) or Piles4.end_phase(self,_active) or Fu4.end_phase(self, _active) or Bureau4.qing(self, _active, false) or YJSeal.end_phase(self, _active) or Omens4.end_phase(self, _active) or SPFour.end_phase(self, _active) or YJHand.end_phase(self, _active)))
								or SPBlood.offer_end(self, _active) or SPTempo.offer_end(self, _active) or SPJudge.offer_end(self, _active) or SPTalisman.offer_dian(self, _active) or SPAccord.end_phase(self, _active)
								or SPRaid.end_phase(self, _active) or SPParcel.offer_end(self, _active) or SPMomentum.end_phase(self, _active) or SPSupply.offer_end(self, _active) or SPWard.offer_end(self, _active) or SPLegacy.offer_end(self, _active) or SPLinks.end_phase(self) or Dress.end_phase(self, _active)):
							continue
						if _native_batch02_tactics() and (MouPhases.at_end(self, _active) or MouBonds.at_end(self, _active) or Divine.at_end(self, _active) or Campaign.end_phase(self, _active) or Raiders.end_phase(self, _active) or Tempest.end_phase(self, _active)):
							continue
						if _native_batch02_tactics():
							DivineRage.at_end(self, _active)
							MouCrowd.at_end(self, _active)
							if MouCoop.at_end(self, _active) or MouElite.at_end(self, _active):
								continue
						if _native_batch02_sharing() and (Lusu.at_end(self, _active) or Chen.at_end(self, _active)):
							continue
						if _native_batch02_tactics() and (MouZhuge.at_end(self, _active) or Cao.at_end(self, _active)
								or MouStrategy.at_end(self, _active) or MouArmor.end_phase(self, _active) or MouRenQi.end_phase(self, _active)):
							continue
						if _native_batch02_bingshi() and WeiYan.at_end(self, _active):
							continue
						if _native_batch02_shi():
							Shi.end_phase(self, _active)
						if _native_batch02_advanced() and (ZhouFei.end_phase(self, _active) or Charge.offer_end(self, _active)):
							continue
						if _native_batch02_board() and SecondBoard.offer_jushou(self, _active):
							continue
						if _native_v5() and Ledger.end_phase(self, _active):
							continue
						if _native_v4() and (NativeTurn.offer_end(self, _active) or NativeCard.offer_end(self, _active)):
							continue
						if _native_hero_rules and _present(_active) and NativeHero.offer_end(self, _active):
							continue
						if _native_v3() and _present(_active) and NativeReaction.offer_benghuai(self, _active):
							continue
						if _pcgz and not _wei.get("skip_turn", false) and Practice.end(self, _active):
							continue
						if WeiRules.enabled(self) and WeiRules.end(self, _active):
							continue
						if _pc_relics and Rel.offer_ox(self):
							continue
						if _pc_shibei and Sb.complete_turn(self):
							continue
						if Wu.enabled(self) and not _wei.get("skip_turn", false):
							if (_present(_active) and WuPlay.offer_mouduan(self, _active)) or WuTurn.offer_fenji(self, _active):
								continue
						if Shu.enabled(self):
							if ShuFlow.offer_end(self, _active):
								continue
							Shu.clear_seals(self)
					if _native_batch04() and not _native_sp_hidden_phases(_active) and not _hero_turn.get("turned_skip",false) and Gift4.end_phase_tail(self,_active):continue
					if _native_v3() and NativeBattle.offer_turn_end(self, _active):
						continue
					if _native_v4():
						NativeCard.restore_set_aside(self)
						if NativeTurn.after_turn(self, _active):
							continue
					if _native_v5() and (Ledger.turn_end(self) or Cycle.turn_end(self, _active) or Avatar.boundary(self, _active, false)):
						continue
					if _native_batch02() and NativeTurn.offer_jie_fangquan(self, _active):
						continue
					if _native_batch02_shi() and Shi.at_turn_end(self):
						continue
					if _native_batch02_routes() and (Tian.turn_end(self) or Huang.phase_tail(self)):
						continue
					if _native_batch02_tactics() and (Zhou.phase_end(self) or Zhong.at_turn_end(self, _active)
							or Deng.at_turn_end(self, _active) or Zhao.turn_end(self, _active) or ChenQun.end_turn(self)
							or HeQi.end_turn(self) or MouGovern.turn_end(self, _active) or MouDeck.at_turn_end(self, _active)):
						continue
					if _native_batch02_tactics() and MouPhases.outside_play(self, _active):
						continue
				if _native_batch02_tactics():
					if not _hero_turn.get("b45_jing_tail", false) and _v5_state.has(ShanLi.MARK):
						_hero_turn.b45_jing_tail = true
						ShanLi.turn_end(self, _active)
						continue
					if Diplomacy.turn_end(self, _active) or Tempest.at_turn_end(self, _active):
						continue
					if not _hero_turn.get("b43_tail_done", false):
						_hero_turn.b43_tail_done = true
						Raiders.turn_tail(self, _active)
						continue
				if _native_batch05():
					if Plans17.turn_end(self,_active):continue
					Zhou13.turn_end(self);Front12.clear_marks(self,_active)
				if _native_batch05():Sima22.turn_end(self)
				if _native_batch04():Stupa4.turn_end(self)
				if _native_batch04() and Design4.turn_end(self,_active):continue
				if _native_batch04() and Records4.turn_end(self):continue
				if _native_batch04() and Round4.turn_end(self):continue
				if _native_batch05() and (Life5.end_turn(self,_active) or Ren5.end_turn(self,_active) or Conduct6.turn_end(self,_active)):continue
				if _native_batch04() and Letter4.turn_end(self):continue
				if _native_batch04() and Gate4.turn_end(self,_active):continue
				if _native_batch03() and (SPHand.end_tail(self, _active) or SPBlood.turn_end(self, _active) or SPJudge.turn_end(self) or SPWard.end_tail(self) or SPLegacy.end_tail(self) or SPTargets.end_tail(self) or SPRecon.end_tail(self, _active) or SPPosts.end_tail(self, _active) or SPGrant.end_tail(self, _active) or SPKin.end_tail(self, _active) or SPSchemes.end_tail(self, _active) or SPSupply.end_tail(self)):
					continue
				if _native_batch03():
					Att.return_parked(self)
					if Court.turn_end(self, _active):
						continue
				if _native_batch03() and not _hero_turn.get("b85_salvaged", false):
					_hero_turn.b85_salvaged = true
					AE.salvage(self, true)
				if _pc_wine:
					_players[_active].wine_ready = false
				if _native_batch04():Gold4.turn_end(self,_active)
				var extra := _pc_shibei and bool(_sb.extra_next) and _present(_active)
				var origin := _active
				var next := _active if extra else (Mid.next_human(self, _active) if _variant in MA.RULESETS else _next_normal_turn(_active))
				if Shu.enabled(self):
					var order := ShuFlow.next_turn(self)
					origin = int(order.from)
					next = int(order.next)
					extra = bool(order.extra)
				if _native_v4():
					var order: Dictionary = _hero_turn.get("b3_round_order", {})
					if order.is_empty():
						if _native_batch02_shi():
							order = Shi.take_extra(self, origin)
						if order.is_empty() and _native_batch02_sharing():
							order = Chen.take_extra(self, origin)
						if order.is_empty() and _native_batch02_tactics():
							order = DivineAwake.take_extra(self, origin)
						if order.is_empty() and _native_batch02_tactics():
							order = Tempest.take_extra(self, origin)
						if order.is_empty() and _native_batch04():
							order=Round4.take_extra(self,origin)
						if order.is_empty():
							order = NativeTurn.take_turn(self, origin, next)
						if _native_batch02_advanced() and int(order.next) == _lord and not order.extra:
							_hero_turn.b3_round_order = order
					next = int(order.next)
					extra = bool(order.extra)
				if _turn >= MAX_TURNS or next < 0:
					_finish("draw")
				else:
					var wrapped := _pc_guozhan and not extra and (posmod(next - _gz_start_seat, _seat_count)
						<= posmod(origin - _gz_start_seat, _seat_count))
					var camp_wrap := (_variant in [V.HULAO, A.MYTH] or _variant in MA.RULESETS or E.is_yuanshou(_variant)) and next <= _active
					var next_round := (next == _lord or wrapped or camp_wrap) and (not _native_v4() or not extra)
					if _native_batch02_advanced():
						if next_round and _native_batch04() and Round4.round_end(self):continue
						if next_round and ZhouFei.round_end(self):
							continue
						if next_round:
							ZhouFei.next_round(self)
						for seat: int in _hero_turn.get("b3_offturn_wine", []):
							_players[seat].wine_ready = false
					if _native_batch02_tactics():
						MouCoop.turn_tail(self, _active)
						MouStrike.turn_tail(self, _active)
						Huan.expire(self)
						if _native_batch05():Cao15.expire(self,_active)
						MouWei.expire(self, _active)
						Tempest.turn_tail(self, _active)
					if _native_batch03():
						SPPosts.remember_end(self, _active)
						SPTrial.end_tail(self, _active)
					if _native_batch04():Strat4.turn_end(self)
					if _native_batch04():Mission4.turn_end(self,_active)
					if _native_batch04():War4.turn_end(self,_active)
					if _native_batch04() and extra and _players[next].get("b4_ping_pending",false):
						_players[next].erase("b4_ping_pending")
						_players[next].b4_ping_debt=_turn+1
					_active = next
					_turn += 1
					if next_round:
						_round += 1
					_phase = "prepare"
			_:
				return


func _latest_pending_judgment() -> Dictionary:
	if _pc_delayed:
		var zone: Array = _players[_active].judgment
		for i in range(zone.size() - 1, -1, -1):
			var entry: Dictionary = zone[i]
			if int(entry.get("after_turn", -1)) < _turn:
				return entry
	return {}


func _enter_play_or_discard() -> void:
	if _native_batch02_tactics() and _phase == "draw" and not MouPhases.planned(self, "draw"):
		HeQi.draw_phase(self, _active)
		if not _hero_turn.get("b36_did_skip_draw", false) and Divine.draw_exit(self, _active):
			return
	if _native_batch02_tactics() and MouPhases.planned(self, "play"):
		_advance_phase("play")
	elif _skip_play:
		_emit("phase_skipped", {"actor": _active, "phase": "play", "card": "lebu"})
		_advance_phase("discard")
	elif _native_batch02_shi() and _hero_turn.get("b4_tan_skip_play", false):
		_emit("phase_skipped", {"actor": _active, "phase": "play", "skill": "shi_tanfeng"})
		_advance_phase("discard")
	else:
		_advance_phase("play")


func _play_options(actor: int, bluff_id := -1, bluff_skill := "", pile_id := -1, granted_hand := false,
		forced_effect := "", forced_form := "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var p := _players[actor]
	var single := pile_id if pile_id >= 0 else bluff_id
	var suit_rules := _native_may_have_suit_exemption(actor)
	for id: int in ([single] if single >= 0 else _native_shared_cards(actor, _owned_cards(actor))):
		var lender := _native_use_origin(actor, id)
		var real_hand: bool = p.hand.has(id) or lender != actor
		var quota_free := suit_rules and _native_suit_exemption(actor, [id], real_hand)
		var start_idx := result.size()
		var trick_sha := _native_batch02_tactics() and DivineRage.converts(self, actor, id) and bluff_id < 0
		if (_advanced or _native_batch03()) and not AE.payable(self, actor, id):
			continue
		var card := _cards[id]
		if ((_variant == A.SIEGE and p.get("ae_foundry", false) and p.hand.has(id))
				or (_native_batch03() and _has_skill(actor, Foundry.QU) and lender == actor and id in Ledger.he(self, actor))):
			if C.definition(card.type).kind in _equip_slots() and (_variant == A.SIEGE or _native_sp_discard_allowed(actor, id)):
				result.append(_opt("recast", id, -1, card.type, Foundry.QU if _native_batch03() else "quchong"))
		var variants: Array = []
		if pile_id >= 0:
			var printed := String(card.type) if forced_effect.is_empty() else forced_effect
			if printed not in ["shan", "wuxie", "gz_wuxie"]:
				variants.append([printed, forced_form])
		else:
			if _pc_yongjian:
				Yongjian.append_gift(self, result, actor, id)
			if (lender != actor or _is_hand_material(actor, id)) and String(card.type) not in ["shan", "wuxie", "gz_wuxie"]:
				variants.append(["sha" if _is_fierce_peach(id) else card.type, ""])
			if _native_batch03() and SPKin.form(self, actor, id, "sha"):
				variants.append(["sha", SPKin.FANG])
			if _native_batch05() and Frontier11.is_wine(self,actor,id):variants.append(["jiu",Frontier11.QI])
			if _native_batch05() and Wen9.gear(self,actor,id):variants.append(["jiu",Wen9.CHONG])
			var attack_skill := _convert(actor, id, "sha")
			if not attack_skill.is_empty() and (card.type != "sha" or card.has("nature") or attack_skill == MouCoop.LD):
				variants.append(["sha", attack_skill])
				if attack_skill == MouCoop.LD and MouCoop.upgraded(self, actor) and _pc_elemental_sha:
					variants.append_array([["sha", MouCoop.LD_FIRE], ["sha", MouCoop.LD_THUNDER]])
			if attack_skill == MouPhases.LIAO and _pc_elemental_sha:
				variants.append_array([["sha", MouPhases.LIAO_FIRE], ["sha", MouPhases.LIAO_THUNDER]])
			if _native_batch02_tactics():
				for basic: String in ["tao", "jiu"]:
					if MouCoop.allows_form(self, actor, id, basic):
						variants.append([basic, MouCoop.LD])
			if (_native_batch02_shi() and _has_skill(actor, "shi_ganjue") and not NativeTurn.play_once_used(self, "shi_ganjue", true)
					and _equip_slots().any(func(slot: String) -> bool: return int(p[slot]) == id)):
				variants.append(["sha", "shi_ganjue"])
			var remove_skill := _convert(actor, id, "guohe")
			if not remove_skill.is_empty() and (card.type != "guohe" or not (lender != actor or _is_hand_material(actor, id))):
				variants.append(["guohe", remove_skill])
			if _pc_skills and _has_skill(actor, "guose") and card.suit == "diamond" and (
					card.type != "lebu" or not _is_hand_material(actor, id)):
				variants.append(["lebu", "guose"])
			if _native_v3():
				NativeBattle.append_conversion(self, variants, actor, id)
				var wine_skill := NativeReaction.wine_form(self, actor, id)
				if not wine_skill.is_empty() and card.type != "jiu":
					variants.append(["jiu", wine_skill])
			if _native_hero_rules:
				if card.suit == "diamond" and _has_skill(actor, "jie_guose") and not _hero_turn.used.has("jie_guose"):
					variants.append(["lebu", "jie_guose"])
				if (_native_batch02_tactics() and bluff_id < 0 and not granted_hand and lender == actor
						and Wu.suit(self, actor, id) == "diamond" and MouDaqiao.ready(self, actor)):
					variants.append(["lebu", MouDaqiao.GUO])
				if (_has_skill(actor, "duanliang") or _has_skill(actor, "jie_duanliang")) and not C.is_red(card.suit) and (
						C.definition(card.type).kind == "basic" or C.definition(card.type).kind in _equip_slots()) and (
						card.type != "bingliang" or not _is_hand_material(actor, id)):
					variants.append(["bingliang", "jie_duanliang" if _has_skill(actor, "jie_duanliang") else "duanliang"])
				if C.is_red(card.suit) and (card.type != "huogong" or not _is_hand_material(actor, id)):
					if _has_skill(actor, "jie_huoji"):
						variants.append(["huogong", "jie_huoji"])
					elif _is_hand_material(actor, id) and _has_skill(actor, "huoji"):
						variants.append(["huogong", "huoji"])
				if (_native_batch02_tactics() and p.hand.has(id) and card.type != "tiesuo"
						and Wu.suit(self, actor, id) == "club" and _has_skill(actor, MouShu.LIAN)):
					variants.append(["tiesuo", MouShu.LIAN])
				if real_hand and card.suit == "club" and card.type != "tiesuo":
					for chain_skill: String in ["lianhuan", "jie_lianhuan"]:
						if _has_skill(actor, chain_skill):
							variants.append(["tiesuo", chain_skill])
			if _pcgz:
				if _has_skill(actor, "duanliang") and not _practice.duanliang_locked and not C.is_red(card.suit) and (
						C.definition(card.type).kind == "basic" or C.definition(card.type).kind in _equip_slots()):
					variants.append(["bingliang", "duanliang"])
				var color := "red" if C.is_red(card.suit) else "black"
				if _is_hand_material(actor, id) and card.type != "juedou" and _practice.has("shuangxiong_color") and color != _practice.shuangxiong_color:
					variants.append(["juedou", "shuangxiong"])
			if Shu.enabled(self):
				Shu.append_conversion(self, variants, actor, id)
			if Wu.enabled(self):
				Wu.append_conversion(self, variants, actor, id)
			if bluff_id >= 0:
				variants.clear()
				for type: String in Bluff.FORMS:
					variants.append([type, bluff_skill])
		if _native_batch03() and pile_id < 0 and bluff_id < 0:
			Hanhua.forms(self, actor, id, variants)
			if _native_batch05():Hand16.variants(self,actor,id,variants)
			if _native_batch04():Design4.single_play(self,actor,id,variants)
			SPView.single_play(self, actor, id, variants)
			Morph.variants(self, actor, id, variants)
		if pile_id < 0 and _native_batch02_tactics() and Dragon.form(self, actor, id) == "tao" and card.type != "tao":
			variants.append(["tao", Dragon.Dragon])
		var fury := Campaign.form(self, actor, id) if _native_batch02_tactics() else ""
		if not fury.is_empty():
			trick_sha = false
			variants = [["sha", fury]]
		elif _native_batch02_tactics() and Divine.wushen(self, actor, id):
			trick_sha = false
			variants = [["sha", Divine.SHEN]]
		elif _native_batch02_tactics() and MouLiuBei.bound(self, actor, id):
			trick_sha = false
			variants = [["sha", MouLiuBei.ZHANG]]
		elif trick_sha:
			variants = [[card.type, ""]]
		if _native_batch03() and SPPhase.xue_marked(self, actor, id):
			trick_sha = false
			variants = [["sha", SPPhase.XUE]]
		if _native_batch04():
			var locked_form:=Contest4.forced(self,actor,id)
			if not locked_form.is_empty():
				trick_sha=false
				variants=[["sha",locked_form]]
		if _native_batch05() and Mission8.is_wine(self,actor,id):
			trick_sha=false
			variants=[["jiu",Mission8.XIANG]]
		if not _native_material_allowed(actor, id):
			# Non-use payments are validated independently from hand-card forms.
			# Recast is not using or playing a card.
			for variant: Array in variants:
				if variant[0] == "tiesuo" and p.hand.has(id):
					result.append(_opt("recast", id, -1, "tiesuo", variant[1]))
			continue
		for variant: Array in variants:
			var effect: String = variant[0]
			var skill: String = variant[1]
			var variant_start := result.size()
			match effect:
				"sha":
					var weapon := _equipment(actor, "weapon") if int(p.weapon) != id else ""
					var spend_mount: bool = _pc_military and (int(p.offensive_mount) == id
						or (_pc_relics and int(p.combined_mount) == id))
					var quota := pile_id < 0 and _sha_used >= _standard_sha_limit(actor, weapon) and not _native_unlimited_sha(actor) and weapon not in ["zhuge", MA.CROSSBOW] and not (Cycle.exempt(self, actor, id, skill) or (_native_batch02_shi() and skill == "shi_ganjue") or _native_shi_free_count(actor) or quota_free or skill == Campaign.THUNDER or _native_sp_material_sha_free(actor, id, skill) or (_native_batch04() and Deck4.prior_multiple(self,actor,id,skill)))
					if _native_sha_forbidden(actor) or (quota and not _native_v5()):
						continue
					if _pc_military:
						Gear.play_sha_options(self, result, actor, id, skill, weapon, spend_mount, quota, granted_hand)
					else:
						for other in _players:
							if _sha_in_range(actor, int(other.id), weapon):
								result.append(_sha_option("use", id, int(other.id), skill, actor))
				"juedou", "guohe":
					for other in _players:
						if (_present(int(other.id)) and int(other.id) != actor and (effect != "guohe" or (
								not _zone_choices(int(other.id), true, actor).is_empty() if _native_v4() else _can_dismantle(other)))
								and (not _native_hero_rules or not NativeHero.blocks_target(self, int(other.id), effect))):
							result.append(_opt("use", id, int(other.id), effect, skill))
				"shunshou":
					for other in _players:
						var seat := int(other.id)
						# ShunShouQianYang.lua:78–85,112–122. Seat
						# distance, not the selected weapon's range.
						if (_present(seat) and seat != actor and _can_dismantle(other)
								and (not _native_hero_rules or not NativeHero.blocks_target(self, seat, effect))
								and (granted_hand or (_native_batch04() and Round4.hunt_range(self,actor,seat)) or _has_qicai(actor) or _native_sp_unrestricted(actor, seat, effect) or NativeCard.first_unlimited_distance(self, actor) or Restrict.long_trick(self, actor, seat) or _native_card_range_exempt(actor, id, skill)
									or (_native_batch02_tactics() and (MouMartial.range_exempt(self, actor, seat, effect) or DivineCourt.unlimited(self, actor, seat))) or _distance(actor, seat) <= 1)):
							result.append(_opt("use", id, seat, effect))
				"jiedao":
					for holder in _players:
						var seat := int(holder.id)
						if not _present(seat) or seat == actor or int(holder.weapon) < 0:
							continue
						var weapon := _equipment(seat, "weapon")
						# JieDaoShaRen.lua:61–162,164–185. Commit the pair at
						# once; the holder's hand never determines eligibility.
						for other in _players:
							var victim := int(other.id)
							if _sha_in_range(seat, victim, weapon):
								var pair := _opt("use", id, seat, effect)
								pair.collateral_victim = victim
								pair.id += ":%d" % victim
								result.append(pair)
				Sup.T.FLOOD:
					if _one!=null and _present(1-actor):result.append(_opt("use",id,1-actor,effect,skill))
				"huogong":
					# HuoGong.lua:54–59. The player using their last
					# hand card cannot target themselves (it is resolving).
					for other in _players:
						var seat := int(other.id)
						if _present(seat) and other.hand.size() > (1 if seat == actor and (not _pc_military or p.hand.has(id)) else 0):
							result.append(_opt("use", id, seat, effect, skill))
				"tiesuo":
					result.append_array(_chain_options(actor, id, skill))
				"lebu", "bingliang", "shandian":
					for other in _players:
						if _can_place_judgment(actor, other, effect, (not _native_hero_rules and skill == "duanliang") or granted_hand or _native_card_range_exempt(actor, id, skill)):
							result.append(_opt("use", id, int(other.id), effect, skill))
				"jiu", MA.LAUREL_WINE:
					if _pc_wine and (pile_id >= 0 or not _wine_used or (_native_batch04() and Round4.first_hunt(self,actor,actor)) or (_native_batch04() and Deck4.prior_multiple(self,actor,id,skill)) or _native_sp_unrestricted(actor, actor, effect) or _native_shi_free_count(actor) or quota_free
							or (_native_batch02_tactics() and Zhao.unlimited(self, actor))):
						result.append(_opt("use", id, actor, effect, skill))
				MA.RABBIT:
					if _variant in MA.RULESETS:
						Mid.append_rabbit(self, result, actor, id)
				MA.SWAP_SKILL, MA.DROP_SKILL:
					if _variant == MA.SKILL_RULESET:
						HS.append_options(self, result, actor, id, effect)
				"tao":
					if int(p.hp) < int(p.max_hp):
						result.append(_opt("use", id, actor, effect, skill))
				"wuzhong", "zhuge", "qinggang", "bagua":
					if not _advanced or effect == "wuzhong" or AE.allow_equip(self, actor, C.definition(effect).kind):
						result.append(_opt("use", id, actor, effect, skill if _native_batch03() and skill == Hanhua.MIAO else ""))
				"nanman", "wanjian", "wugu", "taoyuan":
					# A declared use has no single selected target. The source
					# seat is a confirmation sentinel for the existing hand UI.
					result.append(_opt("use", id, actor, effect))
				_:
					if _variant == L.RULESET and effect == L.RIDDLE:
						result.append(_opt("use", id, actor, effect))
						result.append(_opt("recast", id, -1, effect))
						continue
					if _variant in E.RULESETS and EC.append_choices(self, result, actor, id, effect):
						continue
					if _pc_yongjian and Y.CARDS.has(effect):
						Yongjian.append_options(self, result, actor, id, effect)
					elif _supports_special_card(effect) and C.Special.CARDS.has(effect):
						Sp.append_options(self, result, actor, id, effect)
					elif _pc_guozhan and Gz.CARDS.has(effect):
						Country.append_options(self, result, actor, id, effect, skill)
					elif _pc_shibei and Shibei.CARDS.has(effect):
						Sb.append_options(self, result, actor, id, effect)
					elif _pc_factions and Factions.CARDS.has(effect):
						Fac.append_options(self, result, actor, id, effect)
					elif (_variant == B.RULESET or _pc_junwei) and effect == B.WENHE:
						BC.append_options(self, result, actor, id, effect)
					elif not _variant.is_empty() and effect in V.TRICKS:
						CV.add_trick_options(self, result, actor, id, effect)
					elif _pc_military:
						var slot: String = C.definition(effect).get("kind", "")
						if (slot in _equip_slots() and not Rel.mount_blocked(self, actor, slot)
								and (not _advanced or AE.allow_equip(self, actor, slot))):
							result.append(_opt("use", id, actor, effect))
			if _native_batch04():Design4.tag_options(result,variant_start,skill)
			if _native_batch03() and Morph.is_tao(skill):
				Morph.tag_tao_options(result, variant_start, skill)
		if trick_sha:
			DivineRage.rewrite_uses(self, actor, id, result, start_idx, pile_id >= 0 or quota_free)
		if lender != actor:
			for i in range(result.size() - 1, start_idx - 1, -1):
				if result[i].action == "use":
					result[i].borrowed_from = lender
				else:
					result.remove_at(i)
	if pile_id >= 0:
		return result.filter(func(op: Dictionary) -> bool:
			return op.action == "use" and _native_play_allowed(actor, op) and not NativeCard.no_more_uses(self, actor))
	if bluff_id >= 0:
		var declarations: Array[Dictionary] = []
		for op: Dictionary in result:
			if op.action != "use" or not _native_play_allowed(actor, op):
				continue
			op.skill = bluff_skill
			if op.effective == "sha":
				for n: String in ["", "fire", "thunder"]:
					var elemental := op.duplicate(true)
					elemental.nature = n
					elemental.id += ":" + n
					declarations.append(elemental)
			else:
				declarations.append(op)
		return declarations
	if _pc_military:
		var spear_limit: int = _standard_sha_limit(actor, "zhangba") if _native_v4() else (
			(_practice.extra_sha + 1 if _pcgz else 1) + int(Wu.tianyi(self, actor)) + Pindian.extra_sha(self, actor))
		var pair_exempt := _native_may_have_suit_exemption(actor) and Gear.suit_pair_available(self, actor)
		if not _native_sha_forbidden(actor) and (_sha_used < spear_limit or _native_unlimited_sha(actor) or _native_shi_free_count(actor) or pair_exempt or _native_sha_over_quota(actor, int(_hero_turn.get("v5_xiongluan", -1)))
				or (_native_106_skill_cast_rules() and Frontier11.spear_quota_target(self, actor))
				or (_native_batch04() and Contest4.marked(self,actor,int(p.get("yj4_xian_peer",-1))))
				or (_native_batch02_tactics() and MouMartial.extra_sha(self, actor, int(p.get("b26_ws_target", -1))))):
			if not _native_hero_rules or _native_hero_revision == HeroBatch.REVISION_V1 or _players.any(
					func(other: Dictionary) -> bool: return _sha_in_range(actor, int(other.id), "zhangba", false, false, _native_sha_range_exempt(actor, -1, "zhangba")) and (_sha_used < spear_limit or _native_unlimited_sha(actor) or _native_shi_free_count(actor) or pair_exempt or _native_sha_over_quota(actor, int(other.id)))):
				Gear.append_spear(self, result, actor)
			if _variant == A.ARSENAL or _native_batch03():
				AE.append_xuan(self, actor, result, false)
		if not _ox_used and _equipment(actor, "treasure") == "muniu":
			for id: int in p.hand:
				result.append(_opt("store", id, actor, "muniu"))
	if _pc_shibei:
		Sb.append_lianheng(self, result, actor)
	if _pc_relics:
		Rel.append_play(self, result, actor)
	if _variant in MA.RULESETS:
		Mid.append_possession(self, result, actor)
	if _pc_junwei:
		result = result.filter(func(op: Dictionary) -> bool:
			var slot: String = C.definition(op.effective).get("kind", "")
			return op.action != "use" or not _equip_slots().has(slot) or AE.allow_equip(self, actor, slot))
		JW.append_play(self, result, actor)
	if _pcgz:
		Practice.append_play(self, result, actor)
	if WeiRules.enabled(self):
		WeiRules.append_play(self, result, actor)
	if WeiComplete.enabled(self):
		WeiComplete.append_play(self, result, actor)
	if Shu.enabled(self):
		ShuFlow.append_play(self, result, actor)
	if Wu.enabled(self):
		Wu.append_play(self, result, actor)
		WuPlay.append_play(self, result, actor)
	if Qun.enabled(self):
		QunPlay.append_play(self, actor, result)
		result = result.filter(func(op: Dictionary) -> bool: return QunPlay.allowed_play(self, actor, op))
	if _native_hero_rules:
		NativeHero.append_play(self, actor, result)
		Lords.append_play(self, result, actor)
		if _native_v3():
			Pindian.append_play(self, actor, result)
			NativeBattle.append_play(self, actor, result)
			NativeReaction.append_play(self, actor, result)
			if _native_v4():
				NativeTurn.append_play(self, actor, result)
				NativeCard.append_play(self, actor, result)
	if _native_v5():
		Restrict.append_play(self, actor, result)
		Ledger.append_play(self, actor, result)
		Cycle.append_play(self, actor, result)
	if _native_batch02():
		Second.append_play(self, actor, result)
	if _native_batch02_advanced():
		Charge.append_play(self, actor, result)
	if _native_batch02_shi():
		ShiAttack.append_play(self, actor, result)
		Shi.append_play(self, actor, result)
	if _native_batch02_bingshi():
		Yu.append_play(self, actor, result)
		Yang.append_play(self, actor, result)
		Lu.append_play(self, actor, result)
	if _native_batch02_routes():
		Tian.append_play(self, actor, result)
	if _native_batch02_sharing():
		Lusu.append_play(self, actor, result)
		Sun.append_play(self, actor, result)
		Xin.append_play(self, actor, result)
	if _native_batch02_tactics():
		Huan.append_play(self, actor, result)
		Deng.append_play(self, actor, result)
		Zhong.append_play(self, actor, result)
		SunChen.append_play(self, actor, result)
		Qiao.append_play(self, actor, result)
		MouStrategy.append_play(self, actor, result)
		MouShu.append_play(self, actor, result)
		MouWei.append_play(self, actor, result)
		MouArcher.append_play(self, actor, result)
		MouArmor.append_play(self, actor, result)
		MouDisclose.append_play(self, actor, result)
		MouGovern.append_play(self, actor, result)
		MouRenQi.append_play(self, actor, result)
		MouDaobing.append_play(self, actor, result)
		MouDaqiao.append_play(self, actor, result)
		MouLiuBei.append_play(self, actor, result)
		MouYangWei.append_play(self, actor, result)
		MouXunYu.append_play(self, actor, result)
		MouZhuge.append_play(self, actor, result)
		MouJiang.append_play(self, actor, result)
		MouCrowd.append_play(self, actor, result)
		MouMartial.append_play(self, actor, result)
		MouCoop.append_play(self, actor, result)
		MouBonds.append_play(self, actor, result)
		Divine.append_play(self, actor, result)
		DivineRage.append_play(self, actor, result)
		Dragon.append_play(self, actor, result)
		DivineAwake.append_play(self, actor, result)
		DivineCourt.append_play(self, actor, result)
		Diplomacy.append_play(self, actor, result)
		Campaign.append_play(self, actor, result)
		Raiders.append_play(self, actor, result)
		Tempest.append_play(self, actor, result)
		ShanLi.append_play(self, actor, result)
		Wind.append_play(self, actor, result)
		Book.append_play(self, actor, result)
		Majun.append_play(self, actor, result)
		MouElite.append_play(self, actor, result)
		MouMarks.append_play(self, actor, result)
		MouGan.append_play(self, actor, result)
		HeQi.append_play(self, actor, result)
		Zhao.append_play(self, actor, result)
	if _native_batch03():
		ShanJia.append_play(self, actor, result)
		SPStrike.append_play(self, actor, result)
		SPExchange.append_play(self, actor, result)
		SPContest.append_play(self, actor, result)
		SPHand.append_play(self, actor, result)
		SPBlood.append_play(self, actor, result)
		SPTempo.append_play(self, actor, result)
		SPJudge.append_play(self, actor, result)
		SPRaid.append_play(self, actor, result)
		SPParcel.append_play(self, actor, result)
		SPMomentum.append_play(self, actor, result)
		if _native_batch04():
			Letter4.append_play(self,actor,result)
			Testimony4.append_play(self,actor,result)
			Book4.append_play(self,actor,result)
			Slander4.options(self,actor,result)
			Commission4.append_play(self,actor,result)
			Seal4.append_play(self,actor,result)
			Stupa4.append_play(self,actor,result)
			Merit4.append_play(self,actor,result)
			if _native_batch05():
				Pact5.append_play(self, actor, result)
				Transforms5.append_play(self, actor, result)
				Ordinance5.append_play(self, actor, result)
				Advisers5.append_play(self, actor, result)
				Life5.append_play(self, actor, result)
				Res5.append_play(self,actor,result)
				Command6.append_play(self,actor,result)
				Vanguard7.append_play(self,actor,result)
				Envoy8.append_play(self,actor,result)
				Appraise8.append_play(self,actor,result)
				Mission8.append_play(self,actor,result)
				Star10.append_play(self,actor,result)
				Post9.append_play(self,actor,result)
				Fields18.append_play(self,actor,result)
				Battle17.append_play(self,actor,result)
				Plans17.append_play(self,actor,result)
				Hand16.append_play(self,actor,result)
				Cao15.append_play(self,actor,result)
				Jewels9.append_play(self,actor,result)
				Wen9.append_play(self,actor,result)
				Fa11.append_play(self,actor,result)
				Frontier11.append_play(self,actor,result)
				Martial13.append_play(self,actor,result)
				Front12.append_play(self,actor,result)
				Min12.append_play(self,actor,result)
				Regent9.append_play(self,actor,result)
				Conduct6.append_play(self,actor,result)
				Ren5.append_play(self,actor,result)
				Gifts5.append_play(self,actor,result)
				Court5.append_play(self, actor, result)
				Strings5.append_play(self,actor,result)
				House5.append_play(self,actor,result)
				Phases5.append_play(self, actor, result)
			Gold4.append_play(self,actor,result)
			Orders4.append_play(self,actor,result)
			if _one!=null:DSkills.append_play(self,actor,result)
			if _native_batch05():Sima22.append_play(self,actor,result)
			if _native_batch05():Council19.append_play(self,actor,result)
			Design4.append_play(self,actor,result)
			Records4.append_play(self,actor,result)
			Round4.append_play(self,actor,result)
			Mobil4.append_play(self,actor,result)
			FieldCards4.append_play(self,actor,result)
			Front4.append_play(self,actor,result)
			Classics4.append_play(self,actor,result)
			Rulers4.append_play(self,actor,result)
			Contest4.append_play(self,actor,result)
			Gift4.append_play(self,actor,result)
			Challenge4.append_play(self,actor,result)
			Strat4.append_play(self,actor,result)
			Mission4.append_play(self,actor,result)
			War4.append_play(self,actor,result)
			Deck4.append_play(self,actor,result)
			Counsel4.append_play(self,actor,result)
			Sha4.append_play(self,actor,result)
			Supply4.append_play(self,actor,result)
			Handplay4.append_play(self,actor,result)
			Court4.append_play(self,actor,result)
			Debate4.append_play(self,actor,result)
			Piles4.append_play(self, actor, result)
			Fu4.append_play(self, actor, result)
			Bureau4.append_play(self, actor, result)
			YJSeal.append_play(self, actor, result)
			YJField.append_play(self, actor, result)
			YJHand.append_play(self, actor, result)
			Omens4.append_play(self, actor, result)
			SPFour.append_play(self, actor, result)
		SPTactics.append_play(self, actor, result)
		SPSupply.append_play(self, actor, result)
		SPLegacy.append_play(self, actor, result)
		SPField.append_play(self, actor, result)
		SPChambers.append_play(self, actor, result)
		SPLinks.append_play(self, actor, result)
		SPEdict.append_play(self, actor, result)
		SPPosts.append_play(self, actor, result)
		SPPhase.append_play(self, actor, result)
		SPView.append_play(self, actor, result)
		Att.append_play(self, actor, result)
		Morph.append_play(self, actor, result)
		SPGrant.append_play(self, actor, result)
		SPKin.append_play(self, actor, result)
		SPCharge.append_play(self, actor, result)
		SPSchemes.append_play(self, actor, result)
		Dress.append_play(self, actor, result)
		Hanhua.append_play(self, actor, result)
		Pang.append_play(self, actor, result)
	if _native_v5():
		Bluff.append_play(self, result, actor)
		result = result.filter(func(op: Dictionary) -> bool: return _native_play_allowed(actor, op))
	if NativeCard.no_more_uses(self, actor):
		result = result.filter(func(op: Dictionary) -> bool: return op.action not in ["use", "spear", Lords.REQUEST])
	if _native_batch02_tactics():
		MouArcher.normalize_options(self, actor, result)
	result.append(_opt("end"))
	return result


func _native_play_allowed(actor: int, op: Dictionary) -> bool:
	if _native_batch05() and (op.action in ["use","spear"] or Dragon.pair(op)) and (not Van18.allowed(self,actor,int(op.get("card",-1))) or op.get("materials",[]).any(func(id:int)->bool:return not Van18.allowed(self,actor,id))):return false
	if _native_batch05() and (op.action in ["use","spear"] or Dragon.pair(op)) and not Cao15.permitted(self,actor,op):return false
	if _native_batch05() and not Fa11.allows(self,actor,op):return false
	if _native_batch05() and (op.action in ["use","spear"] or Dragon.pair(op)) and not Turns14.permits(self,actor,op):return false
	if _native_batch05() and (op.action in ["use","spear"] or Dragon.pair(op)) and not Mission8.legal_form(self,actor,op,String(op.effective)):return false
	if _native_batch05() and op.action in ["use","spear"] and (not Wild7.allowed(self,actor,int(op.get("card",-1))) or op.get("materials",[]).any(func(id:int)->bool:return not Wild7.allowed(self,actor,id))):return false
	if _native_batch04() and op.action=="use" and Book4.literal(self,actor,op):return false
	if _native_batch05() and op.action=="use" and Council19.barred(self,actor,String(op.effective)):return false
	if _native_batch04() and not Design4.permits(self,actor,op):return false
	if _native_batch04() and (op.action in ["use","spear",Lords.REQUEST] or Dragon.pair(op)) and not Rulers4.permits(self,actor,op):return false
	if _native_batch03() and (op.action in ["use", "spear", Lords.REQUEST] or Dragon.pair(op)):
		if not SPPhase.can_use(self, actor) or not SPPhase.opt_allowed(self, actor, op) or not JiTrio.option_allowed(self, actor, op):
			return false
	if op.action != "use":
		return true
	var effect := String(op.effective)
	if _native_batch04() and not Contest4.allows(self,actor,op,effect):return false
	if _native_batch02_tactics() and not MouCrowd.play_allowed(self, actor, effect):
		return false
	if effect == "tao" and not _native_peach_usable(actor):
		return false
	var id := int(op.card)
	if _native_batch02_tactics() and not MouMartial.material_form_allowed(self, actor, id, effect):
		return false
	var slot: String = C.definition(effect).get("kind", "")
	if slot in _equip_slots() and _native_area_closed(actor, slot):
		return false
	var black := id >= 0 and not C.is_red(Wu.suit(self, actor, id)) and not (_native_batch05() and effect=="sha" and Pursuit8.first_material_sha(self,actor,op.get("materials",[id])))
	if _native_batch05() and op.get("j17_hun",false):black=Battle17.black(self,actor,op.materials) and not Pursuit8.first_material_sha(self,actor,op.materials)
	if _native_batch05() and id>=0 and Hand16.form(String(op.skill)):black=Hand16.form_suit(self,actor,id,op.skill) in ["spade","club"] and not (effect=="sha" and Pursuit8.first_material_sha(self,actor,[id]))
	if C.has_group_targets(effect) and not op.has("targets"):
		for p: Dictionary in _players:
			var seat := int(p.id)
			if _present(seat) and (actor != seat or not C.PC_AOE_RESPONSES.has(effect)) and _native_target_allowed(actor, seat, effect, black):
				return true
		return false
	for seat: int in op.get("targets", [int(op.target)]):
		if not _native_target_allowed(actor, seat, effect, black):
			return false
	return true


func _chain_options(actor: int, id: int, skill := "") -> Array[Dictionary]:
	# TieSuoLianHuan.lua:39,82–94,110–174. Any living seat is eligible.
	var living: Array[int] = []
	for offset in range(_seat_count):
		var seat := _seat_offset(actor, offset)
		if _present(seat):
			living.append(seat)
	var options: Array[Dictionary] = []
	var extra := _native_hero_rules and _has_skill(actor, "jie_lianhuan")
	# Grain can be used/played, but recast is a different operation.
	if not _pc_card_rules or _players[actor].hand.has(id):
		options.append(_opt("recast", id, -1, "tiesuo", skill))
	if _native_batch02_tactics():
		if skill == MouShu.LIAN and not MouShu.allow_chain_use(self, actor):
			return options
		if MouShu.upgraded(self, actor):
			options.append_array(MouShu.wide_chains(self, actor, id, skill, living))
			return options
	for i in living.size():
		var single := _opt("use", id, living[i], "tiesuo", skill)
		single.targets = [living[i]]
		options.append(single)
		for j in range(i + 1, living.size()):
			var pair := _opt("use", id, living[i], "tiesuo", skill)
			pair.targets = [living[i], living[j]]
			pair.id += ":%d" % living[j]
			options.append(pair)
			if extra:
				for k in range(j + 1, living.size()):
					var three := _opt("use", id, living[i], "tiesuo", "jie_lianhuan")
					three.targets = [living[i], living[j], living[k]]
					three.id += ":%d:%d" % [living[j], living[k]]
					options.append(three)
	return options


# PlayCardExtend.lua 265–274,383–395: the physical Peach takes
# this path before character view-as. It isn't a skill or a new deck print.
func _is_fierce_peach(id: int) -> bool:
	return _gz_fierce and _cards[id].type == "tao"


func _convert(actor: int, id: int, as_type: String, using_card := true) -> String:
	if _native_batch05() and Mission8.is_wine(self,actor,id):return Mission8.XIANG if as_type=="jiu" else ""
	if _native_batch05() and using_card and as_type=="jiu" and Frontier11.is_wine(self,actor,id):return Frontier11.QI
	if _native_batch05() and using_card and as_type in ["sha","jiu"] and Wen9.gear(self,actor,id):return Wen9.CHONG
	if _native_batch04():
		var locked_form:=Contest4.forced(self,actor,id)
		if not locked_form.is_empty():return locked_form if as_type=="sha" else ""
	if _is_fierce_peach(id):
		return ""
	if (_advanced or _native_batch03()) and not AE.payable(self, actor, id):
		return ""
	var card := _cards[id]
	if _native_batch02_tactics():
		if Dragon.form(self, actor, id) == as_type:
			return Dragon.skill(as_type)
		var form := MouMartial.form(self, actor, id, as_type)
		if not form.is_empty():
			return form
	var real_hand := _native_is_real_use_hand(actor, id)
	var in_hand := real_hand or _is_hand_material(actor, id)
	if _native_batch04() and YJSeal.form(self,actor,id,as_type):
		return YJSeal.YUE
	if _native_batch02_tactics() and MouPhases.liaoshi_form(self, actor, id, as_type):
		return MouPhases.LIAO
	if _native_batch02_tactics() and MouCoop.allows_form(self, actor, id, as_type):
		return MouCoop.LD
	if _native_v3() and as_type == "jiu":
		return NativeReaction.wine_form(self, actor, id)
	if as_type == "sha" and _native_batch02_routes() and Zhang.converts(self, actor, id):
		return Zhang.FEI
	if as_type == "sha" and _native_batch03():
		var form := SPRaid.sha_form(self, actor, id)
		if not form.is_empty():
			return form
	if as_type == "sha" and C.is_red(card.suit):
		if _native_v5() and _has_skill(actor, "jie_wusheng"):
			return "jie_wusheng"
		if _has_skill(actor, "wusheng"):
			return "wusheng"
	if in_hand and _has_skill(actor, "longdan"):
		if (as_type == "sha" and card.type == "shan") or (as_type == "shan" and card.type == "sha"):
			return "longdan"
	if (_pcgz or _native_hero_rules) and as_type == "shan" and real_hand and _has_skill(actor, "qingguo") and not C.is_red(card.suit):
		return "qingguo"
	if as_type == "wuxie" and _native_batch02_board() and SecondBoard.wuxie_form(self, actor, id):
		return "jie_wei"
	if as_type == "wuxie" and not C.is_red(card.suit):
		if _native_hero_rules and _has_skill(actor, "jie_kanpo"):
			return "jie_kanpo"
		if (Shu.enabled(self) or _native_hero_rules) and real_hand and _has_skill(actor, "kanpo"):
			return "kanpo"
	if (Qun.enabled(self) or _native_hero_rules) and as_type == "tao" and actor != _active and _has_skill(actor, "jijiu") and C.is_red(Wu.suit(self, actor, id)):
		return "jijiu"
	if as_type == "guohe" and _has_skill(actor, "qixi") and not C.is_red(Wu.suit(self, actor, id)):
		return "qixi"
	return ""


func _responses(actor: int, card_type: String, using_card := true, sha_target := -1, aocai := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _native_batch04() and not _frames.is_empty() and Book4.cannot_answer(self,actor,_frames.back(),card_type=="wuxie"):return result
	if _native_batch05() and using_card and Council19.barred(self,actor,card_type):return result
	if _native_batch04() and using_card and Design4.barred(self,actor,card_type):return result
	if _native_batch04() and using_card and card_type=="sha" and (Challenge4.barred(self,actor) or Contest4.barred(self,actor)):return result
	if _native_batch05() and using_card and card_type == "sha" and Phases5.mode(self,actor)>0:return result
	if _native_batch04() and card_type=="sha" and YJDraw.mode(self,actor)>0:
		return result
	if _native_batch04() and using_card and card_type in ["tao", "jiu"] and Omens4.has_lot(self, actor, 4):
		return result
	if _native_batch03() and ((using_card and not SPPhase.can_use(self, actor)) or (card_type == "sha" and SPPhase.sha_forbidden(self, actor))):
		return result
	if card_type == "sha" and using_card and ((_native_batch02_tactics() and DivineCourt.shenzhu_block(self, actor))
			or (_native_batch03() and SPStock.sha_forbidden(self, actor))):
		return result
	if _native_batch02_tactics() and card_type == "jiu" and not MouMartial.wine_allowed(self, actor):
		return result
	if card_type == "wuxie" and NativeCard.no_more_uses(self, actor):
		return result
	if _pc_shibei and not _present(actor):
		return result
	if _native_v5() and card_type == "tao" and (not Restrict.peach_allowed(self, actor) or not _native_peach_usable(actor)):
		return result
	for id: int in _native_shared_cards(actor, _owned_cards(actor)):
		if _native_batch03() and JiTrio.locked(self, actor, id):
			if card_type == "shan" and not SPPhase.xue_marked(self, actor, id) and _native_material_allowed(actor, id, using_card, true):
				var chong := _opt("respond", id, -1, "shan", JiTrio.CHONG)
				var real_owner := _native_use_origin(actor, id)
				if real_owner != actor:
					chong.borrowed_from = real_owner
				result.append(chong)
			continue
		if not _native_material_allowed(actor, id, using_card):
			continue
		if _native_batch04():
			var locked_form:=Contest4.forced(self,actor,id)
			if not locked_form.is_empty():
				if card_type=="sha":result.append(_sha_option("respond",id,-1,locked_form,actor))
				continue
		if _native_batch03() and SPPhase.xue_marked(self, actor, id):
			if card_type == "sha":
				result.append(_sha_option("respond", id, -1, SPPhase.XUE))
			continue
		if _native_batch02_tactics() and not MouMartial.material_form_allowed(self, actor, id, card_type):
			continue
		var fury := Campaign.form(self, actor, id) if _native_batch02_tactics() else ""
		if not fury.is_empty():
			if card_type == "sha":
				result.append(_sha_option("respond", id, -1, fury, actor))
			continue
		if _native_batch02_tactics() and Divine.wushen(self, actor, id):
			if card_type == "sha":
				result.append(_sha_option("respond", id, -1, Divine.SHEN, actor))
			continue
		if _native_batch02_tactics() and DivineRage.converts(self, actor, id):
			if card_type == "sha" and DivineRage.forced_target(self, actor, id, sha_target):
				var converted: Dictionary = _sha_option("respond", id, -1, DivineRage.MOU, actor)
				var source := _native_use_origin(actor, id)
				if source != actor:
					converted.borrowed_from = source
				result.append(converted)
			continue
		if _native_batch02_tactics() and MouLiuBei.bound(self, actor, id):
			if card_type == "sha":
				result.append(_sha_option("respond", id, -1, MouLiuBei.ZHANG, actor))
			continue
		var effect: String = _cards[id].type
		if _is_fierce_peach(id):
			effect = card_type if card_type in ["sha", "shan"] else ""
		var lender := _native_use_origin(actor, id)
		if _native_batch05():Hand16.replies(self,actor,id,card_type,using_card,sha_target,result)
		var start := result.size()
		if (lender != actor or _is_hand_material(actor, id)) and effect == card_type:
			if card_type == "sha":
				result.append(_sha_option("respond", id, -1, ""))
				if _cards[id].has("nature"):
					var converted := _convert(actor, id, "sha")
					if converted in ["wusheng", "jie_wusheng", MouMartial.WU, SPRaid.XIAO]:
						result.append(_sha_option("respond", id, -1, converted))
			else:
				result.append(_opt("respond", id, -1, card_type))
		else:
			var skill := _convert(actor, id, card_type, using_card)
			if not skill.is_empty():
				result.append(_opt("respond", id, -1, card_type, skill))
		if _native_batch03() and SPKin.form(self, actor, id, card_type):
			result.append(_opt("respond", id, -1, card_type, SPKin.FANG))
		if _native_batch02_tactics() and MouCoop.allows_form(self, actor, id, card_type):
			if effect == card_type:
				result.append(_opt("respond", id, -1, card_type, MouCoop.LD))
			if card_type == "sha" and _pc_elemental_sha and MouCoop.upgraded(self, actor):
				for form: String in [MouCoop.LD_FIRE, MouCoop.LD_THUNDER]:
					result.append(_sha_option("respond", id, -1, form, actor))
		if _native_batch02_tactics() and card_type == "sha" and _pc_elemental_sha and MouPhases.liaoshi_form(self, actor, id, card_type):
			for form: String in [MouPhases.LIAO_FIRE, MouPhases.LIAO_THUNDER]:
				result.append(_sha_option("respond", id, -1, form, actor))
		if lender != actor:
			for i in range(start, result.size()):
				result[i].borrowed_from = lender
	if _native_batch02_tactics():
		Dragon.responses(self, actor, card_type, result, using_card)
		Zhao.append_reply(self, actor, card_type, result, using_card)
		if not using_card or not _native_no_more_uses(actor):
			MouLiuBei.append_reply(self, actor, card_type, result)
		if card_type == "sha":
			MouArcher.normalize_options(self, actor, result)
	if _pc_packs and card_type in ["sha", "shan"]:
		PackRules.append_responses(self, result, actor, card_type)
	if (_variant == A.ARSENAL or _native_batch03()) and card_type == "sha":
		AE.append_xuan(self, actor, result, true)
	if _native_v5():
		Bluff.append_response(self, result, actor, card_type, -1, using_card)
	var palette := _native_reply_colors(actor)
	if _native_batch03():
		if _native_batch04() and card_type=="sha" and using_card:FieldCards4.response(self,actor,sha_target,result)
		if _native_batch04():Piles4.responses(self,actor,card_type,result,using_card)
		if _native_batch04():Orders4.responses(self,actor,card_type,using_card,result)
		if _native_batch04():Testimony4.replies(self,actor,card_type,using_card,sha_target,result)
		if _native_batch05():Battle17.responses(self,actor,card_type,using_card,sha_target,result)
		if _native_batch05():Transforms5.responses(self,actor,card_type,using_card,sha_target,result)
		if _native_batch04():Book4.counter(self,actor,card_type,using_card,result)
		if _native_batch04():Design4.responses(self,actor,card_type,using_card,result)
		SPView.responses(self, actor, card_type, result, using_card)
		Dress.responses(self, actor, card_type, result, using_card)
		Morph.responses(self, actor, card_type, result, using_card)
		result = result.filter(func(op: Dictionary) -> bool: return SPPhase.opt_allowed(self, actor, op) and JiTrio.option_allowed(self, actor, op))
	if _native_batch03() and card_type in ["sha", "shan"] and palette.is_empty() and SPTactics.wei_ready(self, actor):
		if not using_card or not _native_no_more_uses(actor):
			result.append(_opt("respond", -1, -1, card_type, SPTactics.WEI))
	if not palette.is_empty():
		result = result.filter(func(op: Dictionary) -> bool:
			return _native_reply_materials(actor, op.get("materials", [int(op.card)] if int(op.card) >= 0 else []), palette))
	if _native_batch05():result=result.filter(func(op:Dictionary)->bool:return Mission8.legal_form(self,actor,op,card_type))
	if _native_batch05():result=result.filter(func(op:Dictionary)->bool:return Wild7.allowed(self,actor,int(op.get("card",-1))) and not op.get("materials",[]).any(func(id:int)->bool:return not Wild7.allowed(self,actor,id)))
	if _native_batch04() and using_card:result=result.filter(func(op:Dictionary)->bool:return Rulers4.permits(self,actor,op))
	if _native_batch04():result=result.filter(func(op:Dictionary)->bool:return Contest4.allows(self,actor,op,card_type))
	if aocai and _native_batch03():
		SPGrant.append_ao(self, result, actor, card_type, using_card, palette)
	if _native_batch05() and using_card:result=result.filter(func(op:Dictionary)->bool:return Cao15.permitted(self,actor,op))
	if _native_batch05():result=result.filter(func(op:Dictionary)->bool:return Turns14.permits(self,actor,op))
	if _native_batch05() and using_card:result=result.filter(func(op:Dictionary)->bool:return Fa11.allows(self,actor,op,true))
	if _native_batch04() and using_card:result=result.filter(func(op:Dictionary)->bool:return not Book4.literal(self,actor,op))
	return result



func _card_step(f: Dictionary) -> void:
	if _native_batch05() and f.step=="b12_mang_resume_dodge":
		Gear.dodged(self,f);return
	if _native_batch05() and Wang11.resume_effect(self,f):return
	if _native_batch05() and f.step=="start":
		Appraise8.prune_group(self,f)
		Wild7.prune_group(self,f)
		if not f.has("targets") and Wild7.immune(self,f,int(f.target)):
			f.step="finish"
	if _native_batch05() and f.step in ["sha_announce","start"] and Fortune5.before(self,f):return
	if _native_batch05() and f.step=="sha_specify" and Debate5.redirect(self,f):return
	if _native_batch05() and f.step=="sha_guard" and int(f.index)-1 in f.get("b5_null_hits",[]):
		f.step="sha_next"
		return
	if _native_batch04() and f.step=="sha_announce" and Front4.announce(self,f):return
	if _native_batch04() and f.step=="start":Front4.trick_targets(self,f)
	if _native_batch04() and f.has("sp4_luan_first") and f.step in ["sha_announce","sha_define","sha_next"]:Mission4.finish_targets(f)
	if _native_batch05() and Battle17.ineffective(self,f):return
	if _native_batch04() and Counsel4.ineffective(self,f):return
	if _native_batch04() and f.step=="sha_define" and Sha4.at_use(self,f):return
	if _native_batch04() and f.step=="sha_next":Sha4.repeat_effect(self,f)
	if _native_batch04() and f.step in ["start","sha_specify"]:Gift4.card(self,f)
	if _native_batch04() and f.step in ["start","sha_specify"] and Strat4.specified(self,f):return
	if _native_batch05() and f.step in ["start","sha_specify"] and (Battle17.designated(self,f) or Front12.designated(self,f) or Wen12.designated(self,f)):return
	if _native_batch05() and f.step in ["start","sha_specify"] and Advisers5.designated(self,f):return
	if _native_batch04() and f.step in ["start","sha_specify"] and Bureau4.specified(self,f):
		return
	if _native_batch04() and f.step in ["start","sha_specify"] and Fu4.capture(self, f):
		return
	if _native_batch03() and f.step == "yj_dodged" and SPStrike.on_dodged(self, f):
		f.step = "sp_moukui_dodge_done"
		return
	if _native_batch03():
		if SPTargets.canceled(self, f) or SPTargets.finish_subtarget(self, f):
			return
		if f.step in ["start", "sha_define"] and SPRecon.before_card(self, f):
			return
		if f.step == "start" and (SPTargets.before_targets(self, f) or SPTrial.declared(self, f) or SPRecon.declared(self, f) or SPKin.before_trick(self, f)):
			return
		if _native_batch05() and f.step in ["start","sha_specify"] and Zhou13.designated(self,f):return
		if _native_batch05() and f.step in ["start","sha_specify"] and Wang11.declared(self,f):return
		if _native_batch05() and f.step in ["start","sha_specify"] and (Province9.designated(self,f) or Jewels9.designated(self,f) or Regent9.designated(self,f) or Wen9.designated(self,f)):return
		if _native_batch05() and f.step in ["start","sha_specify"] and Envoy8.declared(self,f):return
		if _native_batch05() and f.step in ["start","sha_specify"] and Parley7.designated(self,f):return
		if _native_batch05() and f.step in ["start","sha_specify"] and Ben21.designated(self,f):return
		if _native_batch05() and f.step in ["start","sha_specify"] and Council19.designated(self,f):return
		if _native_batch04() and f.step in ["start","sha_specify"] and Design4.designated(self,f):return
		if _native_batch04() and f.step in ["start","sha_specify"]:Merit4.designated(self,f)
		if _native_batch04() and f.step in ["start","sha_specify"] and Orders4.designated(self,f):return
		if _native_batch04() and f.step in ["start","sha_specify"] and Records4.designated(self,f):return
		if f.step == "start" and Dress.before_trick(self, f):
			return
		if f.step == "sha_specify" and (SPTrial.declared(self, f) or SPRecon.declared(self, f) or SPView.equipment_sha(self, f)
				or JiTrio.before_sha(self, f)):
			return
		if _native_batch05() and f.step in ["start","sha_specify"] and Forecast20.designated(self,f):return
		if f.get("b70_du_canceled", false):
			f.step = "finish"
			_finish_card_use(f)
			return
		if f.step == "start" and SPPolicy.draw_cancel_offer(self, f):
			return
		if SPEdict.card_started(self, f):
			return
	if _native_batch02_tactics():
		if ShanLi.cancel_card(self, f):
			f.step = "finish"
			_finish_card_use(f)
			return
		if _resume_mou_kanpo_reply(f) or MouZhuge.before_card(self, f):
			return
		if f.get("b22_whole_cancel", false):
			_finish_card_use(f)
			return
		if MouElite.before_duel(self, f):
			return
	if _native_batch03() and (SPContest.before_trick(self, f) or SPHand.before_duel(self, f)):
		return
	var actor := int(f.source)
	var target := int(f.target)
	var effect: String = f.effect
	if _native_batch03():
		SPTempo.on_card(self, f)
		SPRaid.late_use(self, f)
	if _native_batch02_tactics():
		MouJia.on_declaration(self, f, _native_declared_targets(f))
		if effect != "sha":
			DivineCourt.declared(self, f, _native_declared_targets(f))
		elif f.step == "sha_guard" and DivineCourt.start_du(self, f, actor, target):
			return
	if _native_batch02_tactics() and ((f.step == "start" and not f.has("targets")) or f.step == "sha_guard"):
		if MouJia.cancels(self, f, target) or MouMartial.excluded(self, f, target) or DivineCourt.cancels(self, f, target):
			f.step = _after_card_target(f)
			return
	if _native_batch02_tactics() and not f.get("delay_resolution", false):
		Deng.track_card(self, actor, _native_declared_targets(f))
	if _native_batch02_shi():
		ShiAttack.before_card(self, f)
	if _native_v5() and (Restrict.before_card(self, f) or Ledger.before_card(self, f)):
		return
	if _native_v4() and NativeCard.before_card(self, f):
		return
	if _native_batch02_tactics():
		var declared := _native_declared_targets(f)
		MouElite.duel_declared(self, f, declared)
		MouCrowd.before_card(self, f, declared)
		MouTong.track_targets(self, f, declared)
		if (Zhou.card_targeted(self, f, declared) or MouStrategy.offer_tieqi(self, f)
				or MouShu.before_card(self, f, declared) or MouArcher.declare(self, f, declared)
				or MouArmor.sha_target(self, f) or MouGan.before_card(self, f, declared)):
			return
	if _native_v4() and f.step == "sha_guard" and int(f.index) - 1 in f.get("v4_sha_ignored", []):
		f.step = "sha_next"
		return
	if _native_hero_rules and f.step == "sha_guard" and NativeHero.offer_attack(self, f):
		return
	if _variant == J.RULESET and f.step == "sha_guard" and JW.zhenchao_offer(self, f):
		return
	if Shu.enabled(self) and f.step == "sha_guard" and Shu.offer_sha_guard(self, f):
		return
	if _pcgz and f.step == "sha_guard" and not Shu.no_answer(f) and not QunBattle.jianchu_no_dodge(f) and Practice.offer_wushuang(self, f, actor):
		return
	if _native_batch02_advanced() and ((f.step == "sha_specify" and YanYan.offer_yin(self, f)) or Charge.after_targets(self, f)):
		return
	if _native_batch02_routes() and (Zhang.at_targets(self, f) or Huang.offer_palette(self, f)):
		return
	if _native_batch02_shi():
		if Shi.at_targets(self, f):
			return
		if f.step == "sha_specify":
			ShiAttack.ganjue_after_targets(self, f)
		elif (f.step == "start" and not f.has("targets") or f.step == "sha_guard") and target in f.get("b4_null_targets", []):
			f.step = _after_card_target(f)
			if (f.get("b13_wei_canceled", false) and C.definition(effect).get("kind", "") == "trick"
					and _present(actor) and _has_skill(actor, "jizhi") and not f.get("pcgz_virtual", false)):
				_new_frame("jizhi", {"source": actor})
			return
	match f.step:
		"sha_define", "sha_specify":
			Skills.target_step(self, f)
		"sha_fan", "sha_announce", "sha_next", "sha_guard", "swords_choice", "axe_pay":
			if _native_batch03() and f.step == "sha_next" and int(f.index) == 0 and not f.get("sp4_repeating",false) and SPVitals.offer_card(self, f):
				return
			Gear.sha_step(self, f)
		"shu_dodge_done", "hero_dodge_done":
			_finish_dodge(f)
		"sp_moukui_dodge_done", "b4_front_dodged":
			Gear.dodged(self, f)
		"qun_dodge_resume":
			f.step = f.qun_dodge_resume
			f.erase("qun_dodge_resume")
			_dodge_continuation(f)
		"start":
			if _native_v3():
				if effect == "juedou":
					if f.get("b28_duel_extra", false) or (_native_batch03() and f.get("b73_group", false)):
						var next := int(f.get("b28_standard_jiang_index", 0))
						while next < f.targets.size():
							if NativeReaction.jiang_declared(self, f, int(f.targets[next]), next):
								return
							next += 1
							f.b28_standard_jiang_index = next
					elif NativeReaction.jiang_declared(self, f, target, 0):
						return
				NativeBattle.prepare_group(self, f)
			if _native_batch03() and SPVitals.offer_card(self, f):
				return
			if Qun.enabled(self) and not f.has("targets") and QunBattle.weimu_candidate(self, f, target):
				if not f.get("qun_jizhi_pre", false) and _has_skill(actor, "jizhi") and not f.get("pcgz_virtual", false):
					f.qun_jizhi_pre = true
					_new_frame("jizhi", {"source": actor})
					return
				if QunBattle.offer_weimu(self, f, target):
					return
			if Wu.enabled(self) and Wu.qianxun_target(self, f) >= 0:
				if not f.get("wu_jizhi_pre", false) and _has_skill(actor, "jizhi") and not f.get("pcgz_virtual", false):
					f.wu_jizhi_pre = true
					_new_frame("jizhi", {"source": actor})
					return
				if Wu.offer_qianxun(self, f):
					return
			if Shu.enabled(self) and ((effect == "juedou" and Shu.offer_duel_guard(self, f)) or Shu.prepare_nanman(self, f)):
				return
			if f.has("targets"):
				f.step = "harvest_reveal" if effect == "wugu" else "next_target"
				if _has_skill(actor, "jizhi") and not (f.get("pcgz_virtual", false) or f.get("wu_jizhi_pre", false)):
					_new_frame("jizhi", {"source": actor})
			elif _pc_shibei and effect == "huogong" and Sb.fire_armor(self, f, target):
				Gear.ineffective(self, f, target, "gz_mingguang")
				f.step = "finish"
			elif C.definition(effect).kind == "trick":
				if _variant == V.HULAO:
					f.step = "cv_ordinary_trick"
				else:
					_begin_counter(f)
				if _has_skill(actor, "jizhi") and not (f.get("pcgz_virtual", false) or f.get("wu_jizhi_pre", false) or f.get("qun_jizhi_pre", false)):
					_new_frame("jizhi", {"source": actor})
			elif _pcgz and C.definition(effect).kind == "delayed" and _has_skill(actor, "jizhi") and not (f.get("pcgz_virtual", false) or f.get("wu_jizhi_pre", false) or f.get("qun_jizhi_pre", false)):
				f.step = "resolve"
				_new_frame("jizhi", {"source": actor})
			elif _variant == V.HULAO and C.definition(effect).kind == "basic":
				f.step = "cv_basic"
			else:
				f.step = "resolve"
		"cv_basic":
			if not CV.offer_armor(self, f, true):
				f.step = "resolve"
		"cv_ordinary_trick":
			if not CV.offer_armor(self, f, true):
				_begin_counter(f)
		"begin_judgment":
			_emit("judge_begin", {"actor": target, "source": actor, "target": target,
				"card": effect, "shown": _judgment_face(int(f.material), effect)})
			_begin_counter(f)
		"harvest_reveal":
			_reveal_harvest(f)
		"next_target":
			if f.get("b28_duel_extra", false) or (_native_batch03() and f.get("b73_group", false) and effect == "juedou"):
				if not _present(actor):
					f.step = "finish"
					return
				for id: int in f.get("hero_duel_replies", []):
					_discard_ordered(id, false)
				f.erase("hero_duel_replies")
				f.erase("b34_answered")
				f.erase("hero_answered")
				f.erase("hero_loan_failed")
				f.erase("hero_duel_retained")
			for id: int in f.get("counters", []):
				_discard_ordered(id)
			f.counters = []
			if f.target_index == f.targets.size() or (effect == "wugu" and _harvest.is_empty()):
				if _supports_special_card(effect) and effect in C.Special.GROUP:
					Sp.end_group(self, f)
				elif _pc_guozhan and effect == "gz_yiyi":
					Country.end_yiyi(f)
				else:
					f.step = "finish"
				return
			f.target = f.targets[f.target_index]
			f.target_index += 1
			if _native_batch05() and Wild7.immune(self,f,int(f.target)):return
			if _native_batch03() and SPPolicy.skips_target(self, f, int(f.target)):
				return
			if (_pc_guozhan or _variant in E.RULESETS or _native_v3()) and not _present(int(f.target)):
				return
			if _native_batch02_tactics() and (MouJia.cancels(self, f, int(f.target)) or MouMartial.excluded(self, f, int(f.target)) or DivineCourt.cancels(self, f, int(f.target))):
				if effect == "wugu":
					f.harvest_blocked.append(int(f.target))
				return
			if _native_batch02_shi() and int(f.target) in f.get("b4_null_targets", []):
				return
			if int(f.target) in f.get("v4_null_targets", []):
				_emit("card_ineffective", {"actor": actor, "target": f.target, "card": effect, "skill": "fenwei"})
				if effect == "wugu":
					f.harvest_blocked.append(int(f.target))
				return
			if _native_v3() and NativeBattle.block_group_target(self, f, int(f.target)):
				return
			if _pc_guozhan:
				if f.get("gz_nullified", []).has(int(f.target)):
					_emit("nullified", {"actor": actor, "target": int(f.target), "card": effect, "gz_camp": true})
					if effect == "wugu":
						f.harvest_blocked.append(int(f.target))
					return
			if Qun.enabled(self) and QunBattle.offer_weimu(self, f, int(f.target)):
				return
			# Declared targets and targets with an actual effect differ.
			# A full-health seat gets neither a result nor a Wuxie window.
			if effect == "taoyuan" and not _can_recover(int(f.target)):
				return
			if _supports_special_card(effect) and effect in C.Special.GROUP and not _players[int(f.target)].alive:
				return
			var armor := _effect_armor(int(f.target))
			if _pc_military and armor in ["tengjia", C.JX_RATTAN] and effect in ["nanman", "wanjian"]:
				Gear.ineffective(self, f, int(f.target), armor)
				return
			if _pc_shibei and Sb.fire_armor(self, f, int(f.target)):
				Gear.ineffective(self, f, int(f.target), "gz_mingguang")
				return
			if _effect_armor(int(f.target)) == EC.RATTAN and effect in E.SHA_TRICKS + E.DODGE_TRICKS:
				Gear.ineffective(self, f, int(f.target), EC.RATTAN)
				return
			if _native_batch02_tactics() and (MouCrowd.nanman_guard(self, f, int(f.target)) or MouElite.nanman_guard(self, f, int(f.target))):
				return
			if Shu.enabled(self) and Shu.nanman_guard(self, f):
				return
			if _native_batch03() and f.get("b73_group", false) and C.definition(effect).kind == "basic":
				f.step = "resolve"
			elif CV.offer_armor(self, f, f.targets.size() == 1):
				f.step = "cv_ordinary_trick"
			else:
				_begin_counter(f)
		"counter":
			while int(f.cursor) < _seat_count:
				var seat := _seat_offset(_active, int(f.cursor))
				if _native_condition_hero_rules() and _present(seat):_announce_committed_restriction(f,seat,true)
				if (_present(seat) and (seat != target or not _native_court_no_reply(f, seat, true))
						and (not _native_batch04() or seat not in f.get("sp4_counter_liedu",f.get("jsrg_liedu",[])))
						and (not _native_batch03() or (not SPStrike.no_reply(self, f, seat) and not SPTempo.no_reply(f, seat)))):
					var options := _responses(seat, "wuxie")
					if _pc_guozhan:
						Country.counter_options(self, f, seat, options)
					if not options.is_empty():
						options.append(_opt("pass"))
						_open("counter", seat, options, f)
						return
				f.cursor += 1
			if _native_batch02_tactics():
				MouRenQi.counters_complete(self, f)
			if bool(f.negated):
				if _pc_guozhan:
					Country.mark_camp_nullified(f)
				var canceled := {"actor": actor, "target": target, "card": effect}
				if f.get("delay_resolution", false):
					canceled.trick = _judgment_face(int(f.material), effect)
				if effect == "shandian":
					canceled.next_seat = _next_lightning_seat(target)
				_emit("nullified", canceled)
				if effect == "shandian":
					_transfer_lightning(target, int(f.material), int(canceled.next_seat))
				if effect == "wugu":
					f.harvest_blocked.append(target)
				f.step = _after_card_target(f)
			else:
				f.step = "resolve"
		"resolve":
			if _native_v4() and NativeCard.offer_trick_effect(self, f):
				return
			if _native_batch02_tactics() and MouDeck.on_trick_effect(self, f, target):
				return
			match effect:
				"sha":
					f.step = "dodge"
					f.armor_used = false
				"juedou":
					f.step = "duel"
					f.duelist = target
					f.other = actor
				"nanman":
					f.step = "aoe_sha"
				"wanjian":
					f.step = "dodge"
					f.armor_used = false
				"jiu", MA.LAUREL_WINE:
					# Jiu.lua:79–105,132–165. Two methods both announce a
					# use on self; only the play-phase method marks the turn.
					var dress_bonus := Dress.basic_bonus(self, actor) if _native_batch03() else 0
					if f.get("wine_rescue", false):
						_heal(actor, actor, effect, 1 + int(f.get("b77_basic_bonus", false)) + dress_bonus)
					else:
						if not f.get("b5_free_count", false) and not f.get("b6_granted_hand", false) and not f.get("b7_no_count", false) and not f.get("b12_zha_unanswered", false):
							_wine_used = true
						var drinker := target if _native_batch03() and f.has("b73_final_targets") else actor
						if _native_batch05():
							_players[drinker].j18_wines=(int(_players[drinker].get("j18_wines",1))+1) if _players[drinker].wine_ready else 1
						_players[drinker].wine_ready = true
						if _native_batch03():
							_players[drinker].b88_wine = dress_bonus
						if (f.get("b6_granted_hand", false) or (_native_batch03() and f.has("b73_final_targets"))) and drinker != _active:
							_players[drinker].b6_qing_wine_turn = _turn
							if not _hero_turn.has("b3_offturn_wine"):
								_hero_turn.b3_offturn_wine = []
							if not _hero_turn.b3_offturn_wine.has(drinker):
								_hero_turn.b3_offturn_wine.append(drinker)
					if effect == MA.LAUREL_WINE:
						Mid.mooncake(self, actor, 1, effect)
					f.step = "finish"
				"tao":
					f.step = "finish"
					if not (_native_hero_rules and NativeHero.offer_jie_jiuyuan(self, actor, target)):
						var extra_peach := MouGovern.peach_bonus(self, actor, target) if _native_batch02_tactics() else 0
						if _native_batch03():
							extra_peach += Dress.basic_bonus(self, actor)
							extra_peach += int(f.get("b89_peach", 0))
						_heal(actor, target, "", 1 + extra_peach + int(f.get("b38_peach", 0)) + int(f.get("b77_basic_bonus", false)))
				MA.SWAP_SKILL, MA.DROP_SKILL:
					HS.resolve(self, f)
					f.step = "finish"
				"taoyuan":
					_heal(actor, target, "taoyuan")
					f.step = "next_target"
				"tiesuo":
					_set_linked(target, not _players[target].linked, "tiesuo")
					f.step = "next_target"
				"lebu", "bingliang", "shandian":
					if f.get("delay_resolution", false):
						if effect == "shandian":
							f.step = "finish"
						if _pc_skills:
							Skills.begin_judge(self, target, effect)
						elif effect == "shandian":
							_judge_lightning(target, int(f.material))
						else:
							_judge_delayed(target, int(f.material), effect)
					else:
						_attach_judgment(actor, target, int(f.material), effect, f.get("v4_no_response", false))
					f.step = "finish"
				"pc_jinshangtianhua", "pc_luojingxiashi", "pc_zhenqianjiaofeng":
					CV.resolve_trick(self, f)
				"wuzhong":
					_draw(target if _native_batch03() and f.has("b73_final_targets") else actor, 2)
					f.step = "finish"
				"wugu":
					if _harvest.size() == 1:
						_take_harvest(f, target, _harvest[0], true)
					else:
						var options: Array[Dictionary] = []
						for id in _harvest:
							options.append(_opt("harvest_take", id, target))
						f.step = "harvest_pick"
						_open("harvest_pick", target, options, f)
				"guohe", "shunshou":
					f.step = "dismantle"
				"huogong":
					var options: Array[Dictionary] = []
					for id: int in _players[target].hand:
						options.append(_opt("reveal", id))
					if _players[target].alive and not options.is_empty():
						_open("fire_show", target, options, f)
					else:
						f.step = "finish"
				"jiedao":
					if f.get("v4_no_response", false) or _committed_court_no_reply(f, target):
						_give_collateral_weapon(f)
						return
					var victim := int(f.get("j19_collateral",{}).get(str(target),f.collateral_victim))
					var options: Array[Dictionary] = []
					if _players[target].alive:
						for op in _responses(target, "sha", true, victim):
							if op.action == Bluff.RESPONSE:
								if _sha_in_range(target, victim, _equipment(target, "weapon")):
									op.target = victim
									options.append(op)
								continue
							var weapon := _equipment(target, "weapon") if int(_players[target].weapon) != int(op.card) else ""
							# Recheck now: this is a use of Sha, not a discard
							# response; consuming a weapon may change its range.
							if _sha_in_range(target, victim, weapon, _pc_military and int(_players[target].offensive_mount) == int(op.card),
									false, _native_sha_range_exempt(target, int(op.card), op.skill), _native_sha_rank_range(target, int(op.card))):
								var attack := _response_sha_option("use_sha", target, victim, op)
								if op.skill == A.XUAN:
									attack.materials = op.materials
								options.append(attack)
					if _pc_military and _sha_in_range(target, victim, "zhangba"):
						Gear.append_spear(self, options, target)
					if _native_hero_rules and _sha_in_range(target, victim, _equipment(target, "weapon")):
						Lords.append_response(self, options, target, victim, "collateral_sha", f)
					_append_native_dao(options, target, "sha", victim, "collateral_sha")
					if _native_batch03() and _sha_in_range(target, victim, _equipment(target, "weapon")):
						SPGrant.append_ao(self, options, target, "sha", true, _native_reply_colors(target), victim, "use_sha")
					if options.is_empty():
						_give_collateral_weapon(f)
					else:
						options.append(_opt("pass"))
						_open("collateral_sha", target, options, f)
				_:
					if C.definition(effect).kind in _equip_slots():
						_equip_ordered(actor, int(f.material))
						f.step = "finish"
					elif _pc_yongjian and Y.CARDS.has(effect):
						Yongjian.begin_effect(self, f)
					elif _supports_special_card(effect) and C.Special.CARDS.has(effect):
						Sp.begin_effect(self, f)
					elif _pc_guozhan and Gz.CARDS.has(effect):
						Country.begin_effect(self, f)
					elif _pc_shibei and Shibei.CARDS.has(effect):
						Sb.begin_effect(self, f)
					elif _one!=null and effect==Sup.T.FLOOD:
						DSkills.flood(self,f)
					elif _pc_factions and Factions.CARDS.has(effect):
						Fac.begin(self, f)
					elif (_variant == B.RULESET or _pc_junwei) and effect == B.WENHE:
						BC.begin(self, f)
					elif _variant == L.RULESET and effect == L.RIDDLE:
						LR.begin(self, f)
					elif E.CARDS.has(effect):
						EC.resolve(self, f)
		"fire_pay":
			var options: Array[Dictionary] = []
			var required: String = f.fire_suit
			for id: int in _players[actor].hand:
				if _native_sp_discard_allowed(actor, id) and Wu.suit(self, actor, id) == required:
					options.append(_opt("discard", id))
			if options.is_empty():
				_end_fire_without_damage(f, "no_match")
			else:
				options.append(_opt("pass"))
				_open("fire_pay", actor, options, f)
		"dodge":
			var double_dodge := _native_hero_rules and effect == "sha" and NativeHero.requires_two(self, f, actor)
			if (_pc_yongjian or _native_v3()) and not _players[target].alive:
				f.step = _after_card_target(f)
				return
			if f.get("v4_no_response", false) or _committed_court_no_reply(f, target) or (_native_batch05() and Frontier11.cannot_dodge(self,f,target)) or f.get("v4_red_no_dodge", false) or target in f.get("j18_an_silence",[]) or target in f.get("b4_ganjue_no_dodge", []) or target in f.get("b10_no_dodge", []) or (_native_batch05() and int(f.get("index",0))-1 in f.get("b5_unanswered_hits",[])) or int(f.get("index", 0)) - 1 in f.get("v5_no_dodge", []) or Shu.no_answer(f) or QunBattle.jianchu_no_dodge(f) or (
					_native_hero_rules and effect == "sha" and (int(f.get("hero_no_shan_target", -1)) == target
						or int(f.get("index", 0)) - 1 in f.get("hero_jianchu_no_dodge", []))):
				_fail_card_target(f)
				return
			var options := _responses(target, "shan", true, -1, true)
			# Shan.getOptCardRule (109–120): direct Sha asks to USE,
			# while the arrows prompt merely asks to PLAY. Only Dress
			# #1479 requires this distinction here; keep other offers.
			if _native_xiuge_form_rules() and effect != "sha":
				options = options.filter(func(op: Dictionary) -> bool: return op.skill != Dress.XIU)
			_append_native_dao(options, target, "shan", target, "dodge")
			var armor := _effect_armor(target)
			if not bool(f.armor_used) and (effect != "sha" or not f.get("ignore_armor", _equipment(actor, "weapon") == "qinggang")):
				if armor in ["bagua", EC.XIANTIAN]:
					options.append(_opt("armor") if armor == "bagua" else _opt("armor", -1, -1, EC.XIANTIAN))
				elif armor.is_empty() and (Shu.enabled(self) or _native_hero_rules) and _has_skill(target, "bazhen"):
					options.append(_opt("armor", -1, -1, "bagua", "bazhen"))
			if _native_hero_rules:
				Lords.append_response(self, options, target, actor, "dodge", f)
			if _native_batch05():options=Vanguard7.filter_dodge(self,f,options)
			if not options.is_empty() and _native_batch02_shi() and ShiAttack.pay_to_dodge(self, f):
				return
			if options.is_empty():
				_fail_card_target(f)
			else:
				options.append(_opt("pass"))
				_open("dodge", target, options, f)
				if _pcgz and f.get("pcgz_double", {}).get(actor, false):
					_choice.remaining = 2 - int(f.get("pcgz_answered", 0))
				elif double_dodge:
					_choice.remaining = 2 - int(f.get("hero_answered", 0))
		"aoe_sha":
			if f.get("v4_no_response", false) or _committed_court_no_reply(f, target):
				_fail_card_target(f)
				return
			var options := _responses(target, "sha", false, -1, true)
			if _pc_military:
				Gear.append_spear(self, options, target, false)
			if _native_hero_rules:
				Lords.append_response(self, options, target, actor, "aoe_sha", f)
			if options.is_empty():
				_fail_card_target(f)
			else:
				options.append(_opt("pass"))
				_open("aoe_sha", target, options, f)
		"duel":
			if f.get("v4_no_response", false) or _committed_court_no_reply(f, int(f.duelist)):
				_fail_duel(f)
				return
			var duelist := int(f.duelist)
			var double_sha := _native_hero_rules and NativeHero.requires_two(self, f, int(f.other))
			if _pcgz and Practice.offer_wushuang(self, f, int(f.other)):
				return
			var options := _responses(duelist, "sha", false, -1, true)
			if _pc_military:
				Gear.append_spear(self, options, duelist, false)
			if _native_hero_rules:
				Lords.append_response(self, options, duelist, int(f.other), "duel", f)
			if options.is_empty():
				_fail_duel(f)
			else:
				options.append(_opt("pass"))
				_open("duel", duelist, options, {"source": f.other, "target": duelist, "effect": effect})
				if _pcgz and f.get("pcgz_double", {}).get(int(f.other), false):
					_choice.remaining = 2 - int(f.get("pcgz_answered", 0))
				elif double_sha:
					_choice.remaining = 2 - int(f.get("hero_answered", 0))
		"dismantle":
			var options := _zone_choices(target, true, actor if effect == "guohe" else -2)
			if options.is_empty() or (_pc_yongjian and not _players[actor].alive):
				f.step = _after_card_target(f) if f.get("b8_virtual_trick", false) else "finish"
			else:
				_open("dismantle", actor, options, f)
		"finish":
			_finish_card_use(f)
		_:
			if _pc_yongjian or (_native_batch03() and f.step == "yj_dodged"):
				Yongjian.card_step(self, f)
			elif _supports_special_card(effect):
				Sp.step(self, f)
			elif _pc_guozhan and f.step in Country.CARD_STEPS:
				Country.step(self, f)
			elif _pc_factions and f.step in Fac.DECISIONS:
				Fac.step(self, f)
			elif (_variant == B.RULESET or _pc_junwei) and f.step in BC.DECISIONS:
				BC.step(self, f)
			elif _variant == L.RULESET and f.step in LR.STEPS:
				LR.step(self, f)
			elif _variant == V.HULAO and f.step in CV.CARD_STEPS:
				CV.clash_step(self, f)


func _finish_card_use(f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var effect := String(f.effect)
	if _native_batch02_tactics():
		if DivineCourt.shenzhu_end(self, f):
			return
		DivineRage.finish_card(self, f)
	if _native_v5() and (Restrict.finish_card(self, f) or Ledger.finish_card(self, f) or Cycle.finish_card(self, f)):
		return
	if _native_batch02_bingshi() and effect == "sha" and WeiYan.finish_sha(self, f):
		return
	if _native_batch02_advanced() and effect == "sha":
		YanYan.finish_sha(self, f)
	if _native_batch02_tactics():
		MouElite.take_finished_nanman(self, f)
	if _native_v3():
		NativeBattle.finish_card(self, f)
	if Shu.enabled(self) and Shu.end_nanman(self, f):
		return
	if _pc_junwei and effect == "sha" and JW.after_sha(self, f):
		return
	if _native_batch03() and (SPVitals.offer_finish(self, f) or SPStrike.after_card(self, f) or SPMomentum.equip_used(self, f) or SPCharge.after_card(self, f)):
		return
	if _native_batch03():
		Dress.finish(self, f)
		JiTrio.equip_finish(self, f)
	if effect == "wugu" and f.has("harvest_cards"):
		_close_harvest(f)
	if _native_batch04():Testimony4.capture(self,f)
	if f.get("delay_resolution", false) and effect != "shandian":
		_remove_judgment(target, int(f.material), "")
	else:
		# Materials of a single use reach discard together; counters are separate uses.
		if _native_batch05():Dong11.movement(self,true)
		# A transferred or recovered Lightning is no longer in ordering.
		for id: int in f.get("materials", [int(f.material)]):
			if not _native_batch03() or not SPTrial.redeem(self, f, id):
				_discard_ordered(id)
		if _native_batch05():Dong11.movement(self,false)
	for id: int in f.get("counters", []) + f.get("b11_spent_counters",[]):
		_discard_ordered(id)
	_frames.pop_back()
	if _native_batch05():
		Sima22.finished(self,f)
		Ben21.finished(self,f)
		Forecast20.finish(self,f)
		Zhou13.finished(self,f)
		Frontier11.after_card(self,f)
		Star10.finished(self,f)
		Xue5.finished(self,f)
		Ren5.finished(self,f)
		Wild7.finished(self,f)
		Pursuit8.finished(self,f)
	if _native_batch05() and not f.get("delay_resolution", false) and f.has("b5_declared_form"):
		Transforms5.scheduled(self, int(f.source), String(f.b5_declared_form), String(f.effect))
	if _native_batch04():Decree4.finished(self,f)
	if _native_batch04():Classics4.finished(self,f)
	if _native_batch04():Testimony4.finished(self,f)
	if _native_batch04():Slander4.finished(self,f)
	if _native_batch04():Orders4.finished(self,f)
	if _native_batch04():Gift4.finished(self,f)
	if _native_batch04():Deck4.finished(self,f)
	if _native_batch04() and effect=="sha":FieldCards4.finished(self,f)
	if _native_batch05() and effect=="sha":Van18.finished(self,f)
	if _native_batch04() and effect=="sha":Front4.finished(self,f)
	if _native_batch04() and effect=="sha":Sha4.finished(self,f)
	if _native_batch03():
		SPPhase.finish_card(self, f)
		SPKin.after_card(self, f)
		SPCharge.after_cleanup(self, f)
		SPSupply.note_card_finish(self, f)
		SPEdict.after_card(self, f)
		SPLinks.after_card(self, f)
		JiTrio.after_card(self, f)
	if _native_batch02_shi():
		ShiAttack.after_card(self, f)
	if (f.get("hero_jie_guose", false) or f.get("b17_mou_guose", false)) and _present(actor):
		_draw(actor, 1)
	if f.get("ec_extra_play", false):
		EC.continue_play(self, actor)
	if _native_batch02_routes():
		Tian.after_card(self, f)
		if not Guo.after_card(self, f):
			_native_route_after_sha(f)
	if _native_batch02_tactics():
		SunChen.after_card(self, f, _native_declared_targets(f))
		MouTong.after_card(self, f)
		if effect == "sha":
			MouMartial.finish_sha(self, f)
			MouElite.after_sha(self, f)
		MouArcher.finish_card(self, f)
		MouRenQi.after_card(self, f)
		if f.get("b27_ld_used", false) and _present(actor):
			_draw(actor, 1)

func _equip_ordered(actor: int, id: int, slot_override := "") -> void:
	var effect: String = _cards[id].type
	var slot: String = C.definition(effect).kind if slot_override.is_empty() else slot_override
	if _native_area_closed(actor, slot):
		_discard_ordered(id)
		return
	if (_advanced or _pc_junwei or _native_batch03()) and AE.reject_equip(self, actor, id, slot):
		return
	var previous_equip_count := SPMomentum.equip_count(self, actor) if _native_batch03() and _has_skill(actor, SPMomentum.QIN) else -1
	if previous_equip_count >= 0:
		_players[actor].b63_replacing_equip = true
	if _pc_relics:
		Rel.prepare_equip(self, actor, slot)
	var heal_after_equip := _discard_equipment(actor, slot, "replace", true)
	if not slot_override.is_empty() and int(_players[actor].get(slot, -1)) >= 0:
		_players[actor].erase("b63_replacing_equip")
		_discard_ordered(id)
		return
	if (_advanced or _native_batch03()) and AE.clear_for_vehicle(self, actor, effect):
		heal_after_equip = true
	_ordering.erase(id)
	_players[actor][slot] = id
	if previous_equip_count >= 0:
		_players[actor].erase("b63_replacing_equip")
		SPMomentum.equip_changed(self, actor, previous_equip_count)
	if _native_batch02_tactics():
		MouDeck.note_gain(self, actor, id)
	_settle_shown_material(id, &"equip", actor)
	if _native_batch04():Deck4.equipped(self,actor)
	_emit("equip", {"actor": actor, "card": effect})
	if _native_batch05():Mission8.equipped(self,actor)
	if heal_after_equip:
		_heal(actor, actor, "baiyin")
	if _pc_yongjian:
		Yongjian.on_equip(self, actor, id)
	if _advanced or _native_batch03():
		AE.on_equip(self, actor, id)


func _zone_choices(target: int, judgment: bool, discarder := -2) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var other := _players[target]
	if not other.hand.is_empty():
		options.append(_opt("hidden", -1, target))
	for slot in _equip_slots():
		var id := int(other.get(slot, -1))
		if (id >= 0 and (_variant != A.MYTH or AE.can_target_equipment(self, id))
				and not NativeCard.can_protect(self, target, discarder, slot)):
			var option := _opt("remove_" + slot, -1, target, _equipment(target, slot))
			# Equipment is face up. Keep the existing slot-based command token, but
			# native cohort-3 skill windows also need its physical ID (including card 0).
			# Hidden hand options above stay anonymous. Old replay revisions remain unchanged.
			if _native_batch03():
				option.card = id
			options.append(option)
	if judgment and _pc_delayed:
		for pending: Dictionary in other.judgment:
			options.append(_opt("remove_judgment", int(pending.id), target, _pending_effect(pending)))
	return options


func _can_dismantle(p: Dictionary) -> bool:
	if _variant == A.MYTH:
		return not _zone_choices(int(p.id), true).is_empty()
	return (not p.hand.is_empty() or _equip_slots().any(func(slot: String) -> bool: return int(p.get(slot, -1)) >= 0)
		or (_pc_delayed and not p.judgment.is_empty()))


func _remove_zone_card(target: int, op: Dictionary, reason: String, discarder := -2) -> int:
	match op.action:
		"hidden":
			var hand: Array = _players[target].hand
			var id := int(hand[_rng.pick(hand.size())])
			_discard_held(target, id, reason, false, false, discarder)
			return id
		"remove_judgment":
			_remove_judgment(target, int(op.card), reason + "_judge", discarder)
			return int(op.card)
		_:
			var slot := String(op.action).trim_prefix("remove_")
			if NativeCard.can_protect(self, target, discarder, slot):
				return -1
			var id := int(_players[target].get(slot, -1))
			_discard_equipment(target, slot, reason, false, discarder)
			return id


func _has_judgment(p: Dictionary, effect: String) -> bool:
	return p.judgment.any(func(item: Dictionary) -> bool: return _pending_effect(item) == effect)


func _pending_effect(entry: Dictionary) -> String:
	return entry.get("effect", _cards[int(entry.id)].type)


func _judgment_face(id: int, effect: String) -> Dictionary:
	var face := _public_card(id)
	if face.type != effect:
		face.type = effect
		face.erase("nature")
	return face


func _can_place_judgment(actor: int, other: Dictionary, effect: String, ignore_distance := false) -> bool:
	var seat := int(other.id)
	if not _present(seat) or _has_judgment(other, effect) or _native_area_closed(seat, "judgment"):
		return false
	# ShanDian.lua:38–47 casts on self only, even with Qicai.
	if effect == "shandian":
		return seat == actor
	if seat == actor or (_native_hero_rules and NativeHero.blocks_target(self, seat, effect)):
		return false
	# The client checks seat distance, not attack range (including weapons).
	# GamePlayRuleLogic.lua:881–884 bypasses it for standard Qicai.
	var reach := int(C.DELAYED[effect].range)
	return (ignore_distance or reach == 0 or (_native_batch04() and Round4.hunt_range(self,actor,seat)) or _native_sp_unrestricted(actor, seat, effect) or (_native_batch02_tactics() and (MouMartial.range_exempt(self, actor, seat, effect) or DivineCourt.unlimited(self, actor, seat))) or _has_qicai(actor) or Restrict.long_trick(self, actor, seat) or _distance(actor, seat) <= reach
		or (_native_hero_rules and effect == "bingliang" and NativeHero.supply_reaches(self, actor, seat))
		or (_native_batch03() and ShanJia.no_distance(self, actor)) or NativeCard.first_unlimited_distance(self, actor))


func _has_qicai(actor: int) -> bool:
	if _native_batch02_tactics() and _has_skill(actor, MouRenQi.QI):
		return true
	if _native_v4() and _has_skill(actor, "jie_qicai"):
		return true
	if _pcgz or _native_hero_rules or _variant == MA.SKILL_RULESET:
		return _has_skill(actor, "qicai")
	# Legacy identity binds Qicai to the portrait; the previous .1 card lab did not enable it.
	return _variant not in MA.RULESETS and _players[actor].hero == "huangyueying"


func _attach_judgment(actor: int, target: int, material: int, effect: String, no_response := false) -> void:
	_ordering.erase(material)
	var entry := {"id": material, "source": actor}
	if no_response:
		entry.v4_no_response = true
	if effect != _cards[material].type:
		entry.effect = effect
	_players[target].judgment.append(entry)
	_settle_shown_material(material, &"judge", target)
	_emit("judgment_attach", {"actor": actor, "target": target, "card": effect,
		"shown": _judgment_face(material, effect)})


func _judge_delayed(seat: int, material: int, effect: String, committed := -2, taken := false) -> void:
	var result := _pop_draw() if committed == -2 else committed
	if result < 0:
		_emit("judge_empty", {"actor": seat, "card": effect, "trick": _judgment_face(material, effect)})
		return
	var face := Wu.face(self, seat, result, true)
	var profile: Dictionary = C.DELAYED[effect]
	var skip: bool = face.suit != profile.safe_suit
	if skip:
		if profile.skip_phase == "draw":
			_skip_draw = true
		else:
			_skip_play = true
	if not taken:
		_to_discard(result, String(face.suit))
	_emit("judge", {"actor": seat, "shown": face, "effect": effect, "effective": skip,
		"red": C.is_red(face.suit), "trick": _judgment_face(material, effect)})


func _judge_lightning(seat: int, material: int, committed := -2, taken := false) -> void:
	var result := _pop_draw() if committed == -2 else committed
	var trick := _public_card(material)
	if result < 0:
		var next := _next_lightning_seat(seat)
		_emit("judge_empty", {"actor": seat, "card": "shandian", "trick": trick, "next_seat": next})
		_transfer_lightning(seat, material, next)
		return
	var face := Wu.face(self, seat, result, true)
	var hit: bool = face.suit == "spade" and int(face.rank) >= 2 and int(face.rank) <= 9
	var judged := {"actor": seat, "shown": face, "effect": "shandian", "effective": hit,
		"red": C.is_red(face.suit), "trick": trick}
	if not taken:
		_to_discard(result, String(face.suit))
	if hit:
		_emit("judge", judged)
		# Judgment material is already discarded. Move the damage card into
		# ordering before HP/peaches so Jianxiong can take the correct card.
		var entry := _detach_judgment(seat, material)
		assert(not entry.is_empty())
		_ordering.append(material)
		_new_frame("damage", {"source": -1, "target": seat, "material": material,
			"effect": "shandian", "amount": 3, "nature": "thunder"})
	else:
		var next := _next_lightning_seat(seat)
		judged.next_seat = next
		_emit("judge", judged)
		_transfer_lightning(seat, material, next)


func _next_lightning_seat(seat: int) -> int:
	for offset in range(1, _seat_count):
		var next := _seat_offset(seat, offset)
		if _present(next) and not _has_judgment(_players[next], "shandian") and not _native_area_closed(next, "judgment"):
			return next
	# All other living seats are occupied: retain it for a later turn.
	return seat


func _transfer_lightning(seat: int, id: int, next: int) -> void:
	var entry := _detach_judgment(seat, id)
	assert(not entry.is_empty())
	if next == seat:
		entry.after_turn = _turn
	else:
		entry.erase("after_turn")
	_players[next].judgment.append(entry)
	_emit("judgment_transfer", {"actor": seat, "target": next, "card": "shandian", "shown": _public_card(id)})


func _detach_judgment(seat: int, id: int) -> Dictionary:
	var zone: Array = _players[seat].judgment
	for i in zone.size():
		if int(zone[i].id) == id:
			if _native_batch04():Records4.left(self,seat,id,false)
			var entry: Dictionary = zone.pop_at(i)
			if _native_batch05():Command6.lost(self,seat)
			if _native_batch05():Fields18.lost(self,seat)
			if _native_batch02_tactics():
				Deng.note_loss(self, seat, id)
				ChenQun.note_loss(self, seat)
				MouDeck.note_loss(self, seat, id, true)
				MouFlow.note_loss(self, seat, id, true)
				MouPhases.leave_card(self, seat, id)
			ShuFlow.note_loss(self, seat)
			if _variant == A.MYTH:
				AE.on_loss(self, seat)
			return entry
	return {}


func _remove_judgment(seat: int, id: int, reason: String, discarder := -1) -> void:
	var entry := _detach_judgment(seat, id)
	if entry.is_empty():
		return
	_to_discard(id)
	if _native_batch05() and not reason.is_empty():
		Conduct6.discarded(self,seat,id,reason,discarder)
		if id in _discard:Drill6.discarded(self,seat,_public_card(id),reason,discarder)
	if _native_batch04() and FieldCards4._is_loss(reason):FieldCards4.petals(self,seat,id,String(_cards[id].suit))
	if _native_batch04():Classics4.board(self,seat,id)
	if _native_batch02_tactics() and discarder == seat:
		MouBonds.note_discard(self, seat, id)
	# Keep the original use route; it may still be in public history.
	if not reason.is_empty():
		_emit("discard", {"actor": seat, "card": _pending_effect(entry), "shown": _public_card(id), "reason": reason})


func _reveal_harvest(f: Dictionary) -> void:
	assert(_harvest.is_empty())
	if _pc_card_rules and _deck.size() + _discard.size() < f.targets.size():
		# A partial reveal cannot start distributing cards. Don't consume the
		# remaining faces or shuffle when the required count cannot be met.
		_emit("harvest_short", {"actor": f.source, "card": "wugu", "amount": f.targets.size()})
		f.step = "finish"
		return
	if _native_batch03() and not _harvest.is_empty():
		f.b89_previous_harvest = _harvest.duplicate()
		_harvest.clear()
	var revealed: Array[Dictionary] = []
	for _seat in f.targets:
		var id := _pop_draw()
		if id < 0:
			break
		_harvest.append(id)
		revealed.append(_public_card(id))
	f.harvest_cards = _harvest.duplicate()
	f.harvest_picks = {}
	f.harvest_blocked = []
	f.step = "next_target"
	_emit("harvest_reveal", {"actor": f.source, "cards": revealed})


func _take_harvest(f: Dictionary, actor: int, id: int, automatic: bool) -> void:
	assert(_harvest.has(id) and actor == int(f.target))
	_harvest.erase(id)
	_gain_hand(actor, id)
	f.harvest_picks[id] = actor
	_emit("harvest_take", {"actor": actor, "shown": _public_card(id), "automatic": automatic})
	CV.after_gain(self, actor, 1)
	f.step = "next_target"


func _close_harvest(f: Dictionary) -> void:
	_emit("harvest_end", {"actor": f.source, "frame": f.id, "leftovers": _harvest.duplicate()})
	for id: int in _harvest:
		_to_discard(id)
	_harvest.clear()
	if f.has("b89_previous_harvest"):
		_harvest.assign(f.b89_previous_harvest)
		f.erase("b89_previous_harvest")


func _begin_counter(f: Dictionary) -> void:
	if _native_batch05():Xue5.close_counters(self,f)
	if _native_batch04():f.erase("sp4_counter_liedu")
	f.step = "resolve" if f.get("v4_no_response", false) or (_native_batch03() and (SPEdict.counters_forbidden(self, f) or SPView.uncounterable(self, f))) else "counter"
	f.cursor = 0
	f.negated = false
	f.counters = []
	f.erase("b11_last_counter")
	if _pc_guozhan:
		f.erase("gz_counter_targets")


func _after_card_target(f: Dictionary) -> String:
	if f.has("sha_targets"):
		return "sha_next"
	return "next_target" if f.has("targets") else "finish"


func _jizhi_step(f: Dictionary) -> void:
	_open("jizhi", int(f.source), [_opt("invoke"), _opt("pass")], f)


func _damage_step(f: Dictionary) -> void:
	# Virtual damage is an after-damage event; it has no pre-damage transfer or HP payment.
	if _native_batch05() and f.step=="start" and f.get("b4_unreal",false):
		if _present(int(f.target)):_record_damage_outcome(f,int(f.source),int(f.target),int(f.amount),0,true)
		else:_frames.pop_back()
		return
	if _native_batch05() and f.step=="start":
		Jewels9.redirect(self,f)
		if Wen9.prevents(self,f):return
	if _native_batch04() and f.step=="start":Records4.blame(self,f)
	var source := int(f.source)
	var target := int(f.target)
	if _native_batch05() and f.step=="start" and Command6.before_damage(self,f,source,target):return
	if (_pc_yongjian or _pc_guozhan or not _variant.is_empty()) and not _present(target) and f.step in ["start", "damage_apply"]:
		_frames.pop_back()
		return
	match f.step:
		"b5_she_resume":
			_finish_damage_hp(f,source,target,int(f.b5_she_amount))
		"b5_zhi_prevented":
			_emit("damage_prevented", {"actor":source,"target":target,"card":f.effect,"skill":f.b5_prevent_key})
			_frames.pop_back()
		"b5_hui_prevented":
			_emit("damage_prevented", {"actor":source,"target":target,"card":f.effect,"skill":Court5.HUI})
			_frames.pop_back()
		"b4_feili_prevented":
			_emit("damage_prevented",{"actor":source,"target":target,"card":f.effect,"skill":Slander4.FEI})
			_frames.pop_back()
		"b4_stupa_prevented":
			_emit("damage_prevented",{"actor":source,"target":target,"card":f.effect,"skill":Stupa4.FU,
				"preventer":target,"skill_label":"浮图"})
			_frames.pop_back()
		"b4_jin_resume":
			_finish_damage_hp(f,source,target,int(f.b4_jin_amount))
		"b4_jin_prevented":
			_emit("damage_prevented",{"actor":source,"target":target,"card":f.effect,"skill":f.get("b4_jin_reason",Design4.JIN)})
			_frames.pop_back()
		"b4_jishan_resume":
			_finish_damage_hp(f,source,target,int(f.sp4_ji_amount))
		"yj_sword_heal":
			_heal(source, source, "yitianjian")
			_complete_damage(f)
		"start":
			if _native_batch04() and f.get("b4_unreal",false):
				_record_damage_outcome(f,source,target,int(f.amount),0,true)
				return
			if _native_batch05() and Martial13.outgoing(self,f):return
			if _native_batch04() and Seal4.unarmoured(self,f):return
			if _native_batch04() and Gold4.prevent(self,f):return
			if _native_batch04() and Counsel4.replace_damage(self,f):return
			if _native_batch04() and YJHand.prevent_trick(self, f):
				return
			if _native_batch03() and f.get("b67_hong_prevented", false):
				_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": SPLegacy.HY})
				_frames.pop_back()
				return
			if _native_batch03() and SPLegacy.damage_source(self, f):
				return
			if (_native_batch03() and not f.get("b60_guarded", false)
					and (SPWard.damage_open(self, f) or SPTalisman.before_damage(self, f) or SPRaid.before_damage(self, f))):
				return
			if _native_batch02_tactics():
				Tempest.damage_out(self, f)
			if _native_batch02_tactics() and DivineCourt.pinghe(self, f, target):
				return
			if _native_batch02_tactics() and _present(target) and Divine.fog_prevents(self, f):
				_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": Divine.FOG})
				_frames.pop_back()
				return
			if _native_batch02_tactics() and _present(target) and MouStrategy.prevents(self, target):
				_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": MouStrategy.ZHI})
				_frames.pop_back()
				return
			if _native_batch02_routes() and Zhang.prevent_hit(self, f):
				return
			if _native_batch04():Decree4.incoming(self,f)
			if _native_batch04():Stupa4.outgoing(self,f)
			if _native_batch04():Mobil4.outgoing(self,f)
			if _native_batch05():Strat4.boost_jie(self, f)
			if _native_batch04():Sha4.outgoing(self,f)
			if _native_batch04() and Strat4.outgoing(self,f):return
			if _native_batch04() and War4.incoming(self,f):return
			if _native_batch04():Handplay4.on_fire(self,f)
			var redirected := bool(f.get("hero_damage_transfer", false))
			if _native_hero_rules and not redirected:
				NativeHero.boost_damage(self, f)
			if _native_batch02_bingshi() and not redirected:
				WeiYan.boost_damage(self, f)
			if _native_batch02_tactics() and not redirected:
				Diplomacy.tiger(self, f)
				Divine.wind_adds(self, f)
				MouStrike.boost_damage(self, f)
				Zhong.boost_sha(self, f)
				SunChen.boost(self, f)
			if WeiRules.enabled(self):
				WeiRules.luoyi_damage(self, f)
			if _native_batch03():
				SPStrike.boost_damage(self, f, redirected)
				if not f.get("b60_guarded", false):
					SPVitals.boost_damage(self, f)
					SPTempo.adjust_damage(self, f)
					SPMomentum.boost(self, f)
			if redirected or not _pc_military or not Gear.start_damage(self, f):
				_apply_damage(f, source, target)
		"damage_apply":
			_apply_damage(f, source, target)
		"b29_tian_resume":
			_native_damage_ready(f, source, target, int(f.b29_damage_amount))
		"b22_city_resume":
			if int(f.amount) > 0:
				_native_damage_ready(f, source, target, int(f.amount))
			else:
				_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": MouZhuge.CITY})
				_frames.pop_back()
		"b16_damage_resume", "hero_damage_commit":
			_native_damage_ready(f, source, target, int(f.amount))
		"b9_damage_resume":
			_native_damage_ready(f, source, target, int(f.get("b8_bi_amount", f.get("b9_damage_amount", f.get("amount", 1)))))
		"b80_pre_commit":
			_sp_trial_damage(f, source, target)
		"b69_commit_hp":
			_finish_damage_hp(f, source, target, int(f.amount))
		"b5_damage_ready":
			if not Lu.offer_frost(self, f):
				if _native_batch03():
					f.amount = int(f.b5_damage_amount)
					f.step = "b80_pre_commit"
					_sp_trial_damage(f, source, target)
				else:
					_commit_damage(f, source, target, int(f.b5_damage_amount))
		"wu_damage":
			_commit_damage(f, source, target, int(f.amount))
		"qun_damage_resume":
			_country_damage_ready(f, source, target)
		"ice_pick":
			Gear.damage_step(self, f)
		"ae_banner":
			AE.banner_step(self, f)
		"gz_sanjian_done", "gz_feilong_done", "cv_after_done", "pcgz_damage_after", "native_v3_after":
			_complete_damage(f)
		"after":
			if _pcgz:
				if not Practice.offer_damaged_skills(self, f, target):
					_complete_damage(f)
			elif _native_batch02_tactics() and _present(target) and (MouGovern.after_damage(self, f) or MouXunYu.after_damage(self, f)):
				return
			elif _players[target].alive and _has_skill(target, "jianxiong") and not _pending_damage_materials(f).is_empty():
				_open("jianxiong", target, [_opt("invoke"), _opt("pass")], f)
			elif _native_hero_rules and _players[target].alive and _has_skill(target, "jie_jianxiong"):
				_open("jianxiong", target, [_opt("invoke", -1, -1, "jie_jianxiong", "jie_jianxiong"), _opt("pass")], f)
			elif _pc_skills and Skills.open_feedback(self, f):
				return
			elif _native_hero_rules and NativeHero.after_damaged(self, f):
				return
			elif _native_v3() and (NativeBattle.offer_damaged(self, f) or NativeReaction.offer_fangzhu(self, f)):
				return
			else:
				_complete_damage(f)
		"chain_scan":
			# Scan in turn order starting with the current turn seat, not
			# the original recipient. Do not freeze the alive/linked set.
			while int(f.chain_cursor) < _seat_count:
				var seat := _seat_offset(_active, int(f.chain_cursor))
				f.chain_cursor += 1
				if seat == target or not _present(seat) or not _players[seat].linked:
					continue
				var transmission := {"source": source, "target": seat, "effect": f.effect,
					"material": f.material, "nature": f.nature, "amount": int(f.get("amount", 1)) + int(f.get("b9_chain_bonus", 0)),
					"chain_from": target}
				if f.has("materials"):
					transmission.materials = f.materials
				if _native_batch03() and f.has("b81_origin_card"):
					transmission.b81_origin_card = f.b81_origin_card
				if _native_hero_rules and f.has("hero_red_sha"):
					transmission.hero_red_sha = f.hero_red_sha
				if f.get("b27_pao", false):
					transmission.b27_pao = true
				if _native_batch02_tactics() and f.has("wine_boost") and _has_skill(seat, MouMartial.JIN):
					transmission.b26_chain_wine = int(f.wine_boost) > 0
				if _native_batch05() and f.has("j18_wines"):transmission.j18_wines=f.j18_wines
				if _native_batch04() and f.has("sp4_sha_ref"):transmission.sp4_sha_ref=f.sp4_sha_ref
				_new_frame("damage", transmission)
				return
			if _native_batch02_tactics():
				Campaign.relink(self, target, f)
			_frames.pop_back()


func _apply_damage(f: Dictionary, source: int, target: int) -> void:
	if _native_batch05() and Sima22.boost(self,f):return
	if _native_batch05() and Min12.damage(self,f):return
	if _native_batch05() and Frontier11.take_before(self,f):return
	if _native_batch05() and Star10.damage(self,f):return
	if _native_batch05() and Court5.incoming(self, f):return
	if (_variant == A.SIEGE or _native_batch03()) and AE.offer_boost(self, f, source):
		return
	if _native_batch02_tactics() and MouGovern.damage_in(self, f):
		f.step = "damage_apply"
		return
	if _native_batch04() and YJField.outgoing(self, f):
		f.step="damage_apply"
		return
	if _native_batch04() and Omens4.modify_damage(self, f):
		return
	var amount := int(f.get("amount", 1))
	if _pc_military and not (_pc_shibei and f.get("sb_mirror_asked", false)) and not f.get("ae_guard_seen", false):
		amount = Gear.adjusted_damage(self, f, amount)
		if _pc_yongjian:
			amount = Yongjian.add_armor_damage(self, f, amount)
		f.amount = amount
	if (_advanced or _pc_junwei or (_native_batch03() and _equipment(target, "weapon") == A.SHOUYU)) and AE.guard_damage(self, f, target):
		return
	amount = int(f.get("amount", amount))
	if _pc_relics and Rel.prevent_damage(self, f, target):
		_frames.pop_back()
		return
	if _native_batch02_tactics() and MouDaobing.armor_prevents(self, f):
		return
	if _pc_shibei and Sb.start_damage_window(self, f, target, amount):
		return
	if _variant in MA.RULESETS:
		amount = Mid.reduce_damage(self, target, amount)
		f.amount = amount
		if amount == 0:
			_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "reason": Mid.GUARD})
			_frames.pop_back()
			return
	if Qun.enabled(self):
		if QunBattle.before_damage(self, f):
			return
		_country_damage_ready(f, source, target)
	else:
		_country_damage_ready(f, source, target, amount)


func _country_damage_ready(f: Dictionary, source: int, target: int, amount := -1) -> void:
	if Wu.enabled(self):
		f.step = "wu_damage"
		if Wu.offer_tianxiang(self, f):
			return
	if _native_batch02() and Second.shixin(self, f):
		return
	if _native_batch02_board() and SecondBoard.offer_tianxiang(self, f):
		return
	if _native_v4() and NativeTurn.prevents_damage(self, f):
		return
	if _native_v3() and NativeBattle.before_damage(self, f):
		return
	if _native_hero_rules and NativeHero.before_damage(self, f):
		return
	var resolved := int(f.amount) if amount < 0 else amount
	if _native_batch02_tactics() and MouDaobing.offer_prevent(self, f, resolved):
		return
	_native_damage_ready(f, source, target, resolved)


func _native_damage_ready(f: Dictionary, source: int, target: int, final_amount: int) -> void:
	if _native_batch02_tactics() and (MouZhuge.damage_window(self, f, final_amount) or MouMarks.damage_window(self, f, final_amount)):
		return
	if _native_batch02_tactics():
		f.step = "b9_damage_resume"
		if f.effect == "sha" and not f.has("b9_damage_amount"):
			f.b8_bi_amount = final_amount
			if Cheng.reduce(self, f):
				return
			final_amount = int(f.b8_bi_amount)
			if final_amount <= 0:
				_emit("damage_prevented", {"actor": source, "target": target, "card": "sha", "skill": Cheng.BI})
				_frames.pop_back()
				return
		f.b9_damage_amount = MouMartial.wine_damage(self, f, int(f.get("b9_damage_amount", final_amount)))
		if _native_batch05() and not f.get("j18_wine_applied",false):
			f.j18_wine_applied=true
			f.b9_damage_amount=Van18.wine_damage(self,f,int(f.b9_damage_amount))
			if int(f.b9_damage_amount)==0 and f.get("j18_sober",false):
				_emit("damage_prevented",{"actor":source,"target":target,"card":"sha","skill":Van18.JIN})
				_frames.pop_back();return
		if Zhou.fire_defense(self, f):
			return
		final_amount = int(f.b9_damage_amount)
		f.amount = final_amount
	if _native_batch02_bingshi() and Lu.offer_frost(self, f):
		f.b5_damage_amount = final_amount
		f.step = "b5_damage_ready"
		return
	if _native_batch03() and final_amount > 0:
		f.amount = final_amount
		f.step = "b80_pre_commit"
		_sp_trial_damage(f, source, target)
		return
	_commit_damage(f, source, target, final_amount)


func _sp_trial_damage(f: Dictionary, source: int, target: int) -> void:
	if not _present(target):
		_frames.pop_back()
		return
	if SPTrial.before_damage(self, f) or SPCharge.before_damage(self, f) or (int(f.b80_jie_points) > 0 and Foundry.before_damage(self, f)):
		return
	var amount := int(f.b80_jie_points)
	if amount <= 0:
		_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": String(f.get("b85_preventer", SPTrial.JIE))})
		_frames.pop_back()
		return
	f.amount = amount
	_commit_damage(f, source, target, amount)


func _commit_damage(f: Dictionary, source: int, target: int, amount: int) -> void:
	if _native_batch02_tactics() and amount > 1 and not f.get("ignore_armor", false) and _effect_armor(target) == C.JX_LION:
		Ledger.skill(self, target, C.JX_LION)
		amount = 1
		f.amount = amount
	if _native_batch02_tactics() and Tempest.prevent(self, f, target, amount):
		return
	if _native_batch02_tactics() and amount > 0:
		var reduced := Diplomacy.bear(self, target, amount)
		if reduced <= 0:
			_emit("damage_prevented", {"actor": source, "target": target, "card": f.effect, "skill": Diplomacy.WU})
			_frames.pop_back()
			return
		if reduced < amount:
			amount = reduced
			f.amount = reduced
	if _native_batch02_tactics() and amount > 0 and MouMartial.prevent_lethal(self, f, amount):
		_frames.pop_back()
		return
	if _native_batch03():
		f.amount = amount
		f.step = "b69_commit_hp"
	_finish_damage_hp(f, source, target, amount)


func _finish_damage_hp(f: Dictionary, source: int, target: int, amount: int) -> void:
	if _native_batch03():
		if not _present(target):
			_frames.pop_back()
			return
		if _native_batch05() and amount > 0 and (Household19.prevent(self,f,amount) or Council19.prevent(self,f,amount) or Advisers5.prevents(self,f) or Life5.prevents(self,f) or Gifts5.prevents(self,f,amount)):return
		if _native_batch04() and (Slander4.prevent(self,f,amount) or Stupa4.prevent(self,f,amount) or Design4.prevent(self,f,amount) or Letter4.prevent(self,f,amount) or Mission4.prevent(self,f,amount) or Judges4.prevent(self,f,amount) or Sha4.prevent(self,f,amount)):return
		if _native_batch04() and SPFour.protect(self, f, target, amount):
			return
		if (SPLegacy.prevent(self, f, amount) or SPWard.incoming(self, f, amount) or SPChambers.prevent(self, f, amount)
				or SPParcel.prevent(self, f, amount) or SPAccord.protect(self, f, amount) or SPField.prevent(self, f, amount)):
			return
	# Decide before deducting HP, and preserve this through rescue,
	# death and Jianxiong. Not shared with v11 or ordinary damage.
	if (_native_batch02() and source >= 0 and _present(source) and _has_skill(source, "jie_kuanggu")
			and _distance(source, target) <= 1):
		f.b2_kuanggu_left = amount
	if _pc_chain and f.get("nature") in ["fire", "thunder"] and _players[target].linked:
		f.linked_hit = true
	if _native_batch02_bingshi():
		WeiYan.commit_damage(self, f, source, target)
	var absorbed := Shi.absorb(self, target, amount) if _native_batch02_shi() else 0
	if _native_batch02_tactics() and absorbed > 0 and int(_players[target].get("b4_shield", 0)) == 0:
		f.b12_lost_shield = absorbed
	_players[target].hp = int(_players[target].hp) - (amount - absorbed)
	if _native_batch03():
		SPCharge.committed(self, f)
		SPSchemes.landed(self, f, amount - absorbed)
	_record_damage_outcome(f,source,target,amount,absorbed,false)


func _record_damage_outcome(f:Dictionary,source:int,target:int,amount:int,absorbed:int,unreal:bool)->void:
	if _native_batch05() and amount>0 and not unreal:
		Sima22.committed(self,f)
		Ben21.landed(self,f)
	var event := {"actor": source, "target": target, "amount": amount, "card": f.effect}
	if unreal:
		event.virtual_damage=true
		event.hp_loss=0
	if absorbed > 0:
		event.shield_absorbed = absorbed
		event.hp_loss = amount - absorbed
	if f.has("nature"):
		event.nature = f.nature
	if f.has("wine_boost"):
		event.wine_boost = f.wine_boost
	if f.get("wei_luoyi", false) or f.get("hero_luoyi", false):
		event.luoyi_bonus = 1
	if _pc_military:
		event.military = true
	if f.has("chain_from"):
		event.chain_from = f.chain_from
	if f.get("b44_yuli_done", false) and not unreal and amount > absorbed and Tempest.native_portrait(self, source):
		# Retain the origin on the committed HP event, not the earlier skill announcement.
		event.native_animation_spell_id = 1598
	if _native_v5() and f.has("wusheng_spell_id") and not f.has("chain_from"):
		# Presentation-facing provenance, not a new combat rule.
		event.native_use_spell_id = int(f.wusheng_spell_id)
	if _native_batch04():
		f.sp4_damage_committed = amount
		if _native_batch05() and amount > 0:
			# 矢北 counts received damage, not how many times the skill was enabled.
			# Bind this exact frame before any listener can push a different one onto the stack.
			f.yj4_first_hit = int(_players[target].get("yj4_hit_turn", -1)) != _turn
			_players[target].yj4_hit_turn = _turn
			if _has_skill(target,Hand16.YAO):f.j16_yao_amount=amount
			if not unreal:Plans17.damage(self,source,target,amount)
			Advisers5.committed(self,f,source,target)
			Frontier11.committed(self,f,source,target,unreal)
			Jewels9.committed(self,f)
			Vanguard7.committed(self,f)
			Wild7.committed(self,f)
			Oath5.committed(self,f,source,target,amount)
		Commission4.committed(self,f,amount)
		Merit4.committed(self,f,amount)
		Orders4.committed(self,f,amount)
		Round4.committed(self,f,amount)
		Decree4.committed(self,f,amount)
		Challenge4.committed(self,f,amount)
		War4.committed(self,f)
		Sha4.committed(self,f,amount)
	if amount>0 and f.has("b34_sect"):
		var sect_spell:=int(f.b34_sect)
		_form_cue(int(f.source),sect_spell,sect_spell-1443)
	_emit("damage", event)
	if _native_batch05() and amount>0:
		Front12.committed(self,source,target)
		if not unreal:Zhou13.damage(self,target,amount)
		if not unreal:
			Cao15.damage(self,source,target,amount);FieldCards4.cheng_damage(self,source,target,amount)
	if _native_batch02_tactics():
		Campaign.committed(self, source, target, amount)
		DivineCourt.damage_committed(self, target)
		DivineAwake.hurt(self, target)
		Divine.damage_committed(self, f, source, target, amount)
		DivineRage.damage_committed(self, f, source, target, amount)
		SunChen.damage_landed(self, f)
		MouTong.mark_damage(self, f)
		MouStrategy.damage_landed(self, target)
	if _native_batch02_routes():
		Guo.dealt(self, f)
	if _native_v3():
		NativeBattle.note_hit(self, f)
		NativeReaction.note_drunk_damage(self, f)
	f.step = "after"
	if _native_hero_rules and source >= 0 and _present(source) and _has_skill(source, "kuanggu"):
		f.hero_kuanggu = _distance(source, target) <= 1
	if _pcgz:
		f.pcgz_near_damage = source >= 0 and source != target and _present(source) and _distance(source, target) <= 1
	if _variant in MA.RULESETS:
		Mid.damaged(self, target)
	if not unreal and int(_players[target].hp) <= 0:
		if _native_batch03():
			SPGrant.note_dying(self, f, source, target)
		_emit("dying", {"actor": target, "source": source})
		if _variant in MA.RULESETS and Mid.recover_dying(self, target):
			return
		_new_frame("rescue", {"source": source, "target": target, "cursor": 0, "origin": _active})


func _pending_damage_materials(f: Dictionary) -> Array:
	var materials: Array = f.get("materials", [int(f.material)])
	return materials.filter(func(id: int) -> bool: return _ordering.has(id))


func _complete_damage(f: Dictionary) -> void:
	if _native_batch05():Sima22.damaged(self,f)
	if _native_batch04() and int(f.get("sp4_damage_committed", 0)) > 0:
		if _native_batch05() and (Fields18.damaged(self,f) or Van18.damaged(self,f)):
			f.step="native_v3_after"
			return
		if _native_batch05():Battle17.damaged(self,f)
		if _native_batch05() and (Hand16.damaged(self,f) or Wen9.damaged(self,f) or Mission8.damaged(self,f) or Vanguard7.damaged(self,f) or Conduct6.damaged(self,f) or Oath5.damaged(self,f) or Ordinance5.damaged(self,f)):
			f.step = "native_v3_after"
			return
		Omens4.after_damage(self, f)
		SPFour.after_damage(self, f)
		if Book4.after_damage(self,f) or Commission4.after_damage(self,f) or Seal4.after_damage(self,f) or Design4.after_damage(self,f) or Records4.after_damage(self,f) or Round4.after_damage(self,f) or Decree4.after_damage(self,f) or FieldCards4.after_damage(self,f) or Front4.after_damage(self,f) or Rulers4.after_damage(self,f) or Gift4.damaged(self,f) or Strat4.after_damage(self,f) or War4.after_damage(self,f) or Judges4.after_damage(self,f) or Counsel4.damaged(self,f) or Sha4.after_damage(self,f) or YJHand.after_damage(self, f) or YJDraw.after_damage(self, f) or YJField.after_damage(self, f) or Bureau4.after_damage(self, f) or Piles4.after_damage(self,f):
			f.step = "native_v3_after"
			return
	if _native_batch03():
		SPWard.after_damage(self, f)
		SPKin.after_damage(self, f)
		SPTrial.after_damage(self, f)
		SPSchemes.after_damage(self, f)
	if _native_batch02_tactics():
		MouCrowd.after_damage(self, f)
		if MouCoop.after_damage(self, f) or MouMartial.after_damage(self, f) or MouDeck.after_damage(self, f) or MouStrike.after_damage(self, f) or Divine.damage_after(self, f) or Raiders.after_damage(self, f):
			f.step = "native_v3_after"
			return
		MouWei.on_damage(self, f)
		MouDaobing.on_damage(self, f)
		if MouTong.after_damage(self, f) or MouArmor.after_damage(self, f):
			return
	if _native_batch02() and Second.kuanggu(self, f):
		return
	if _native_batch02_shi() and Shi.on_damage(self, f):
		return
	if _native_batch02_bingshi() and (WeiYan.post_damage(self, f) or Yang.after_damage(self, f)):
		return
	if _native_batch02_routes() and Huang.after_damage(self, f):
		return
	if _native_batch02_sharing():
		Sun.after_damage(self, f)
		if Xin.offer_damage(self, f):
			return
	if _native_v5() and (Restrict.after_damage(self, f) or Ledger.on_damage(self, f) or Cycle.after_damage(self, f) or Avatar.after_damage(self, f)):
		f.step = "native_v3_after"
		return
	if _native_hero_rules:
		NativeHero.after_damage(self, f)
	if _native_v3() and (Pindian.offer_after_sha(self, f) or NativeReaction.after_damage(self, f)):
		f.step = "native_v3_after"
		return
	if _native_batch03() and (SPVitals.after_damage(self, f) or SPStrike.after_damage(self, f) or SPStock.after_damage(self, f)
			or SPBlood.after_damage(self, f) or SPJudge.after_damage(self, f) or SPTalisman.after_damage(self, f) or SPRaid.after_damage(self, f) or SPField.after_damage(self, f) or SPChambers.after_damage(self, f) or SPPolicy.after_damage(self, f) or SPLinks.after_damage(self, f) or SPEdict.after_damage(self, f) or SPTargets.after_damage(self, f) or SPRecon.after_damage(self, f) or SPPosts.after_damage(self, f) or SPPhase.after_damage(self, f) or SPGrant.after_damage(self, f) or SPCharge.after_damage(self, f) or JiTrio.after_damage(self, f)):
		f.step = "native_v3_after"
		return
	if _native_v4() and NativeCard.after_damage(self, f):
		f.step = "native_v3_after"
		return
	if Qun.enabled(self) and QunBattle.after_damage(self, f):
		return
	if Shu.enabled(self) and Shu.offer_lieren(self, f):
		return
	if _pcgz and Practice.offer_kuanggu(self, f):
		return
	if not _variant.is_empty() and not f.get("cv_after_done", false):
		f.cv_after_done = true
		f.step = "cv_after_done"
		if CV.after_damage(self, f) or ((_advanced or _pc_junwei) and AE.after_damage(self, f)):
			return
	if (_native_batch04() or _variant == E.GEAR or _variant in MA.RULESETS) and not f.get("ec_piliche_asked", false) and EC.offer_piliche(self, f):
		return
	if _pc_yongjian and Yongjian.sword_after_damage(self, f):
		return
	if _pc_relics and Rel.offer_feilong(self, f):
		return
	if _pc_guozhan and Country.offer_sanjian(self, f):
		return
	if f.get("linked_hit", false):
		var seat := int(f.target)
		if _players[seat].alive and not f.get("b9_keep_link", false) and (not _native_batch02_tactics() or not Campaign.unclinch(self, seat)):
			_set_linked(seat, false, "damage")
		# Propagated damage resolves normally but never starts another
		# propagation. _finish clears all frames if the match ended.
		if not f.has("chain_from"):
			f.step = "chain_scan"
			f.chain_cursor = 0
			return
	if _native_batch02_tactics():
		Campaign.relink(self, int(f.target), f)
	_frames.pop_back()


func _native_route_after_sha(f: Dictionary) -> void:
	Zhang.after_sha(self, f)


func _set_linked(seat: int, value: bool, reason: String, source := -1) -> void:
	if _present(seat) and _players[seat].linked != value:
		if value and _native_batch02_tactics() and _effect_armor(seat) == C.JX_RATTAN:
			Ledger.skill(self, seat, C.JX_RATTAN)
			return
		if value and _native_v5() and _has_skill(seat, "qianjie"):
			_emit("skill", {"actor": seat, "skill": "qianjie"})
			return
		if value and _pc_shibei and Sb.prevent_link(self, seat):
			_emit("skill", {"actor": seat, "skill": "gz_mingguang"})
			return
		_players[seat].linked = value
		var receipt := {"target": seat, "linked": value, "reason": reason}
		_native_tingwei_link_sources.erase(seat)
		if value and reason == Tempest.WEI and Tempest.native_portrait(self, source):
			_native_tingwei_link_sources[seat] = source
			receipt.actor = source
			receipt.native_animation_spell_id = 1599
		_emit("link_changed", receipt)


func _rescue_step(f: Dictionary) -> void:
	if _native_batch02_tactics() and _resume_mou_kanpo_reply(f):
		return
	var target := int(f.target)
	if _native_batch05() and (Household19.dying(self,f,target) or Life5.entering_dying(self,target) or Ren5.dying(self,f,target) or Life5.dying(self,f,target)):return
	if _native_batch04():
		Challenge4.dying(self,target)
		Bureau4.dying(self,f,target)
	if _native_batch04() and (Mobil4.dying(self,f,target) or Front4.dying(self,f,target) or Rulers4.dying(self,f,target) or YJSeal.dying(self, f, target) or YJDraw.dying(self, f, target)):
		return
	if _native_batch03() and int(_players[target].hp) <= 0:
		SPMomentum.dying(self, f)
		SPField.on_dying(self, target)
	if _native_batch02_tactics() and int(_players[target].hp) <= 0:
		Dragon.rescue(self, f, target, false)
		DivineCourt.dying(self, target)
	if (_native_batch03() and ((int(_players[target].hp) <= 0 and (SPAccord.dying(self, f) or SPLegacy.dying(self, f) or SPKin.dying(self, f))) or SPVitals.awake(self, target))):
		return
	if int(_players[target].hp) > 0:
		if _native_batch05() and (Command6.rescued(self,f,target) or Ordinance5.rescued(self,f,target)):return
		if _native_batch04() and Gate4.rescued(self,f,target):return
		if _native_batch03():
			SPKin.rescued(self, f)
		_frames.pop_back()
		if _native_batch04():Rulers4.settled(self,f)
		if _native_batch02_tactics():
			Dragon.rescue(self, f, target, true)
			MouElite.awoke(self, target)
		return
	if _native_batch02_tactics() and (MouElite.offer_zhiba(self, f) or MouDeck.dying(self, f) or MouJia.offer_wansha(self, f) or Tempest.dying(self, f, target) or Majun.dying(self, f, target)):
		return
	if _native_batch02_routes():
		var notice := int(f.get("b6_dying_notice", 0))
		while notice < _seat_count:
			var seat := _seat_offset(int(f.origin), notice)
			notice += 1
			f.b6_dying_notice = notice
			if not _present(seat):
				continue
			if seat == target:
				WeiYan.rescue_started(self, f)
				if Tian.dying(self, f):
					return
			elif Guo.rescue(self, f, seat):
				return
	elif _native_batch02_bingshi():
		WeiYan.rescue_started(self, f)
	if _native_v3() and NativeBattle.offer_rescue(self, f):
		return
	if _native_batch02_tactics() and MouShu.rescue(self, f):
		return
	if _native_hero_rules and NativeHero.offer_niepan(self, f):
		return
	if Qun.enabled(self) and QunBattle.prepare_rescue(self, f):
		return
	if Wu.enabled(self) and Wu.offer_buqu(self, f):
		return
	if Shu.enabled(self) and Shu.offer_rebirth(self, f):
		return
	if Qun.enabled(self) and QunBattle.offer_wansha(self, f):
		return
	if _native_committed_passive_rules() and not f.get("wansha_announced", false) and _active in range(_seat_count) and _present(_active) and _has_skill(_active, "wansha"):
		# Announce a real rescue lock once, regardless of anybody's private hand.
		for bystander in range(_seat_count):
			if bystander != _active and bystander != target and _present(bystander):
				f.wansha_announced = true
				Ledger.skill(self, _active, "wansha")
				break
	while int(f.cursor) < _seat_count:
		var seat := _seat_offset(int(f.origin), int(f.cursor))
		if _present(seat) and (not _pc_relics or Rel.can_save(self, seat)):
			var can_peach := (not Qun.enabled(self) or QunBattle.can_peach(self, seat, target)) and (
				not _native_batch02_advanced() or _native_target_allowed(seat, target, "tao"))
			var options: Array[Dictionary] = []
			if can_peach:
				options = _responses(seat, "tao", true, -1, true)
				_append_native_dao(options, seat, "tao", target, "rescue")
				if _native_batch03():
					SPTalisman.rescue_options(self, options, seat, target)
			if can_peach and _pcgz and int(_players[seat].pcgz_marks.gz_bond) > 0:
				options.append(_opt("pcgz_bond_peach", -1, target, "tao", "gz_bond"))
			# Jiu.lua:58–64. This answers the Peach request only for
			# the dying seat, before any check of active Wine quota.
			if _pc_wine and seat == target and (not _native_batch02_advanced() or _native_target_allowed(seat, target, "jiu")):
				options.append_array(_responses(seat, "jiu", true, -1, true))
				if _native_batch04():FieldCards4.wine_option(self,seat,true,options)
				_append_native_dao(options, seat, "jiu", seat, "rescue")
				if _variant in MA.RULESETS:
					options.append_array(_responses(seat, MA.LAUREL_WINE))
			if seat == target and _variant in [E.CHIZONG, E.QINGGUO]:
				options.append_array(_responses(seat, "ec_chizong" if _variant == E.CHIZONG else "ec_qingguo"))
			if not options.is_empty():
				options.append(_opt("pass"))
				_open("rescue", seat, options, f)
				return
		f.cursor += 1
	_frames.pop_back()
	if _native_batch04():Rulers4.settled(self,f)
	_kill(int(f.source), target)


func _apply(kind: String, actor: int, op: Dictionary) -> void:
	if _one!=null:
		if kind==Sup.ASK:
			Sup.input(self,actor,op)
			return
		if kind==DSkills.ASK:
			DSkills.input(self,actor,op,_frames.back())
			return
		if kind==DSkills.FLOOD_ASK:
			DSkills.flood_input(self,actor,op,_frames.back())
			return
		if kind=="play" and op.action==DSkills.PLAY:
			DSkills.mou(self,actor)
			return
	var action: String = op.action
	var id := int(op.card)
	if _native_batch04() and kind!=Testimony4.ASK and kind!="play" and op.get("skill","")==Testimony4.CI and not op.get("b4_ci_paid",false):
		Testimony4.open(self,actor,kind,op)
		return
	if _native_batch04() and action==Orders4.REPLY:
		Orders4.try_fei(self,actor,kind,_frames.back())
		return
	if _native_batch04() and kind=="rescue" and action==FieldCards4.PLAY:
		FieldCards4.wine(self,actor,true,String(op.skill))
		return
	if _native_084_skill_cast_rules() and action == Yu.DAO_COMMIT:
		Yu.commit_dao(self, actor, op, kind)
		return
	if _native_batch02_bingshi() and action == Yu.DAO:
		Yu.open_dao(self, actor, op, kind)
		return
	if action in [Bluff.BEGIN, Bluff.RESPONSE]:
		Bluff.begin(self, actor, kind, op)
		return
	if kind == YanYan.FACTION:
		YanYan.set_faction(self, actor, op)
		return
	if kind == Avatar.ASK:
		Avatar.apply(self, actor, op, _frames.back())
		return
	if kind == Bluff.ASK:
		Bluff.apply(self, actor, op, _frames.back())
		return
	if _pc_guozhan and kind in Country.DECISIONS:
		Country.apply(self, kind, actor, op)
		return
	if _pc_shibei and kind in Sb.DECISIONS:
		Sb.apply(self, kind, actor, op)
		return
	if _pc_relics and kind in Rel.DECISIONS:
		Rel.apply(self, kind, actor, op)
		return
	if kind == "opening_hand":
		if action == "redraw":
			var previous: Array = _players[actor].hand.duplicate()
			_players[actor].hand.clear()
			_opening_used += 1
			# Keep the just-returned hand out of this draw, including if the rest is reshuffled.
			# The public event contains only a count, never the old or new card identities.
			_emit("opening_redraw", {"actor": actor, "amount": previous.size()})
			_draw(actor, previous.size())
			_raw_discard_many(previous)
		else:
			_phase = "prepare"
		return
	if _native_hero_rules:
		if action == Lords.REQUEST:
			Lords.start_loan(self, actor, op, kind)
			return
		if action == Lords.GIFT:
			Lords.start_rende(self, actor, String(op.skill))
			return
		if kind == Lords.REPLY:
			Lords.apply_loan(self, actor, op, _frames.back())
			return
		if kind == Lords.RENDE:
			Lords.apply_rende(self, actor, op, _frames.back())
			return
	if _pc_military and action == "spear":
		Gear.start_spear(self, actor, kind, int(op.target))
		return
	if kind == Restrict.FORCED:
		if action == "pass":
			Restrict.luan_fail(self, _frames.back())
		else:
			Restrict.luan_answer(self, actor, int(op.target), op.get("materials", [id]), op.skill, -1, String(op.get("nature", "")))
		return
	if kind == NativeTurn.PROVOKE:
		NativeTurn.provoke_reply(self, actor, op, _frames.back())
		return
	if kind == "play":
		if _native_batch03() and SPView.pair(op):
			SPView.use_pair(self, actor, op, true)
			return
		if Dragon.pair(op):
			Dragon.use(self, actor, op, true)
			return
		if action == Second.PLAY:
			Second.begin_play(self, actor)
		elif action == Charge.PLAY:
			Charge.start_play(self, actor, int(op.target))
		elif action == Yu.GIFT:
			Yu.start_gift(self, actor)
		elif action == Yang.PLAY:
			Yang.start_play(self, actor)
		elif action == Lu.PLAY:
			Lu.start_play(self, actor)
		elif action == Tian.PLAY:
			Tian.start_play(self, actor)
		elif action == Lusu.PLAY:
			Lusu.start_play(self, actor)
		elif action == Sun.PLAY:
			Sun.start_play(self, actor)
		elif action == Xin.PLAY:
			Xin.start_play(self, actor, int(op.target))
		elif action == Huan.PLAY:
			Huan.start_play(self, actor, String(op.skill))
		elif action == Deng.PLAY:
			Deng.start_play(self, actor)
		elif action == Zhong.PLAY:
			Zhong.start_play(self, actor)
		elif action == SunChen.PLAY:
			SunChen.start_play(self, actor)
		elif action == MouStrategy.PLAY:
			MouStrategy.start_play(self, actor, String(op.skill))
		elif action == MouShu.PLAY:
			MouShu.start_play(self, actor)
		elif action == MouWei.PLAY:
			MouWei.start_play(self, actor, String(op.skill))
		elif action == MouArcher.PLAY:
			MouArcher.start_play(self, actor, int(op.target))
		elif action == MouArmor.PLAY:
			MouArmor.begin_play(self, actor, String(op.skill))
		elif action == MouDisclose.PLAY:
			MouDisclose.begin_play(self, actor)
		elif action == MouDisclose.DECLARE:
			MouDisclose.declare(self, actor, op)
		elif action == MouGovern.PLAY:
			MouGovern.begin_play(self, actor)
		elif action == MouRenQi.PLAY:
			MouRenQi.begin_play(self, actor, String(op.skill))
		elif action == MouDaobing.PLAY:
			MouDaobing.begin_play(self, actor)
		elif action == MouDaqiao.REMOVE:
			MouDaqiao.remove_judgment(self, actor, op)
		elif action == MouLiuBei.GIVE:
			MouLiuBei.begin_give(self, actor)
		elif action == MouYangWei.PLAY:
			MouYangWei.start(self, actor)
		elif action == MouXunYu.PLAY:
			MouXunYu.start(self, actor)
		elif action == MouZhuge.PLAY:
			MouZhuge.start_fire(self, actor, int(op.target))
		elif action == MouJiang.PLAY:
			MouJiang.start(self, actor)
		elif action == MouCrowd.PLAY:
			MouCrowd.start(self, actor, String(op.skill))
		elif action == MouMartial.PLAY:
			MouMartial.mark_xian(self, actor, int(op.target))
		elif action == Diplomacy.PLAY:
			Diplomacy.play(self, actor, op)
		elif action == Campaign.PLAY:
			Campaign.play(self, actor)
		elif action == Raiders.PLAY:
			Raiders.start(self, actor, int(op.target))
		elif action == Tempest.PLAY:
			Tempest.play(self, actor)
		elif action == ShanLi.PLAY:
			ShanLi.play(self, actor, String(op.skill))
		elif action == Wind.PLAY:
			Wind.play(self, actor)
		elif action == Book.PLAY:
			Book.play(self, actor)
		elif action == Majun.PLAY:
			Majun.play(self, actor, String(op.skill))
		elif action == ShanJia.PLAY:
			ShanJia.start(self, actor)
		elif action == SPStrike.PLAY:
			SPStrike.begin_play(self, actor, op)
		elif action == SPExchange.PLAY:
			SPExchange.begin_play(self, actor, op)
		elif action == SPContest.PLAY:
			SPContest.begin_play(self, actor, op)
		elif action == SPHand.PLAY:
			SPHand.begin_play(self, actor, op)
		elif action == SPBlood.PLAY:
			SPBlood.begin_play(self, actor)
		elif action == SPTempo.PLAY:
			SPTempo.begin_play(self, actor)
		elif action == SPJudge.PLAY:
			SPJudge.begin_play(self, actor, String(op.skill))
		elif action == SPRaid.PLAY:
			SPRaid.begin_play(self, actor, int(op.target))
		elif action == SPParcel.PLAY:
			SPParcel.begin_song(self, actor, int(op.target))
		elif action == SPMomentum.PLAY:
			SPMomentum.begin_play(self, actor)
		elif action == Letter4.PLAY:
			Letter4.open(self,actor,int(op.target))
		elif action == Testimony4.PLAY:
			Testimony4.open(self,actor,"play",op)
		elif action == Book4.PLAY:
			Book4.play(self,actor,op)
		elif action == Slander4.PLAY:
			Slander4.play(self,actor,op)
		elif action == Commission4.PLAY:
			Commission4.play(self,actor,op)
		elif action == Seal4.PLAY:
			Seal4.play(self,actor,op)
		elif action == Stupa4.PLAY:
			Stupa4.play(self,actor)
		elif action == Merit4.PLAY:
			Merit4.play(self,actor,op)
		elif action == Strings5.PLAY and _native_batch05():
			Strings5.F.start(self,Strings5.FRAME,actor,String(op.skill),"targets",{"seats":[],"price":[]})
		elif action == House5.PLAY and _native_batch05():
			House5.F.start(self,House5.FRAME,actor,String(op.skill),"zhong_show" if op.skill==House5.ZHONG else "wen_card")
		elif action == Phases5.PLAY and _native_batch05():
			Phases5.open(self, actor, op)
		elif action == Ordinance5.PLAY and _native_batch05():
			Ordinance5.F.start(self,Ordinance5.FRAME,actor,Ordinance5.FU,"fu_peer")
		elif action == Advisers5.PLAY and _native_batch05():
			Advisers5.open(self,actor,String(op.skill))
		elif action == Advisers5.JIAN_PAIR and _native_091_skill_cast_rules():
			Advisers5.set_jian_pair(self,actor,op.targets)
		elif _native_092_skill_cast_rules() and action in [Advisers5.WEIPO_DECLARE, Advisers5.WEIPO_PAY]:
			Advisers5.commit_weipo(self, actor, op)
		elif action == Star10.PLAY and _native_batch05():
			Star10.play(self,actor,op)
		elif action == Post9.PLAY and _native_batch05():
			Post9.play(self,actor,op)
		elif action==Fields18.PLAY and _native_batch05():
			Fields18.F.start(self,Fields18.FRAME,actor,Fields18.JUN,"cost",{"picked":[]})
		elif action==Plans17.PLAY and _native_batch05():
			Plans17.open(self,actor,String(op.skill))
		elif action==Hand16.PLAY and _native_batch05():
			Hand16.play(self,actor,String(op.skill))
		elif action == Cao15.PLAY and _native_batch05():
			Cao15.play(self,actor,op)
		elif action == Jewels9.PLAY and _native_batch05():
			Jewels9.play(self,actor,op)
		elif action == Fa11.PLAY and _native_batch05():
			Fa11.play(self,actor)
		elif action == Martial13.PLAY and _native_batch05():
			Martial13.begin(self,actor)
		elif action == Front12.PLAY and _native_batch05():
			Front12.play(self,actor,op)
		elif action == Min12.PLAY and _native_batch05():
			Min12.play(self,actor)
		elif action == Frontier11.PLAY and _native_batch05():
			Frontier11.play(self,actor,op)
		elif action == Wen9.PLAY and _native_batch05():
			Wen9.play(self,actor,op)
		elif action == Regent9.PLAY and _native_batch05():
			Regent9.play(self,actor,op)
		elif action == Envoy8.PLAY and _native_batch05():
			Envoy8.play(self,actor,op)
		elif action == Appraise8.PLAY and _native_batch05():
			Appraise8.play(self,actor,op)
		elif action == Mission8.PLAY and _native_batch05():
			Mission8.play(self,actor,op)
		elif action == Vanguard7.PLAY and _native_batch05():
			Vanguard7.play(self,actor,op)
		elif action == Command6.PLAY and _native_batch05():
			Command6.play(self,actor,op)
		elif action == Conduct6.PLAY and _native_batch05():
			Conduct6.F.start(self,Conduct6.FRAME,actor,String(op.skill),"suit" if op.skill==Conduct6.YAN else "cost")
		elif action == Res5.PLAY and _native_batch05():
			Res5.F.start(self,Res5.FRAME,actor,String(op.skill),"peer")
		elif action == Ren5.PLAY and _native_batch05():
			Ren5.F.start(self,Ren5.FRAME,actor,String(op.skill),"bing_card")
		elif action == Gifts5.PLAY and _native_batch05():
			Gifts5.F.start(self,Gifts5.FRAME,actor,String(op.skill),"bo_card")
		elif action == Life5.PLAY and _native_batch05():
			Life5.F.start(self,Life5.FRAME,actor,Life5.WAN,"play")
		elif action == Court5.PLAY and _native_batch05():
			Court5.F.start(self, Court5.FRAME, actor, Court5.QI, "gift")
		elif action == Transforms5.PLAY and _native_batch05():
			Transforms5.open(self, actor, String(op.skill))
		elif action == Pact5.PLAY and _native_batch05():
			Pact5.open(self, actor)
		elif action == Gold4.PLAY:
			Gold4.play(self,actor)
		elif action == Orders4.PLAY:
			Orders4.play(self,actor,op)
		elif action==Sima22.PLAY and _native_batch05():
			Sima22.begin_play(self,actor,op)
		elif action==Council19.PLAY and _native_batch05():
			Council19.contest(self,actor,int(op.target),Council19.QIAO)
		elif action == Design4.PLAY:
			Design4.open(self,actor)
		elif action == Records4.PLAY:
			Records4.open(self,actor)
		elif action == Round4.PLAY:
			Round4.open(self,actor,op)
		elif action == Mobil4.PLAY:
			Mobil4.open(self,actor,int(op.target))
		elif action == FieldCards4.PLAY:
			if op.skill in [FieldCards4.WINE,FieldCards4.DX_WINE,FieldCards4.JIE_WINE]:FieldCards4.wine(self,actor,false,String(op.skill))
			else:FieldCards4.reserve(self,actor,int(op.target),true,[],0,{})
		elif action == Front4.PLAY:
			Front4.attack(self,actor,int(op.target),op.get("targets",[]))
		elif action == Classics4.PLAY:
			Classics4.open(self,actor)
		elif action == Rulers4.PLAY:
			Rulers4.open(self,actor,op)
		elif action == Contest4.PLAY:
			Contest4.open(self,actor,op)
		elif action == Gift4.PLAY:
			Gift4.open(self,actor,String(op.skill))
		elif action == Challenge4.PLAY:
			Challenge4.open(self,actor,int(op.target))
		elif action == Strat4.PLAY:
			Strat4.open(self,actor,String(op.skill))
		elif action == Mission4.PLAY:
			Mission4.open(self,actor,op)
		elif action == War4.PLAY:
			War4.open(self,actor,op)
		elif action == Deck4.PLAY:
			Deck4.open(self,actor)
		elif action == Counsel4.PLAY:
			Counsel4.open(self,actor,String(op.skill))
		elif action == Sha4.PLAY:
			Sha4.open(self,actor,int(op.target))
		elif action == Supply4.PLAY:
			Supply4.open(self,actor,op)
		elif action == Handplay4.PLAY:
			Handplay4.open(self,actor,String(op.skill))
		elif action == Court4.PLAY:
			Court4.grant(self,actor,int(op.target))
		elif action == Debate4.PLAY:
			Debate4.open(self,actor,String(op.skill))
		elif action == Piles4.PLAY:
			Piles4.open(self, actor)
		elif action == Fu4.PLAY:
			Fu4.open(self, actor)
		elif action == Bureau4.PLAY:
			Bureau4.open(self, actor, op)
		elif action == YJSeal.PLAY:
			YJSeal.open(self, actor, op.skill)
		elif action == YJField.PLAY:
			YJField.open(self, actor, op.skill)
		elif action == YJHand.PLAY:
			YJHand.open(self, actor, op.skill)
		elif action == Omens4.PLAY:
			Omens4.open(self, actor)
		elif action == SPFour.PLAY:
			SPFour.open(self, actor, op.skill)
		elif action == SPTactics.PLAY:
			SPTactics.begin_play(self, actor, op)
		elif action == SPSupply.PLAY:
			SPSupply.begin_play(self, actor, String(op.skill))
		elif action == SPLegacy.PLAY:
			SPLegacy.begin_play(self, actor, String(op.skill))
		elif action == SPField.PLAY:
			SPField.begin_play(self, actor, String(op.skill))
		elif action == SPChambers.PLAY:
			SPChambers.begin_play(self, actor)
		elif action == SPLinks.PLAY:
			SPLinks.begin_play(self, actor, String(op.skill))
		elif action == SPEdict.PLAY:
			SPEdict.begin_play(self, actor)
		elif action == SPPosts.PLAY:
			SPPosts.begin_play(self, actor, String(op.skill))
		elif action == SPPhase.PLAY:
			SPPhase.begin_play(self, actor, String(op.skill))
		elif action == Att.PLAY:
			Att.start_play(self, actor, op)
		elif action == SPView.PLAY:
			SPView.begin_play(self, actor)
		elif action == SPGrant.PLAY:
			SPGrant.begin_play(self, actor, String(op.skill))
		elif action == SPKin.PLAY:
			SPKin.begin_play(self, actor)
		elif action == SPCharge.PLAY:
			SPCharge.begin_play(self, actor)
		elif action == SPCharge.HUAN_RECAST and _native_090_skill_cast_rules():
			SPCharge.huan_recast(self, actor, op.materials)
		elif action == SPSchemes.PLAY:
			SPSchemes.begin_play(self, actor, String(op.skill))
		elif action == Hanhua.PLAY:
			Hanhua.begin(self, actor)
		elif action == Pang.PLAY:
			Pang.begin(self, actor)
		elif action == DivineCourt.PLAY:
			DivineCourt.use(self, actor, int(op.target))
		elif action == DivineAwake.PLAY:
			DivineAwake.use(self, actor, int(op.target), String(op.skill))
		elif action == DivineRage.PLAY:
			DivineRage.use(self, actor, String(op.skill), int(op.target))
		elif action == Divine.PLAY:
			Divine.start_yeyan(self, actor, op)
		elif action == MouBonds.PLAY:
			MouBonds.start(self, actor, int(op.target), String(op.skill))
		elif action == MouCoop.PLAY:
			MouCoop.start_yanyu(self, actor)
		elif action == MouElite.PLAY:
			MouElite.start_play(self, actor, int(op.target))
		elif action == MouMarks.PLAY:
			MouMarks.start_play(self, actor, String(op.skill))
		elif action == MouLiuBei.FORM:
			if op.effective == "sha":
				_native_mou_virtual_sha(actor, int(op.target), MouLiuBei.DE, true, String(op.get("nature", "")))
			else:
				MouLiuBei.use_basic(self, actor, int(op.target), String(op.effective))
		elif action == MouGan.PLAY:
			MouGan.start_play(self, actor, String(op.skill), int(op.target))
		elif action == Qiao.PLAY:
			Qiao.start_play(self, actor)
		elif action == Shi.PLAY:
			Shi.on_play(self, actor, op)
		elif action == ShiAttack.PLAY:
			ShiAttack.on_play(self, actor, op)
		elif action == Ledger.PLAY:
			Ledger.begin_play(self, actor, op)
		elif action == Cycle.PLAY:
			Cycle.begin_play(self, actor)
		elif action == Restrict.PLAY:
			Restrict.start_play(self, actor, op)
		elif action == NativeTurn.PLAY:
			NativeTurn.start_play(self, actor, op)
		elif action == NativeCard.PLAY:
			NativeCard.begin_play(self, actor, op)
		elif action == Pindian.PLAY:
			Pindian.begin_play(self, actor, op)
		elif action == NativeBattle.PLAY:
			NativeBattle.begin_play(self, actor, op)
		elif action == NativeReaction.GIFT:
			NativeReaction.gift(self, actor, op)
		elif _native_hero_rules and action == NativeHero.FANJIAN_PAIR:
			NativeHero.play_fanjian_pair(self, actor, op)
		elif _native_hero_rules and action == NativeHero.ACTIVE:
			NativeHero.play(self, actor, String(op.skill))
		elif Qun.enabled(self) and action in QunPlay.PLAY:
			QunPlay.start(self, actor, String(op.skill))
		elif Wu.enabled(self) and action in WuPlay.PLAY:
			WuPlay.start(self, actor, String(op.skill))
		elif Wu.enabled(self) and action == "wu_dushi_fire":
			Wu.start_dushi(self, actor)
		elif Shu.enabled(self) and (action == "pass" or action in ShuFlow.PLAY):
			ShuFlow.play(self, actor, op)
		elif WeiComplete.enabled(self) and action == WeiComplete.QUHU:
			WeiComplete.start_quhu(self, actor)
		elif WeiRules.enabled(self) and action == "wei_start_qiangxi":
			WeiRules.begin_qiangxi(self, actor)
		elif _pcgz and (action in Practice.PLAY or action == "pcgz_bond_peach"):
			Practice.play(self, actor, op)
		elif _pc_yongjian and op.skill == Y.GIFT:
			Yongjian.give_marked(self, actor, op)
		elif _pc_shibei and action == "sb_lianheng_begin":
			_new_frame("sb_lianheng", {"source": actor, "target": int(op.target), "picked": []})
		elif _pc_relics and action in ["gz_fish_draw", "gz_pearl_begin"]:
			Rel.play(self, actor, action)
		elif _pc_junwei and action == J.CALL:
			JW.invoke(self, actor, id)
		elif _variant in MA.RULESETS and action == MA.RABBIT:
			Mid.strike(self, actor, op)
		elif _variant in MA.RULESETS and action == Mid.POSSESS:
			_new_frame(Mid.POSSESS, {"source": actor, "target": int(op.target), "picked": []})
		elif op.skill == A.XUAN:
			Gear.begin_sha(self, actor, int(op.target), op.materials, A.XUAN, true, [])
		elif action == "store":
			Gear.store(self, actor, id)
		elif action == "end":
			if _native_v5():
				Restrict.finish_play(self, actor)
				Cycle.finish_play(self, actor)
			# New native phase-end skills finish before ordinary hand-limit discard.
			if ((_native_batch04() and (Stupa4.wants_end(self) or Decree4.wants_end(self,actor) or Mobil4.has(self,actor,Mobil4.ICE) or Gate4.wants_end(self,actor) or Gift4.wants_end(self) or Supply4.wants_end(self,actor) or YJHand.wants_play_end(self, actor))) or (_native_batch03() and (SPHand.wants_play_end(self, actor) or SPContest.wants_play_end(self, actor) or SPTempo.wants_play_end(self, actor) or SPTactics.wants_play_end(self, actor) or SPTargets.wants_play_end(self, actor) or Counsel.wants_end(self, actor)))
					or (_native_batch05() and (_has_skill(actor,Res5.ZI) or _has_skill(actor,Ren5.YUAN) or _has_skill(actor,Piles4.JIE_QUAN) or Command6.wants_end(self,actor)))
					or (_native_batch02_shi() and (_has_skill(actor, "shi_zhanlie") or _has_skill(actor, "shi_guansha") or _has_skill(actor, "shi_zhuji")))
					or (_native_batch02_bingshi() and _hero_turn.has("b5_run_own"))
					or (_native_batch02_tactics() and (_hero_turn.get("b17_play_before_prepare", false)
						or _native_lord_eligible(actor, MouLiuBei.JI) or MouShang.wants_play_end(self, actor) or MouCoop.wants_play_end(self, actor) or MouMarks.wants_play_end(self, actor) or Tempest.wants_play_end(self, actor) or _hero_turn.get("b33_extra_live", false)))):
				_phase = "play_end"
			else:
				_advance_phase("discard")
		elif action == "recast":
			# Original zero-target action. Present the discarded face,
			# not the draw. It is not a use, so no Jizhi or Wuxie frame.
			if _native_hero_rules and op.skill in ["lianhuan", "jie_lianhuan", "huairou", MouShu.LIAN]:
				_emit("skill", {"actor": actor, "skill": op.skill})
			elif op.skill == "lianhuan":
				_practice_trigger(actor, "lianhuan")
			elif _native_batch03() and op.skill in [SPCharge.HUAN, Foundry.QU]:
				Ledger.skill(self, actor, String(op.skill))
			_discard_held(actor, id, "recast")
			_draw(actor, 1)
		else:
			var count_sha := true
			if _native_batch02_shi() and op.skill == "shi_ganjue":
				NativeTurn.mark_play_once(self, "shi_ganjue", true)
				count_sha = false
			if _native_xiuge_form_rules() and op.skill == Dress.XIU:
				Dress.use(self, actor, int(op.target), id, op.effective, op.get("targets", []), false, String(op.get("nature", "")))
			elif op.get("pc_wuyi", false):
				_native_mou_virtual_sha(actor, int(op.target), Zhao.WU, count_sha, String(op.get("nature", "")))
			else:
				_play_card(actor, int(op.target), id, op.effective, op.skill,
					int(op.get("collateral_victim", -1)), count_sha, op.get("targets", []))
		return
	if kind == "discard":
		if _pcgz and action == "pcgz_fish_keep":
			_practice_spend_fish_limit(actor)
		elif _pc_relics and action == "gz_fish_keep":
			Rel.extend_limit(self, actor)
		else:
			if _native_batch04() and _has_skill(actor, Counsel4.SHANG):
				_hero_turn.b4_shang_batch = true
			if _hero_turn.has(Zhao.LIMIT_BATCH):
				Zhao.take_limit_card(self, actor, id)
			elif op.action == MaterialEdit.COMMIT:
				# One accepted discard packet. Keep the existing discard observers
				# and per-card receipts, but release move reactions only after the set.
				_native_move_begin(actor)
				for material: int in op.materials:
					_discard_held(actor, material, "limit", false, false, -2, true)
				_native_move_end()
			else:
				_discard_held(actor, id, "limit")
		return

	var f: Dictionary = _frames.back()
	if kind == Second.ASK:
		Second.apply(self, actor, op, f)
		return
	if kind == Charge.ASK:
		Charge.apply(self, actor, op, f)
		return
	if kind == ZhouFei.ASK:
		ZhouFei.apply(self, actor, op, f)
		return
	if kind == YanYan.ASK:
		YanYan.apply(self, actor, op, f)
		return
	if kind == Shi.ASK:
		Shi.apply(self, actor, op, f)
		return
	if kind == Yu.ASK:
		Yu.apply(self, actor, op, f)
		return
	if kind == WeiYan.ASK:
		WeiYan.apply(self, actor, op, f)
		return
	if kind == Yang.ASK:
		Yang.apply(self, actor, op, f)
		return
	if kind == Lu.ASK:
		Lu.apply(self, actor, op, f)
		return
	if kind == Tian.ASK:
		Tian.apply(self, actor, op, f)
		return
	if kind == Huang.ASK:
		Huang.apply(self, actor, op, f)
		return
	if kind == Guo.ASK:
		Guo.apply(self, actor, op, f)
		return
	if kind == Zhang.ASK:
		Zhang.apply(self, actor, op, f)
		return
	if kind == Lusu.ASK:
		Lusu.apply(self, actor, op, f)
		return
	if kind == Sun.ASK:
		Sun.apply(self, actor, op, f)
		return
	if kind == Xin.ASK:
		Xin.apply(self, actor, op, f)
		return
	if kind == Chen.ASK:
		Chen.apply(self, actor, op, f)
		return
	if kind == Huan.ASK:
		Huan.apply(self, actor, op, f)
		return
	if kind == Deng.ASK:
		Deng.apply(self, actor, op, f)
		return
	if kind == Zhong.ASK:
		Zhong.apply(self, actor, op, f)
		return
	if kind == SunChen.ASK:
		SunChen.apply(self, actor, op, f)
		return
	if kind == Cheng.ASK:
		Cheng.apply(self, actor, op, f)
		return
	if kind == Cao.ASK:
		Cao.apply(self, actor, op, f, _native_083_skill_cast_rules())
		return
	if kind == ChenQun.ASK:
		ChenQun.apply(self, actor, op, f)
		return
	if kind == MouShu.ASK:
		MouShu.apply(self, actor, op, f)
		return
	if kind == MouWei.ASK:
		MouWei.apply(self, actor, op, f)
		return
	if kind == MouArcher.ASK:
		MouArcher.apply(self, actor, op, f)
		return
	if kind == MouArmor.ASK:
		MouArmor.apply(self, actor, op, f)
		return
	if kind == MouDisclose.ASK:
		MouDisclose.apply(self, actor, op, f)
		return
	if kind == MouGovern.ASK:
		MouGovern.apply(self, actor, op, f)
		return
	if kind == MouRenQi.ASK:
		MouRenQi.apply(self, actor, op, f)
		return
	if kind == MouDaobing.ASK:
		MouDaobing.apply(self, actor, op, f)
		return
	if kind == MouDaqiao.ASK:
		MouDaqiao.apply(self, actor, op)
		return
	if kind == MouLiuBei.ASK:
		MouLiuBei.apply(self, actor, op, f)
		return
	if kind == MouXunYu.ASK:
		MouXunYu.apply(self, actor, op, f)
		return
	if kind == MouZhuge.ASK:
		MouZhuge.apply(self, actor, op, f)
		return
	if kind == Diplomacy.ASK:
		Diplomacy.apply(self, actor, op, f)
		return
	if kind == Campaign.ASK:
		Campaign.apply(self, actor, op, f)
		return
	if kind == Raiders.ASK:
		Raiders.apply(self, actor, op, f)
		return
	if kind == Tempest.ASK:
		Tempest.apply(self, actor, op, f)
		return
	if kind == ShanLi.ASK:
		ShanLi.apply(self, actor, op, f)
		return
	if kind in [Wind.ASK, Wind.BOARD]:
		Wind.apply(self, actor, op, f)
		return
	if kind in [Book.ASK, Book.BOARD]:
		Book.apply(self, actor, op, f)
		return
	if kind in [Majun.ASK, Majun.BOARD]:
		Majun.apply(self, actor, op, f)
		return
	if kind == ShanJia.ASK:
		ShanJia.apply(self, actor, op, f)
		return
	if kind == SPStrike.ASK:
		SPStrike.apply(self, actor, op, f)
		return
	if kind == SPExchange.ASK:
		SPExchange.apply(self, actor, op, f)
		return
	if kind == SPVitals.ASK:
		SPVitals.apply(self, actor, op, f)
		return
	if kind == SPContest.ASK:
		SPContest.apply(self, actor, op, f)
		return
	if kind == SPHand.ASK:
		SPHand.apply(self, actor, op, f)
		return
	if kind == SPStock.ASK:
		SPStock.apply(self, actor, op, f)
		return
	if kind == SPBlood.ASK:
		SPBlood.apply(self, actor, op, f)
		return
	if kind == SPTempo.ASK:
		SPTempo.apply(self, actor, op, f)
		return
	if kind == SPJudge.ASK:
		SPJudge.apply(self, actor, op, f)
		return
	if kind == SPTalisman.ASK:
		SPTalisman.apply(self, actor, op, f)
		return
	if kind == SPAccord.ASK:
		SPAccord.apply(self, actor, op, f)
		return
	if kind == SPRaid.ASK:
		SPRaid.apply(self, actor, op, f)
		return
	if kind == SPParcel.ASK:
		SPParcel.apply(self, actor, op, f)
		return
	if kind == SPMomentum.ASK:
		SPMomentum.apply(self, actor, op, f)
		return
	if kind == YJHand.ASK:
		YJHand.apply(self, actor, op, f)
		return
	if kind == Letter4.ASK:
		Letter4.apply(self,actor,op,f)
		return
	if kind == Testimony4.ASK:
		Testimony4.apply(self,actor,op,f)
		return
	if kind == Book4.ASK:
		Book4.apply(self,actor,op,f)
		return
	if kind == Slander4.ASK:
		Slander4.apply(self,actor,op,f)
		return
	if kind == Commission4.ASK:
		Commission4.apply(self,actor,op,f)
		return
	if kind == Seal4.ASK:
		Seal4.apply(self,actor,op,f)
		return
	if kind == Stupa4.ASK:
		Stupa4.apply(self,actor,op,f)
		return
	if kind == Merit4.ASK:
		Merit4.apply(self,actor,op,f)
		return
	if kind == Books5.ASK and _native_batch05():
		Books5.apply(self, actor, op, f)
		return
	if kind == Strings5.ASK and _native_batch05():
		Strings5.apply(self,actor,op,f)
		return
	if kind == Debate5.ASK and _native_batch05():
		Debate5.apply(self,actor,op,f)
		return
	if kind == Fortune5.ASK and _native_batch05():
		Fortune5.apply(self,actor,op,f)
		return
	if kind == Xue5.ASK and _native_batch05():
		Xue5.apply(self,actor,op,f)
		return
	if kind == House5.ASK and _native_batch05():
		House5.apply(self,actor,op,f)
		return
	if kind == Phases5.ASK and _native_batch05():
		Phases5.apply(self, actor, op, f)
		return
	if kind == Ordinance5.ASK and _native_batch05():
		Ordinance5.apply(self,actor,op,f)
		return
	if kind == Advisers5.ASK and _native_batch05():
		Advisers5.apply(self,actor,op,f)
		return
	if kind == Parley7.ASK and _native_batch05():
		Parley7.apply(self,actor,op,f)
		return
	if kind == Vanguard7.ASK and _native_batch05():
		Vanguard7.apply(self,actor,op,f)
		return
	if kind == Star10.ASK and _native_batch05():
		Star10.apply(self,actor,op,f)
		return
	if kind == Bells10.ASK and _native_batch05():
		Bells10.apply(self,actor,op,f)
		return
	if kind == Post9.ASK and _native_batch05():
		Post9.apply(self,actor,op,f)
		return
	if kind == Jewels9.ASK and _native_batch05():
		Jewels9.apply(self,actor,op,f)
		return
	if kind == Province9.ASK and _native_batch05():
		Province9.apply(self,actor,op,f)
		return
	if kind == Wang11.ASK and _native_batch05():
		Wang11.apply(self,actor,op,f)
		return
	if kind == Front12.ASK and _native_batch05():
		Front12.apply(self,actor,op,f)
		return
	if kind == Min12.ASK and _native_batch05():
		Min12.apply(self,actor,op,f)
		return
	if kind==Fields18.ASK and _native_batch05():
		Fields18.apply(self,actor,op,f)
		return
	if kind==Sima22.ASK and _native_batch05():
		Sima22.apply(self,actor,op,f)
		return
	if kind==Ben21.ASK and _native_batch05():
		Ben21.apply(self,actor,op,f)
		return
	if kind==Forecast20.ASK and _native_batch05():
		Forecast20.apply(self,actor,op,f)
		return
	if kind==Council19.ASK and _native_batch05():
		Council19.apply(self,actor,op,f)
		return
	if kind==Household19.ASK and _native_batch05():
		Household19.apply(self,actor,op,f)
		return
	if kind==Van18.ASK and _native_batch05():
		Van18.apply(self,actor,op,f)
		return
	if kind==Battle17.ASK and _native_batch05():
		Battle17.apply(self,actor,op,f)
		return
	if kind==Plans17.ASK and _native_batch05():
		Plans17.apply(self,actor,op,f)
		return
	if kind==Hand16.ASK and _native_batch05():
		Hand16.apply(self,actor,op,f)
		return
	if kind==Cao15.ASK and _native_batch05():
		Cao15.apply(self,actor,op,f)
		return
	if kind == Turns14.ASK and _native_batch05():
		Turns14.apply(self,actor,op,f)
		return
	if kind == Zhou13.ASK and _native_batch05():
		Zhou13.apply(self,actor,op,f)
		return
	if kind == Martial13.ASK and _native_batch05():
		Martial13.apply(self,actor,op,f)
		return
	if kind == Wen12.ASK and _native_batch05():
		Wen12.apply(self,actor,op,f)
		return
	if kind == Dong11.ASK and _native_batch05():
		Dong11.apply(self,actor,op,f)
		return
	if kind == Fa11.ASK and _native_batch05():
		Fa11.apply(self,actor,op,f)
		return
	if kind == Frontier11.ASK and _native_batch05():
		Frontier11.apply(self,actor,op,f)
		return
	if kind == Wen9.ASK and _native_batch05():
		Wen9.apply(self,actor,op,f)
		return
	if kind == Regent9.ASK and _native_batch05():
		Regent9.apply(self,actor,op,f)
		return
	if kind == Envoy8.ASK and _native_batch05():
		Envoy8.apply(self,actor,op,f)
		return
	if kind == Appraise8.ASK and _native_batch05():
		Appraise8.apply(self,actor,op,f)
		return
	if kind == Pursuit8.ASK and _native_batch05():
		Pursuit8.apply(self,actor,op,f)
		return
	if kind == Mission8.ASK and _native_batch05():
		Mission8.apply(self,actor,op,f)
		return
	if kind == Wild7.ASK and _native_batch05():
		Wild7.apply(self,actor,op,f)
		return
	if kind == Drill6.ASK and _native_batch05():
		Drill6.apply(self,actor,op,f)
		return
	if kind == Command6.ASK and _native_batch05():
		Command6.apply(self,actor,op,f)
		return
	if kind == Conduct6.ASK and _native_batch05():
		Conduct6.apply(self,actor,op,f)
		return
	if kind == Res5.ASK and _native_batch05():
		Res5.apply(self,actor,op,f)
		return
	if kind == Ren5.ASK and _native_batch05():
		Ren5.apply(self,actor,op,f)
		return
	if kind == Gifts5.ASK and _native_batch05():
		Gifts5.apply(self,actor,op,f)
		return
	if kind == Oath5.ASK and _native_batch05():
		Oath5.apply(self,actor,op,f)
		return
	if kind == Life5.ASK and _native_batch05():
		Life5.apply(self,actor,op,f)
		return
	if kind == Court5.ASK and _native_batch05():
		Court5.apply(self, actor, op, f)
		return
	if kind == Transforms5.ASK and _native_batch05():
		Transforms5.apply(self, actor, op, f)
		return
	if kind == Pact5.ASK and _native_batch05():
		Pact5.apply(self, actor, op, f)
		return
	if kind == Gold4.ASK:
		Gold4.apply(self,actor,op,f)
		return
	if kind == Orders4.ASK:
		Orders4.apply(self,actor,op,f)
		return
	if kind == Design4.ASK:
		Design4.apply(self,actor,op,f)
		return
	if kind == Records4.ASK:
		Records4.apply(self,actor,op,f)
		return
	if kind == Round4.ASK:
		Round4.apply(self,actor,op,f)
		return
	if kind == Decree4.ASK:
		Decree4.apply(self,actor,op,f)
		return
	if kind == Mobil4.ASK:
		Mobil4.apply(self,actor,op,f)
		return
	if kind == FieldCards4.ASK:
		FieldCards4.apply(self,actor,op,f)
		return
	if kind == Front4.ASK:
		Front4.apply(self,actor,op,f)
		return
	if kind == Classics4.ASK:
		Classics4.apply(self,actor,op,f)
		return
	if kind == Rulers4.ASK:
		Rulers4.apply(self,actor,op,f)
		return
	if kind == Contest4.ASK:
		Contest4.apply(self,actor,op,f)
		return
	if kind == Gate4.ASK:
		Gate4.apply(self,actor,op,f)
		return
	if kind == Gift4.ASK:
		Gift4.apply(self,actor,op,f)
		return
	if kind == Challenge4.ASK:
		Challenge4.apply(self,actor,op,f)
		return
	if kind == Strat4.ASK:
		Strat4.apply(self,actor,op,f)
		return
	if kind == Mission4.ASK:
		Mission4.apply(self,actor,op,f)
		return
	if kind == War4.ASK:
		War4.apply(self,actor,op,f)
		return
	if kind == Deck4.ASK:
		Deck4.apply(self,actor,op,f)
		return
	if kind == Judges4.ASK:
		Judges4.apply(self,actor,op,f)
		return
	if kind == Counsel4.ASK:
		Counsel4.apply(self,actor,op,f)
		return
	if kind == Sha4.ASK:
		Sha4.apply(self,actor,op,f)
		return
	if kind == Supply4.ASK:
		Supply4.apply(self,actor,op,f)
		return
	if kind == Handplay4.ASK:
		Handplay4.apply(self,actor,op,f)
		return
	if kind == Debate4.ASK:
		Debate4.apply(self,actor,op,f)
		return
	if kind == Court4.ASK:
		Court4.apply(self,actor,op,f)
		return
	if kind == Piles4.ASK:
		Piles4.apply(self, actor, op, f)
		return
	if kind == Fu4.ASK:
		Fu4.apply(self, actor, op, f)
		return
	if kind == Bureau4.ASK:
		Bureau4.apply(self, actor, op, f)
		return
	if kind == YJSeal.ASK:
		YJSeal.apply(self, actor, op, f)
		return
	if kind == YJField.ASK:
		YJField.apply(self, actor, op, f)
		return
	if kind == YJDraw.ASK:
		YJDraw.apply(self, actor, op, f)
		return
	if kind == Omens4.ASK:
		Omens4.apply(self, actor, op, f)
		return
	if kind == SPFour.ASK:
		SPFour.apply(self, actor, op, f)
		return
	if kind == SPTactics.ASK:
		SPTactics.apply(self, actor, op, f)
		return
	if kind == SPSupply.ASK:
		SPSupply.apply(self, actor, op, f)
		return
	if kind == SPWard.ASK:
		SPWard.apply(self, actor, op, f)
		return
	if kind == SPLegacy.ASK:
		SPLegacy.apply(self, actor, op, f)
		return
	if kind == SPField.ASK:
		SPField.apply(self, actor, op, f)
		return
	if kind == SPChambers.ASK:
		SPChambers.apply(self, actor, op, f)
		return
	if kind == SPPolicy.ASK:
		SPPolicy.apply(self, actor, op, f)
		return
	if kind == SPLinks.ASK:
		SPLinks.apply(self, actor, op, f)
		return
	if kind == SPEdict.ASK:
		SPEdict.apply(self, actor, op, f)
		return
	if kind == SPTargets.ASK:
		SPTargets.apply(self, actor, op, f)
		return
	if kind == SPRecon.ASK:
		SPRecon.apply(self, actor, op, f)
		return
	if kind == SPPosts.ASK:
		SPPosts.apply(self, actor, op, f)
		return
	if kind == SPPhase.ASK:
		SPPhase.apply(self, actor, op, f)
		return
	if kind == SPView.ASK:
		SPView.apply(self, actor, op, f)
		return
	if kind == SPGrant.ASK:
		SPGrant.apply(self, actor, op, f)
		return
	if kind == SPKin.ASK:
		SPKin.apply(self, actor, op, f)
		return
	if kind == SPTrial.ASK:
		SPTrial.apply(self, actor, op, f)
		return
	if kind == SPCharge.ASK:
		SPCharge.apply(self, actor, op, f)
		return
	if kind == JiTrio.ASK:
		JiTrio.apply(self, actor, op, f)
		return
	if kind == SPSchemes.ASK:
		SPSchemes.apply(self, actor, op, f)
		return
	if kind == Counsel.ASK:
		Counsel.apply(self, actor, op, f)
		return
	if kind == Foundry.ASK:
		Foundry.apply(self, actor, op, f)
		return
	if kind == Court.ASK:
		Court.choose(self, actor, op, f)
		return
	if kind == Att.ASK:
		Att.apply(self, actor, op, f)
		return
	if kind == Dress.ASK:
		Dress.apply(self, actor, op, f)
		return
	if kind in [Hanhua.ASK, Hanhua.BOARD]:
		Hanhua.apply(self, actor, op, f)
		return
	if kind in [Pang.ASK, Pang.BOARD]:
		Pang.apply(self, actor, op, f)
		return
	if kind == DivineCourt.ASK:
		DivineCourt.apply(self, actor, op, f)
		return
	if kind == DivineAwake.ASK:
		DivineAwake.apply(self, actor, op, f)
		return
	if kind == Dragon.ASK:
		Dragon.apply(self, actor, op, f)
		return
	if kind == DivineRage.ASK:
		DivineRage.apply(self, actor, op, f)
		return
	if kind == Divine.ASK:
		Divine.apply(self, actor, op, f)
		return
	if kind == MouBonds.ASK:
		MouBonds.apply(self, actor, op, f)
		return
	if kind == MouStrike.ASK:
		MouStrike.apply(self, actor, op, f)
		return
	if kind == MouPhases.ASK:
		MouPhases.apply(self, actor, op, f)
		return
	if kind == MouFlow.ASK:
		MouFlow.apply(self, actor, op, f)
		return
	if kind == MouJia.ASK:
		MouJia.apply(self, actor, op, f)
		return
	if kind == MouDeck.ASK:
		MouDeck.apply(self, actor, op, f)
		return
	if kind == MouMarks.ASK:
		MouMarks.apply(self, actor, op, f)
		return
	if kind == MouElite.ASK:
		MouElite.apply(self, actor, op, f)
		return
	if kind == MouCoop.ASK:
		MouCoop.apply(self, actor, op, f)
		return
	if kind == MouMartial.ASK:
		MouMartial.apply(self, actor, op, f)
		return
	if kind == MouCrowd.ASK:
		MouCrowd.apply(self, actor, op, f)
		return
	if kind == MouJiang.ASK:
		MouJiang.apply(self, actor, op, f)
		return
	if kind == MouShang.ASK:
		MouShang.apply(self, actor, op, f)
		return
	if kind == MouGan.ASK:
		MouGan.apply(self, actor, op, f)
		return
	if kind == MouTong.ASK:
		MouTong.apply(self, actor, op, f)
		return
	if kind == MouStrategy.ASK:
		MouStrategy.apply(self, actor, op, f)
		return
	if kind == Zhou.ASK:
		Zhou.apply(self, actor, op, f)
		return
	if kind == Qiao.ASK:
		Qiao.apply(self, actor, op, f)
		return
	if kind == HeQi.ASK:
		HeQi.apply(self, actor, op, f)
		return
	if kind == Zhao.ASK:
		Zhao.apply(self, actor, op, f)
		return
	if kind == ShiAttack.ASK:
		ShiAttack.apply(self, actor, op, f)
		return
	if kind == SecondBoard.ASK:
		SecondBoard.apply(self, actor, op, f)
		return
	if kind == SecondBoard.JUDGE:
		SecondBoard.change_suit(self, actor, op, f)
		return
	if kind == Ledger.ASK:
		Ledger.apply(self, actor, op, f)
		return
	if kind == Cycle.ASK:
		Cycle.apply(self, actor, op, f)
		return
	if kind == Restrict.ASK:
		Restrict.apply(self, actor, op, f)
		return
	if _native_v4():
		match kind:
			NativeTurn.ASK:
				NativeTurn.apply(self, actor, op, f)
				return
			NativeCard.ASK:
				NativeCard.apply(self, actor, op, f)
				return
	if _native_v3():
		match kind:
			Pindian.ASK:
				Pindian.apply(self, actor, op, f)
				return
			NativeBattle.ASK:
				NativeBattle.apply(self, actor, op, f)
				return
			NativeReaction.ASK:
				NativeReaction.apply(self, actor, op, f)
				return
			NativeReaction.GUIDE:
				NativeReaction.apply_guidao(self, actor, op, f)
				return
			NativeReaction.SONG:
				NativeReaction.apply_songwei(self, op)
				return
	if _native_hero_rules and kind == NativeHero.CHOICE:
		NativeHero.apply(self, actor, op, f)
		return
	if _native_hero_rules and kind == NativeHero.TIANDU:
		NativeHero.apply_tiandu(self, actor, op, f)
		return
	if Qun.enabled(self):
		if kind in Qun.DECISIONS:
			Qun.apply(self, kind, actor, op, f)
			return
		if kind in QunPlay.DECISIONS:
			QunPlay.apply(self, kind, actor, op, f)
			return
		if kind in QunBattle.DECISIONS:
			QunBattle.apply(self, kind, actor, op, f)
			return
	if Wu.enabled(self):
		if kind in Wu.DECISIONS:
			Wu.apply(self, kind, actor, op, f)
			return
		if kind in WuTurn.DECISIONS:
			WuTurn.apply(self, kind, actor, op, f)
			return
		if kind in WuPlay.DECISIONS:
			WuPlay.apply(self, kind, actor, op, f)
			return
	if Shu.enabled(self) and kind in Shu.DECISIONS:
		Shu.apply(self, kind, actor, op, f)
		return
	if Shu.enabled(self) and kind in ShuFlow.DECISIONS:
		ShuFlow.apply(self, kind, actor, op, f)
		return
	if WeiComplete.enabled(self) and kind in WeiComplete.DECISIONS:
		WeiComplete.apply(self, kind, actor, op, f)
		return
	if WeiRules.enabled(self) and kind in WeiRules.DECISIONS:
		WeiRules.apply(self, kind, actor, op, f)
		return
	if _pcgz and kind in Practice.DECISIONS:
		Practice.apply(self, kind, actor, op)
		return
	if _variant in MA.RULESETS and kind == Mid.PICK:
		Mid.apply_pick(self, actor, op, f)
		return
	if _pc_factions and kind in Fac.DECISIONS:
		Fac.apply(self, kind, actor, op, f)
		return
	if (_variant == B.RULESET or _pc_junwei) and kind in BC.DECISIONS:
		BC.apply(self, kind, op, f)
		return
	if (_pc_yongjian and kind in Yongjian.DECISIONS) or (_native_batch03() and kind == "yj_stab_pay"):
		Yongjian.apply(self, kind, actor, op, f)
		return
	if kind in Sp.DECISIONS and _supports_special_card(String(f.effect)):
		Sp.apply(self, kind, actor, op, f)
		return
	if _pc_skills and kind in Skills.OPTIONS:
		Skills.apply(self, kind, actor, op, f)
		return
	if _pc_military and kind in Gear.OPTIONS:
		Gear.apply(self, kind, actor, op, f)
		return
	if not _variant.is_empty() and kind in CV.DECISIONS:
		CV.apply(self, kind, actor, op, f)
		return
	if (_advanced or _pc_junwei or _native_batch03()) and kind in AE.DECISIONS:
		AE.apply(self, kind, actor, op, f)
		return
	if _variant == J.RULESET and kind == JW.YAZI_DISCARD:
		_discard_held(actor, id, J.YAZI)
		return
	match kind:
		"ec_piliche":
			EC.apply_piliche(self, f, actor, action == "strip")
		"pack_end":
			PackRules.apply_end(self, actor, op, f)
		"harvest_pick":
			_take_harvest(f, actor, id, false)
		"fire_show":
			f.fire_face = id
			# #1200 converts using, responding, discarding, giving and judgments;
			# a pure reveal is none of these (GameTableController.lua:2014–2023).
			var shown:=Wu.revealed_face(self,actor,id)
			f.fire_suit = shown.suit
			f.step = "fire_pay"
			_emit("fire_show", {"actor": actor, "source": f.source, "shown": shown})
			f.fire_reveal_seq = _event_serial
		"fire_pay":
			if action == "pass":
				_end_fire_without_damage(f, "passed")
			else:
				_discard_held(actor, id, "huogong")
				f.step = "finish"
				_new_frame("damage", {"source": actor, "target": f.target, "material": f.material,
					"effect": "huogong", "nature": "fire"})
		"collateral_sha":
			if action == "pass":
				_native_missed_reply(f, actor)
				_give_collateral_weapon(f)
			else:
				f.step = "finish"
				if _native_batch05():
					f.b5_fun_obey=actor
					Zhou13.direct_response(f,actor)
				# The nested card owns its damage source and public
				# material. The active seat's Sha quota is unchanged.
				if _native_batch03() and SPView.pair(op):
					SPView.use_pair(self, actor, op, false)
				elif Dragon.pair(op):
					Dragon.use(self, actor, op, false)
				elif op.skill == A.XUAN:
					Gear.begin_sha(self, actor, int(op.target), op.materials, A.XUAN, false, [])
				elif _native_batch02_tactics() and id < 0 and (op.skill == MouLiuBei.DE or op.get("pc_wuyi", false)):
					_native_mou_virtual_sha(actor, int(op.target), op.skill, false, String(op.get("nature", "")))
				else:
					_play_card(actor, int(op.target), id, "sha", op.skill, -1, false, [], false, _native_batch03() and op.skill == SPGrant.AO)
		"counter":
			if action == "pass":
				_native_missed_reply(f, actor)
				f.cursor += 1
			else:
				if _pc_guozhan:
					Country.note_counter(self, f, op)
				var jing_cancel: bool = _native_batch02_tactics() and ShanLi.cancel_use(self, actor, op.get("materials", [id]), "wuxie")
				var marked := _native_batch02_shi() and ShiAttack.marked(self, actor, id)
				var club_locked:=_native_batch05() and not jing_cancel and Mission8.unanswerable_counter(self,actor,op)
				if club_locked:Ledger.skill(self,actor,Mission8.ZHANG)
				var unanswerable := club_locked or marked or (_native_batch02_bingshi() and WeiYan.extended(self, actor)) or _native_zha_ready(actor)
				if Dragon.pair(op) or (_native_batch03() and Morph.miao_op(op)):
					_respond_option(actor, op, int(f.target), true, "wuxie")
					f.counters.append_array(op.materials)
				else:
					_respond(actor, id, String(op.effective) if _pc_guozhan else "wuxie", String(op.skill) if (Shu.enabled(self) or _native_hero_rules) else "", int(f.target), true)
					f.counters.append(id)
				if jing_cancel:
					_finish_counter_use(f, actor, id, marked, unanswerable, String(op.skill), true)
				elif _native_batch03() and SPRecon.reply(self, actor, "wuxie", {"id": id, "marked": marked, "unanswerable": unanswerable, "skill": op.skill}):
					return
				elif not _arm_mou_kanpo_reply(f, actor, "wuxie", {"id": id, "marked": marked, "unanswerable": unanswerable, "skill": op.skill}):
					_finish_counter_use(f, actor, id, marked, unanswerable, String(op.skill), false)
		"dodge":
			if action == "pass":
				_fail_card_target(f)
			elif action == "armor":
				f.armor_used = true
				var armor: String = EC.XIANTIAN if op.effective == EC.XIANTIAN else "bagua"
				if op.skill == "bazhen":
					if _native_hero_rules:
						_emit("skill", {"actor": actor, "skill": "bazhen"})
					else:
						_practice_trigger(actor, "bazhen")
				else:
					_emit("skill", {"actor": actor, "skill": armor})
				if _pc_skills:
					Skills.begin_judge(self, actor, armor)
				else:
					_resolve_bagua(f, actor, _pop_draw())
			else:
				var jing_cancel: bool = _native_batch02_tactics() and f.effect == "sha" and ShanLi.cancel_use(self, actor, op.get("materials", [id]), "shan")
				_respond_option(actor, op, int(f.source), false, "shan")
				if jing_cancel:
					_fail_card_target(f)
					return
				if Shu.enabled(self) and f.has("sha_targets") and op.skill == "longdan":
					f.shu_longdan_guard = true
				if not _native_batch03() or not SPRecon.reply(self, actor, "shan"):
					_finish_dodge_use(f, actor)
		"aoe_sha":
			if action == "pass":
				_fail_card_target(f)
			else:
				_respond_sha(actor, op, int(f.source))
				f.step = "next_target"
		"duel":
			if action == "pass":
				_fail_duel(f)
			else:
				_respond_sha(actor, op, int(f.other))
				_duel_response(f, actor)
		"rescue":
			if action == "pass":
				f.cursor += 1
			elif _pcgz and action == "pcgz_bond_peach":
				Practice.bond_peach(self, actor, int(f.target))
			elif op.effective in ["jiu", MA.LAUREL_WINE]:
				if _native_batch03() and SPView.pair(op):
					var answer := op.duplicate()
					answer.target = actor
					SPView.use_pair(self, actor, answer, false, true)
				else:
					_play_card(actor, actor, id, op.effective, op.skill if _native_v3() else "", -1, false, [], true, _native_batch03() and op.skill == SPGrant.AO)
			elif op.effective in E.FOOD:
				_respond(actor, id, op.effective, "", actor)
				EC.food(self, actor, op.effective, true)
			elif _variant == V.HULAO:
				_play_card(actor, int(f.target), id, "tao", "")
			else:
				if _native_batch03() and op.skill == SPTalisman.ZHEN:
					SPTalisman.rescue_commit(self, actor)
				if _native_batch03():
					f.erase("b89_peach")
				var jing_cancel: bool = _native_batch02_tactics() and ShanLi.cancel_use(self, actor, op.get("materials", [id]), "tao")
				if Dragon.pair(op):
					f.b38_peach = 1
					_respond_option(actor, op, int(f.target), false, "tao")
				else:
					f.erase("b38_peach")
					if _native_batch03() and SPView.pair(op):
						_respond_option(actor, op, int(f.target), false, "tao")
						if Morph.miao_op(op) and op.materials.size() == 2:
							f.b89_peach = 1
					else:
						_respond(actor, id, "tao", String(op.skill) if (Qun.enabled(self) or _native_hero_rules) else "", int(f.target))
				if jing_cancel:
					if _native_batch05():Forecast20.canceled_response(self,f,actor)
					f.erase("b38_peach")
					f.erase("b89_peach")
					f.erase("b77_rescue_bonus")
				elif _native_batch03() and SPRecon.reply(self, actor, "tao"):
					return
				elif not _arm_mou_kanpo_reply(f, actor, "tao"):
					_finish_rescue_peach(f, actor)
		"dismantle":
			var target := int(f.target)
			if f.effect == "shunshou":
				_snatch_card(actor, target, op, Deng.JI if f.get("b8_virtual_trick", false) and f.get("hero_played_skill") == Deng.JI else "")
				f.step = _after_card_target(f) if f.get("b8_virtual_trick", false) else "finish"
				return
			_remove_zone_card(target, op, "guohe", actor)
			f.step = "finish"
		"jianxiong":
			if action == "invoke":
				var gained := _pending_damage_materials(f)
				for material: int in gained:
					_ordering.erase(material)
					_gain_hand(actor, material)
					_settle_shown_material(material, &"take", actor)
				if _pcgz:
					Practice.activate(self, actor, "jianxiong")
				if op.skill == "jie_jianxiong":
					_emit("skill", {"actor": actor, "skill": "jie_jianxiong", "card": f.effect})
					_draw(actor, 1)
				else:
					var name: String = f.effect if int(f.material) < 0 else _cards[int(f.material)].type
					_emit("skill", {"actor": actor, "skill": "jianxiong", "card": name})
				CV.after_gain(self, actor, gained.size())
			_resume_after_personal_damage_skill(f)
		"jizhi":
			if action == "invoke":
				if _pcgz:
					Practice.activate(self, actor, "jizhi")
				_emit("skill", {"actor": actor, "skill": "jizhi"})
				_draw(actor, 1)
			_frames.pop_back()


func _native_divine_reaches(actor: int, target: int) -> bool:
	return _native_batch02_tactics() and DivineCourt.reaches(self, actor, target)


func _announce_retained_cards(actor:int,limit:int)->void:
	# A read of hand_limit is never a cast. Only report a skill whose own
	# contribution let an actual card remain when the discard quota was met.
	var p:Dictionary=_players[actor]
	var slack:=limit-int(p.hand.size())
	for key:String in [YJDraw.ZONG,Supply4.FU]:
		if not _has_skill(actor,key) or _hero_turn.get("b41_retained_"+key,-1)==_v5_state.get("b9_phase",0):continue
		var marginal:=0
		if key==YJDraw.ZONG:
			if not _has_skill(actor,Phases5.ZONG) and Household19.holders(self,actor).is_empty():marginal=YJDraw.groups(self)
		else:
			for id:int in p.hand:
				if not Supply4.exempt(self,actor,id):continue
				if id in _hero_turn.get("luoshen_cards",[]) or MouDisclose.uncounted(self,actor,id) or SPChambers.heart_exempt(self,actor,id) or SPLinks.exempt(self,actor,id):continue
				if Slander4.exempt(self,actor,id) or Stupa4.exempt(self,actor,id) or Fu4.ignore_limit(self,actor,id) or Deck4.exempt(self,actor,id) or Mission8.exempt(self,actor,id) or Contest4.exempt(self,actor,id):continue
				marginal+=1
		if marginal>slack and not p.hand.is_empty():
			_hero_turn["b41_retained_"+key]=_v5_state.get("b9_phase",0)
			Ledger.skill(self,actor,key)


func _native_hand_limit(actor: int, initial: int, count_exempt := true, raw_limit := false) -> int:
	var hand_base := int(_players[actor].max_hp) if _native_batch03() and _has_skill(actor, SPLegacy.HUA) else initial
	if _native_batch02_tactics() and _has_skill(actor, DivineCourt.PING):
		hand_base = int(_players[actor].max_hp) - int(_players[actor].hp)
	if _native_batch03():
		hand_base = SPPosts.limit_base(self, actor, hand_base)
	if _native_batch05() and (_has_skill(actor,Life5.YUE) or _has_skill(actor,Dong11.ZHEN)):hand_base = int(_players[actor].max_hp)
	if _native_batch04():hand_base=Commission4.limit(self,actor,hand_base)
	if _native_batch04():hand_base=Orders4.hand_limit(self,actor,hand_base)
	var limit := NativeHero.hand_limit(self, actor, hand_base)
	if _native_v3():
		limit = NativeBattle.hand_limit(self, actor, limit)
	if _native_v4():
		limit = NativeCard.hand_limit(self, actor, limit)
	if _native_v5():
		limit = Cycle.limit(self, actor, Restrict.hand_limit(self, actor, limit))
	if _native_batch02_routes():
		limit = Guo.hand_limit(self, actor, limit)
	if _native_batch02_tactics():
		limit += (2 * int(_has_skill(actor, Dragon.Wound)) + Zhong.bonus(self, actor) + MouArmor.hand_bonus(self, actor)
			+ MouDisclose.cap_bonus(self, actor) + MouDaobing.armor_bonus(self, actor) + MouCrowd.hand_bonus(self, actor))
	if _native_batch02_tactics():
		limit = Raiders.hand_limit(self, actor, limit + Campaign.linked_bonus(self, actor))
	if _native_batch03():
		limit += SPExchange.added_hand(self, actor) + SPStock.hand_bonus(self, actor) + SPMomentum.limit_delta(self, actor) + SPChambers.hand_bonus(self, actor) + SPLinks.limit_bonus(self, actor) + SPPosts.limit_delta(self, actor)
	if _native_batch03():
		limit += Dress.stat(self, actor, 2)
	if _native_batch04():
		if Challenge4.barred(self,actor):limit+=1
		limit += Rulers4.bonus(self,actor)
		limit += Piles4.hand_bonus(self,actor)
		if _native_batch05() and _has_skill(actor,Frontier11.QI):limit += Frontier11.equip_count(self,actor)
		if _native_batch05():limit += Star10.limit(self,actor) + Province9.hand_delta(self,actor) + Appraise8.hand_delta(self,actor) + Mission8.limit(self,actor) + Books5.hand_bonus(self, actor) + House5.hand_delta(self,actor) + 2 * Ordinance5.bonus(self,actor,1) - Res5.cap_loss(self,actor)
	if _native_batch04() and (_has_skill(actor,YJDraw.ZONG) or (_native_batch05() and _has_skill(actor,Phases5.ZONG))):
		limit += YJDraw.groups(self)
	limit = Shi.hand_limit(self, actor, limit) if _native_batch02_shi() else limit
	if _native_batch04() and actor==_active:
		if _players[actor].get("b4_gold_cap_turn",-1)==_turn:limit-=int(_players[actor].get("b4_gold_cap",0))
		limit -= Handplay4.reduce_limit(self,actor)
		for id:int in _players[actor].hand:
			# Earlier cap providers already exclude phase-IV exemptions. Count a physical card exactly once.
			var newer:=Slander4.exempt(self,actor,id) or Stupa4.exempt(self,actor,id) or Fu4.ignore_limit(self,actor,id) or Supply4.exempt(self,actor,id) or Deck4.exempt(self,actor,id) or (_native_batch05() and (Mission8.exempt(self,actor,id) or Contest4.exempt(self,actor,id)))
			var older:bool=id in _hero_turn.get("luoshen_cards",[]) or MouDisclose.uncounted(self,actor,id)
			if newer and not older:limit+=1
			# A skill asking for the hand LIMIT (rather than how many hand cards may be kept) never counts exemptions.
			if not count_exempt and (newer or older or SPChambers.heart_exempt(self,actor,id) or SPLinks.exempt(self,actor,id)):limit-=1
	if not raw_limit and _native_batch05() and not Household19.holders(self,actor).is_empty():
		# Fix the limit itself; count separately the physical cards that need not be discarded.
		return int(_players[actor].max_hp)+(limit-_native_hand_limit(actor,initial,false,true) if count_exempt else 0)
	return limit


func _native_blocked_target(target: int, effect: String) -> bool:
	return NativeHero.blocks_target(self, target, effect) or (C.definition(effect).get("kind", "") == "delayed" and _native_sp_hidden_phases(target))


func _native_sp_prior_limit_exempt(actor: int, id: int) -> bool:
	if _native_batch04() and (Slander4.exempt(self,actor,id) or Stupa4.exempt(self,actor,id) or Fu4.ignore_limit(self,actor,id) or Supply4.exempt(self,actor,id) or Deck4.exempt(self,actor,id) or (_native_batch05() and (Mission8.exempt(self,actor,id) or Contest4.exempt(self,actor,id)))):return true
	return (actor == _active and id in _hero_turn.get("luoshen_cards", [])) or MouDisclose.uncounted(self, actor, id)


func _native_sp_board_equip_move(actor: int, received: bool) -> void:
	if not _native_batch03():
		return
	if received:
		if _native_batch04():Deck4.equipped(self,actor)
		if _native_batch05():Mission8.equipped(self,actor)
		SPMomentum.equip_changed(self, actor, SPMomentum.equip_count(self, actor) - 1)
	else:
		SPMomentum.equip_removed(self, actor)
		SPWard.equip_loss(self, actor)


func _native_note_card_loss(actor: int) -> void:
	if _native_batch05():Fields18.lost(self,actor)
	if _native_batch05():Command6.lost(self,actor)
	if _native_v4():
		NativeTurn._field_loss(self, actor)
	if _native_batch02_bingshi():
		Lu.lose(self, actor)


func _native_finish_hand_loss(actor: int, amount: int) -> void:
	if amount <= 0 or not _present(actor) or not _players[actor].hand.is_empty():
		return
	if _has_skill(actor, "jie_lianying"):
		_hero_pending.append([actor, "jie_lianying", amount])
	elif _has_skill(actor, "lianying") and not _hero_pending.has([actor, "lianying"]):
		_hero_pending.append([actor, "lianying"])


func _native_skip_draw(actor: int) -> void:
	NativeHero.after_draw_skipped(self, actor)
	if _native_batch02_tactics():
		_hero_turn.b36_did_skip_draw = true
	_enter_play_or_discard()


func _native_finish_provocation(actor: int, cards: Array, skill: String, provider := -1, nature := "") -> void:
	NativeTurn.provoked_sha(self, actor, cards, skill, provider, nature)


func _native_stage_hp_loss(actor: int, amount: int) -> void:
	if _native_v4():
		NativeTurn.after_hp_loss(self, actor, amount)


func _native_judge_field(f: Dictionary, actor: int, face: int, taken: bool) -> void:
	NativeTurn.judged(self, f, actor, face, taken)


func _native_phase_queue(entry: Array) -> bool:
	if not _native_v4():
		return false
	if entry[1] == "tuntian":
		return NativeTurn.drain_field(self, int(entry[0]))
	return NativeCard.queued(self, entry)


func _native_force_red_range(actor: int) -> bool:
	return NativeTurn.red_sha(self, actor)


func _native_hongyan_judge(f: Dictionary, actor: int, face: int) -> bool:
	return _native_batch02_board() and SecondBoard.offer_hongyan(self, f, actor, face)


func _native_judgment_override(id: int) -> String:
	if not _native_batch02_board():
		return ""
	if id == _judgment_commit_id:
		return _judgment_commit_suit
	var f := _native_judgment_frame(id)
	return String(f.get("b59_result_suit", f.get("b2_result_suit", "")))


func _native_judgment_frame(id: int) -> Dictionary:
	if not _frames.is_empty():
		var f: Dictionary = _frames.back()
		if _native_batch03() and f.kind in [SPJudge.FRAME, SPTalisman.FRAME]:
			f = f.get("judge", {})
		if f.get("kind") == "judge" and int(f.judged) == id:
			return f
	return {}


func _native_judgment_rank(id: int) -> int:
	if id == _judgment_commit_id:
		return _judgment_commit_rank
	return int(_native_judgment_frame(id).get("b59_result_rank", 0))


func _native_awaken_condition(actor: int, skill: String, natural: bool) -> bool:
	return DivineAwake.condition(self, actor, skill, natural)


func _native_dulie_judged(f: Dictionary, actor: int, face: int, taken: bool) -> void:
	DivineCourt.judged(self, f, actor, face, taken)


func _native_huishi_judged(f: Dictionary, actor: int, face: int, taken: bool) -> void:
	DivineAwake.judged(self, f, actor, face, taken)


func _native_divine_judged(f: Dictionary, target: int, face: int, taken: bool) -> void:
	Divine.judged(self, f, target, face, taken)


func _native_after_judge(f: Dictionary, actor: int, face: int) -> bool:
	return _native_v3() and NativeReaction.offer_songwei(self, f, actor, face)


func _native_guidao(f: Dictionary, actor: int) -> bool:
	return _native_v3() and NativeReaction.offer_guidao(self, f, actor)


func _native_offer_mou_huanshi(f: Dictionary, actor: int) -> bool:
	return MouFlow.offer_huanshi(self, f, actor)


func _native_mou_tiandu_judged(f: Dictionary, actor: int, face: int, taken: bool) -> void:
	MouDeck.judged(self, f, actor, face, taken)


func _native_extra_judged(f: Dictionary, actor: int, face: int, effect: String, taken: bool) -> void:
	if effect == Wind.JUDGE:
		Wind.judged(self, actor, face, taken)
	elif effect == NativeBattle.JUDGE:
		NativeBattle.judged(self, f, actor, face, taken)
	else:
		NativeReaction.judged(self, f, actor, face, taken)


func _native_sha_declared(f: Dictionary, target: int) -> bool:
	if _native_batch05() and Council19.sha_target(self,f,target):return true
	if _native_batch05() and Van18.designated(self,f,target):return true
	if _native_batch04() and Front4.sha_target(self,f,target):return true
	if _native_batch04() and Sha4.at_target(self,f,target):return true
	if _native_batch03() and Att.sha_target(self, f, target):
		return true
	if _native_batch03() and Hanhua.on_target(self, f, target):
		return true
	if _native_batch03() and (SPContest.sha_target(self, f, target) or SPHand.sha_declared(self, f, target)
			or SPStrike.offer_moukui(self, f, target) or SPExchange.offer_target(self, f, target)):
		return true
	if _native_batch02_tactics():
		if int(f.declare_index) + 1 == f.sha_targets.size() and Tempest.on_sha(self, f):
			return true
		DivineCourt.declared(self, f, [target])
		MouCoop.sha_target(self, f, target)
		MouMartial.declare_sha(self, f, target)
		MouElite.sha_declared(self, f, target)
		if MouStrike.on_sha_target(self, f, target):
			return true
		if Pindian.offer_mou_xianzhen(self, f, target) or Pindian.offer_mou_lieren(self, f, target):
			return true
	if _native_v5() and Restrict.sha_target(self, f, target):
		return true
	if _native_batch02_advanced() and YanYan.offer_yang(self, f, target):
		return true
	if _native_v4():
		NativeCard.sha_target(self, f, target)
		if NativeTurn.offer_xiangle(self, f, target):
			return true
	return _native_v3() and (Pindian.offer_sha_target(self, f, target)
		or NativeReaction.jiang_declared(self, f, target, int(f.declare_index))
		or (_native_batch02() and Second.liegong(self, f, target)))


func _native_retain_duel_reply(f: Dictionary, actor: int, cards: Array) -> bool:
	return _native_v3() and NativeBattle.retain_duel_reply(f, actor, cards)


func _native_awaken(actor: int) -> bool:
	return _native_v3() and NativeReaction.awaken(self, actor)


func _native_reaction_queued(actor: int, skill: String) -> bool:
	return _native_v3() and (NativeBattle.trim(self, actor) if skill == "buqu_trim" else NativeReaction.queued(self, actor, skill))


func _native_lord_judged(f: Dictionary, actor: int, judged: int, taken: bool) -> void:
	Lords.judged(self, f, actor, judged, taken)


func _append_native_lord_response(options: Array[Dictionary], actor: int, target: int, kind: String, parent: Dictionary) -> void:
	Lords.append_response(self, options, actor, target, kind, parent)


func _native_blocks_sha(target: int) -> bool:
	return NativeHero.blocks_target(self, target, "sha")


func _native_tongji_options(target: int, source: int) -> Array[Dictionary]:
	return Lords.tongji_options(self, target, source)


func _resolve_bagua(f: Dictionary, actor: int, judged: int, taken := false) -> void:
	if judged < 0:
		return
	var judged_face := Wu.face(self, actor, judged, true)
	if not taken:
		_to_discard(judged, String(judged_face.suit))
	var red := C.is_red(judged_face.suit)
	var result := {"actor": actor, "shown": judged_face, "red": red}
	if _pc_skills:
		result.effect = "bagua" # Identifies the final result across an intervening skill request.
	_emit("judge", result)
	if red:
		var fu := Yu.use_payload(self, actor, "shan", -1, "") if _native_batch02_bingshi() else {}
		_emit("respond", {"actor": actor, "target": f.source, "card": "shan", "virtual": true})
		if _native_batch02_bingshi():
			Yu.after_answer(self, actor, fu)
		_finish_dodge_use(f, actor)


func _snatch_card(actor: int, target: int, op: Dictionary, skill := "") -> int:
	var other := _players[target]
	var material := int(op.card)
	var zone := "hand"
	var lost_lion := false
	match op.action:
		"hidden":
			# Anonymous selection. No known ordering or card ID is sent.
			var eligible:Array=op.get("eligible_hand",other.hand)
			if eligible.is_empty():return -1
			material = int(eligible[_rng.pick(eligible.size())])
			_take(target, material)
		"remove_judgment":
			zone = "judgment"
			var entry := _detach_judgment(target, material)
			assert(not entry.is_empty())
		_:
			zone = "equipment"
			material = int(other[String(op.action).trim_prefix("remove_")])
			if (_advanced or _native_batch03()) and AE.prevent_leave(self, target, material, "snatch"):
				return -1
			lost_lion = _take(target, material)
	if _pc_junwei and _removed.has(material):
		return -1
	_gain_hand(actor, material)
	var gain := {"actor": actor, "target": target, "card": "shunshou", "zone": zone, "amount": 1}
	if not skill.is_empty():
		gain.erase("card")
		gain.skill = skill
	# Public cards were visible on the table. A hand transfer is never a
	# reveal; only the resulting hands of those seats show what changed.
	if zone != "hand":
		gain.shown = _public_card(material)
	_emit("snatch_taken" if skill.is_empty() else "skill_taken", gain)
	CV.after_gain(self, actor, 1)
	if lost_lion:
		_heal(target, target, "baiyin")
	return material


func _end_fire_without_damage(f: Dictionary, reason: String) -> void:
	f.step = "finish"
	_emit("fire_no_hit", {"actor": f.source, "target": f.target, "reason": reason})


func _give_collateral_weapon(f: Dictionary) -> void:
	f.step = "finish"
	var holder := int(f.target)
	var recipient := int(f.source)
	var id := int(_players[holder].weapon)
	if id < 0 or not _players[recipient].alive:
		return
	if (_advanced or _native_batch03()) and AE.prevent_leave(self, holder, id, "jiedao"):
		return
	_take(holder, id)
	if _pc_junwei and _removed.has(id):
		return
	_shu_give(holder, recipient, [id], "jiedao")
	_emit("collateral_given", {"actor": holder, "target": recipient, "card": "jiedao", "shown": _public_card(id)})
	CV.after_gain(self, recipient, 1)


func _shu_give(actor: int, target: int, cards: Array, skill: String) -> void:
	if Shu.enabled(self):
		ShuFlow.give(self, actor, target, cards, skill)
	else:
		_gain_hand_many(target, cards)
		if skill != "jiedao":
			_emit("skill_given", {"actor": actor, "target": target, "skill": skill, "amount": cards.size()})


func _country_prepare_done() -> void:
	if Shu.enabled(self):
		_shu.phase.reveal_done = true
	else:
		_advance_phase("judge")


func _shu_basic_use(actor: int, target: int, effect: String, nature: String) -> void:
	if effect == "sha":
		Gear.begin_sha(self, actor, target, [], "rende", true, [], false, 0, nature)
	else:
		_new_frame("card", {"source": actor, "target": target, "effect": effect, "material": -1, "pcgz_virtual": true})
		_emit("use", {"actor": actor, "target": target, "card": effect, "virtual": true, "materials": [], "skill_form": "rende"})


func _wu_virtual_fire(actor: int, target: int, effect: String) -> void:
	if effect == "sha":
		Gear.begin_sha(self, actor, target, [], "dushi", true, [], false, 0, "fire")
	else:
		_new_frame("card", {"source": actor, "target": target, "effect": effect, "material": -1, "pcgz_virtual": true})
		_emit("use", {"actor": actor, "target": target, "card": effect, "virtual": true, "materials": [], "skill_form": "dushi"})


func _play_card(actor: int, target: int, id: int, effect: String, skill: String,
		collateral_victim := -1, count_sha := true, declared_targets: Array = [], wine_rescue := false,
		already_ordered := false, granted_hand := false, sp4_jue_replay := false) -> void:
	if _native_batch05() and Hand16.form(skill) and effect in ["tao","jiu"]:
		var face:=Hand16.declared_face(self,actor,id,skill)
		_hero_turn.j16_jian_phase=Hand16.F.epoch(self)
		Ledger.skill(self,actor,Hand16.JIAN)
		var op:=_opt("use",id,target,effect,Hand16.JIAN)
		op.targets=[target]
		Transforms5.Cast.cast(self,actor,Hand16.JIAN,op,[id],not count_sha,{"wine_rescue":wine_rescue,"b5_declared_form":Hand16.JIAN,"j16_effective_face":face})
		return
	if _native_batch05() and Transforms5.uses(skill) and effect in ["sha", "tao", "jiu"]:
		Transforms5.commit(self, actor, skill, effect)
		Ledger.skill(self, actor, skill)
		var use_op := _opt("use", id, target, effect, skill)
		use_op.targets = declared_targets if not declared_targets.is_empty() else [target]
		Transforms5.Cast.cast(self, actor, skill, use_op, [id], not count_sha, {"wine_rescue": wine_rescue, "b5_declared_form": skill})
		return
	if _native_batch04() and skill==Testimony4.CI and effect in ["sha","tao","jiu"]:
		var ids:=Testimony4.take_committing(self,actor)
		if not ids.is_empty():
			var use_op:=_opt("use",int(ids[0]),target,effect,skill)
			use_op.targets=declared_targets if not declared_targets.is_empty() else [target]
			Testimony4.V.cast(self,actor,skill,use_op,ids,not count_sha,{"wine_rescue":wine_rescue,"b4_ci_declared":true})
		return
	if _native_batch04() and skill==Orders4.INK and effect in ["tao","jiu"]:
		Orders4.ink_basic(self,actor,target,effect,id,wine_rescue)
		return
	if _native_batch03() and Morph.is_tao(skill):
		Morph.commit_tao(self)
		if effect == "sha":
			Gear.begin_sha(self, actor, target, [id], Morph.TAO, count_sha, declared_targets, already_ordered, 0, Morph.nature(skill), -1, {"b89_tao": true})
			return
	if _native_batch03() and skill == Dress.XIU:
		Dress.use(self, actor, target, id, effect, declared_targets, wine_rescue)
		return
	if _native_batch03() and skill == Hanhua.MIAO:
		Hanhua.use_miao(self, actor, target, id, effect, count_sha, declared_targets)
		return
	if _pc_military and effect == "sha":
		if sp4_jue_replay:
			Gear.begin_sha(self, actor, target, [id], skill, false, declared_targets, true, 0, "", -1, {"sp4_jue_replay":true})
		else:
			Gear.begin_sha(self, actor, target, [id], skill, count_sha, declared_targets, already_ordered)
		return
	if id < 0 and _native_batch02_tactics() and skill == MouLiuBei.DE:
		MouLiuBei.use_basic(self, actor, target, effect, wine_rescue)
		return
	if _native_batch02_tactics():
		if skill == HeQi.SHAN:
			HeQi.note_duel(self, actor, target)
		elif effect == "tiesuo":
			MouShu.use_chain(self, actor, skill)
	var longdan := MouCoop.pay_longdan(self, actor, skill)
	var native_face := Wu.face(self, actor, id) if _native_v3() else {}
	var lender := _native_use_origin(actor, id)
	var native_hand: bool = _native_v4() and _native_is_real_use_hand(actor, id)
	var no_count := _native_first_suit_use(actor, [id], native_hand) or (_native_batch04() and Round4.first_hunt(self,actor,target))
	var lost_lion := false
	if not already_ordered:
		lost_lion = _native_take_for_use(actor, id, true, _native_batch02_bingshi() and C.definition(effect).kind in _equip_slots())
		_ordering.append(id)
	if lost_lion:
		_heal(actor, actor, "baiyin")
	if _pcgz:
		if not skill.is_empty():
			Practice.activate(self, actor, skill)
		if skill == "dushi":
			_wu.turn.dushi = true
		if skill == "duanliang" and _distance(actor, target) > 2:
			_practice.duanliang_locked = true
		elif effect in ["shunshou", "bingliang"] and _distance(actor, target) > 1 and _has_qicai(actor):
			Practice.trigger(self, actor, "qicai")
	if effect == "sha" and count_sha and not (_native_batch04() and Round4.first_hunt(self,actor,target)):
		_sha_used += 1
		if _sha_used > 1 and _has_skill(actor, "paoxiao"):
			_emit("skill", {"actor": actor, "skill": "paoxiao"})
	if not skill.is_empty() and skill != MouStrategy.DUAN:
		_emit("skill", {"actor": actor, "skill": skill})
	if target == _lord and target != actor and effect in ["sha", "juedou", "guohe", "shunshou", "huogong"]:
		_players[actor].threat = int(_players[actor].threat) + 1
	if effect == "ec_lianji":
		_players[actor].ec_lianji_turn = _turn
	var event_group := effect in E.GROUP_TRICKS
	var faction_group := _pc_factions and effect == "gz_kefuzhongyuan"
	var wenhe := (_variant == B.RULESET or _pc_junwei) and effect == B.WENHE
	if (event_group or effect == "tiesuo" or C.has_group_targets(effect) or (_pc_guozhan and effect == "gz_yiyi")
			or (_pc_shibei and effect in Sb.GROUP) or faction_group or wenhe):
		var targets: Array[int] = []
		if event_group:
			targets = EC.targets(self, actor, effect, declared_targets)
		elif effect == "gz_yiyi":
			targets = Country.targets_for_yiyi(self, actor)
		elif faction_group or (_pc_shibei and effect in Sb.GROUP):
			targets.assign(declared_targets)
		elif effect == "tiesuo" or (_supports_special_card(effect) and effect in C.Special.MULTI_PICK):
			targets.assign(declared_targets)
		else:
			for step in range(1 if C.PC_AOE_RESPONSES.has(effect) else 0, _seat_count):
				var seat := _seat_offset(actor, step)
				if _present(seat):
					targets.append(seat)
		if not event_group and E.is_yuanshou(_variant):
			targets = EC.targets(self, actor, effect, targets)
		if _native_v5():
			var black := not C.is_red(native_face.suit)
			targets = targets.filter(func(seat: int) -> bool: return _native_target_allowed(actor, seat, effect, black))
		if sp4_jue_replay:
			targets.assign([target])
		if _native_batch04() and skill==Design4.ZHAO:targets.erase(actor)
		_new_frame("card", {"source": actor, "target": -1, "effect": effect,
			"material": id, "targets": targets, "target_index": 0})
		if _native_batch04() and skill.is_empty():
			_frames.back().sp4_literal = true
			if sp4_jue_replay:_frames.back().sp4_jue_replay=true
		if _native_batch02_routes() and native_hand:
			_frames.back().b6_from_hand = true
		if _supports_special_card(effect) and effect in C.Special.GROUP:
			Sp.prepare_group(self, _frames.back())
		var used := {"actor": actor, "target": -1, "card": effect, "shown": native_face if _native_v3() else Wu.face(self, actor, id), "virtual": false}
		if _native_batch04() and skill==Design4.ZHAO:
			used.virtual=true;used.skill_form=skill;_frames.back().hero_played_skill=skill
		if _native_batch03() and Morph.is_tao(skill):
			used.virtual = true
			used.skill_form = Morph.TAO
			_frames.back().hero_played_skill = Morph.TAO
		if _pcgz and not skill.is_empty():
			_frames.back().pcgz_virtual = true
			used.virtual = true
		if (effect in ["taoyuan", "tiesuo", "gz_yiyi"] or (_supports_special_card(effect) and effect in C.Special.GROUP)
				or (_pc_shibei and effect in Sb.GROUP) or faction_group or event_group or wenhe):
			# The PC's intent rays show the complete announced targets.
			used.targets = targets.duplicate()
		if native_hand:
			used.native_hand = true
		if lender != actor:
			used.provider = lender
			used.source_skill = Lusu.HAO
		_emit("use", used)
	else:
		var frame := {"source": actor, "target": target, "effect": effect, "material": id}
		if _native_batch04() and skill.is_empty():
			frame.sp4_literal=true
			if sp4_jue_replay:frame.sp4_jue_replay=true
		if longdan:
			frame.b27_ld_used = true
		if _native_batch02_routes() and native_hand:
			frame.b6_from_hand = true
		if granted_hand:
			frame.b6_granted_hand = true
		if no_count:
			frame.b7_no_count = true
		if _native_v3() and not skill.is_empty():
			frame.hero_played_skill = skill
		if _native_hero_rules and skill == "jie_guose":
			_hero_turn.used.jie_guose = true
			frame.hero_jie_guose = true
		if _native_batch02_tactics() and skill == MouDaqiao.GUO:
			MouDaqiao.spent(self)
			frame.b17_mou_guose = true
		if _pcgz and not skill.is_empty():
			frame.pcgz_virtual = true
		var used := {"actor": actor, "target": target, "card": effect, "shown": native_face if _native_v3() else Wu.face(self, actor, id), "virtual": not skill.is_empty()}
		if _native_batch04() and skill==Design4.ZHAO:used.skill_form=skill
		if _native_batch03() and Morph.is_tao(skill):
			used.skill_form = Morph.TAO
			frame.hero_played_skill = Morph.TAO
		var nature := _natural_sha(id, effect, skill, "", actor)
		if not nature.is_empty():
			frame.nature = nature
			used.nature = nature
		if wine_rescue:
			frame.wine_rescue = true
			used.wine_rescue = true
		if _pc_wine and effect == "sha" and actor == _active and _players[actor].wine_ready:
			# Attach to the declared use, before any dodge/prevention.
			_players[actor].wine_ready = false
			frame.wine_boost = 1
			if _native_batch05():
				frame.j18_wines=int(_players[actor].get("j18_wines",1));frame.wine_boost=frame.j18_wines
				_players[actor].erase("j18_wines")
			used.wine_boost = frame.wine_boost
		if collateral_victim >= 0:
			frame.collateral_victim = collateral_victim
			used.collateral_victim = collateral_victim
		_new_frame("card", frame)
		if native_hand:
			used.native_hand = true
		if lender != actor:
			used.provider = lender
			used.source_skill = Lusu.HAO
		_emit("use", used)


func _native_declared_targets(f: Dictionary) -> Array:
	var target := int(f.target)
	return f.get("sha_targets", f.get("targets", [target] if target >= 0 else []))


func _native_virtual_trick(actor: int, effect: String, targets: Array, materials: Array, skill: String,
		collateral := -1, duel_bonus := 0, trigger_owner := -1, native_fields := {}) -> void:
	# Fixed-target virtual tricks use the same prohibition as printed group cards, before publishing targets.
	if _native_batch05() and C.has_group_targets(effect):
		targets=targets.filter(func(t:int)->bool:return not Wild7.barred(self,actor,t,effect))
		if targets.is_empty():return
	var declared_form := _native_batch05() and native_fields.has("b5_declared_form")
	var hand_material := not materials.is_empty() and (not declared_form or materials.all(func(id:int)->bool:return _native_is_real_use_hand(actor, id)))
	var lost_lion := false
	var faces: Array[Dictionary] = []
	_native_move_begin()
	for id: int in materials:
		faces.append(Wu.face(self, actor, id))
		if _take(actor, id, true):lost_lion = true
		_ordering.append(id)
	_native_move_end()
	var target := int(targets[0])
	var frame := {"source": actor, "target": target, "effect": effect, "material": int(materials[0]) if materials.size() == 1 else -1,
		"materials": materials.duplicate(), "hero_played_skill": skill, "b8_virtual_trick": true,
		"b6_from_hand": hand_material}
	frame.merge(native_fields, true)
	if duel_bonus > 0:
		frame.b9_duel_bonus = duel_bonus
	var event := {"actor": actor, "target": target, "card": effect, "targets": targets.duplicate(),
		"materials": faces, "virtual": true, "skill_form": skill}
	if C.has_group_targets(effect) or effect == "tiesuo" or targets.size() > 1:
		frame.targets = targets.duplicate()
		frame.target = -1
		frame.target_index = 0
		event.target = -1
	if collateral >= 0:
		frame.collateral_victim = collateral
		event.collateral_victim = collateral
	if hand_material:
		event.native_hand = true
	if trigger_owner >= 0:
		event.skill_owner = trigger_owner
	elif skill not in [Deng.JI, MouStrategy.DUAN]:
		Ledger.skill(self, actor, skill)
	_new_frame("card", frame)
	if _supports_special_card(effect) and effect in C.Special.GROUP:
		Sp.prepare_group(self, _frames.back())
	_emit("use", event)
	if declared_form and lost_lion:_heal(actor, actor, "baiyin")


func _resolve_xiantian(f: Dictionary, actor: int, face: int) -> void:
	EC.resolve_xiantian(self, f, actor, face)


func _begin_variant_judge(actor: int, effect: String) -> void:
	Skills.begin_judge(self, actor, effect)


func _resolve_variant_judge(f: Dictionary, actor: int, face: int) -> void:
	CV.armor_judged(self, f, actor, face)


func _native_dragon_strip(helper: int) -> void:
	Dragon.strip(self, helper)


func _native_dragon_loan_note(helper: int, ids: Array) -> void:
	_v5_state.b38_dragon_loan = {"actor": helper, "ids": ids.duplicate()}


func _native_dragon_loan_used(helper: int, ids: Array) -> bool:
	if not _native_batch02_tactics() or helper < 0:
		return false
	var pending: Dictionary = _v5_state.get("b38_dragon_loan", {})
	if int(pending.get("actor", -1)) != helper or pending.get("ids", []) != ids:
		return false
	_v5_state.erase("b38_dragon_loan")
	return true


func _native_dragon_sha(actor: int, target: int, ids: Array, counted: bool, targets: Array) -> void:
	Gear.begin_sha(self, actor, target, ids, Dragon.Fire, counted, targets, false, 0, "fire")


func _native_divine_pair_material(actor: int, id: int, effect: String) -> bool:
	return Campaign.form(self, actor, id).is_empty() and not Divine.wushen(self, actor, id) and not DivineRage.converts(self, actor, id) and not MouLiuBei.bound(self, actor, id) and MouMartial.material_form_allowed(self, actor, id, effect)


func _respond_option(actor: int, op: Dictionary, target: int, ordered := false, effect := "") -> void:
	var name := String(op.effective) if effect.is_empty() else effect
	if _native_batch03() and SPView.pair(op):
		SPView.respond_pair(self, actor, op, target, ordered, name)
	elif Dragon.pair(op):
		Dragon.respond(self, actor, op, target, ordered, name)
	else:
		_respond(actor, int(op.card), name, String(op.skill), target, ordered)


func _respond_sha(actor: int, op: Dictionary, target: int) -> void:
	if _native_batch03() and SPView.pair(op):
		var retained := _native_v3() and _native_retain_duel_reply(_frames.back(), actor, op.materials)
		_respond_option(actor, op, target, retained, "sha")
	elif Dragon.pair(op):
		var ordered := _native_v3() and _native_retain_duel_reply(_frames.back(), actor, Dragon.ids(op))
		_respond_option(actor, op, target, ordered, "sha")
	elif op.skill == A.XUAN:
		AE.respond_xuan(self, actor, target, op.materials)
	elif _native_batch02_tactics() and int(op.card) < 0 and op.skill == MouLiuBei.DE:
		MouLiuBei.respond(self, actor, target, "sha", String(op.get("nature", "")))
	else:
		var ordered := int(op.card) >= 0 and _native_v3() and _native_retain_duel_reply(_frames.back(), actor, [int(op.card)])
		_respond(actor, int(op.card), "sha", op.skill, target, ordered)


func _native_sp_pay_weijing(actor: int) -> void:
	SPTactics.wei_pay(self, actor)


func _respond(actor: int, id: int, card_type: String, skill: String, target: int, keep_ordered: bool = false) -> void:
	var j16_face:Dictionary={}
	if _native_batch05() and Hand16.form(skill):
		j16_face=Hand16.declared_face(self,actor,id,skill)
		_hero_turn.j16_jian_phase=Hand16.F.epoch(self)
		skill=Hand16.JIAN
	if _native_batch05() and Transforms5.uses(skill):
		Transforms5.commit(self, actor, skill, card_type)
	if _native_batch04() and skill==Testimony4.CI:
		Testimony4.pay_reply(self,actor,card_type,target,keep_ordered)
		return
	if _native_batch04() and skill==Book4.JI and card_type=="wuxie":
		Book4.record(self,actor,card_type)
		_emit("respond",{"actor":actor,"target":target,"card":card_type,"virtual":true,"skill_form":skill,"materials":[]})
		return
	if _native_batch04() and (skill==Orders4.FEI or Orders4.ink_form(skill)):
		if skill==Orders4.FEI or Orders4.ink_pay(self,actor,id,card_type):
			_emit("respond",{"actor":actor,"target":target,"card":card_type,"materials":[],"virtual":true,"skill_form":skill})
		return
	if _native_batch03() and skill == Dress.XIU:
		Dress.respond(self, actor, target, id, card_type)
		return
	if id < 0 and _native_batch03() and skill == SPTactics.WEI:
		SPTactics.wei_pay(self, actor)
		Ledger.skill(self, actor, SPTactics.WEI)
		_emit("respond", {"actor": actor, "target": target, "card": card_type, "virtual": true, "skill_form": skill})
		return
	if id < 0 and _native_batch02_tactics() and skill == Zhao.WU:
		Zhao.respond(self, actor, target, card_type)
		return
	if id < 0 and _native_batch02_tactics() and skill == MouLiuBei.DE:
		MouLiuBei.respond(self, actor, target, card_type)
		return
	var longdan := MouCoop.pay_longdan(self, actor, skill)
	var liaoshi := _native_pay_liaoshi(actor, skill)
	var native_face := Wu.face(self, actor, id) if _native_v3() else {}
	var lender := _native_use_origin(actor, id)
	var native_hand: bool = _native_v4() and _native_is_real_use_hand(actor, id)
	var fu := (Yu.use_payload(self, actor, card_type, id, String(native_face.get("suit", "")))
		if _native_batch02_bingshi() and card_type in ["shan", "tao", "jiu", "wuxie"] and skill not in ["guhuo", "jie_guhuo"] else {})
	var fang_paid := _native_batch03() and SPKin.response_pay(self, actor, skill)
	var already_ordered := _native_batch03() and skill == SPGrant.AO and id in _ordering
	var lost_lion := false if already_ordered else _native_take_for_use(actor, id)
	if _native_batch03():
		SPHand.reply(self, actor, target, skill, native_hand and lender == actor)
	if _native_batch02_routes():
		Huang.material_reply(self, lender, id, card_type, keep_ordered)
	if keep_ordered:
		if not already_ordered:
			_ordering.append(id)
	else:
		if already_ordered:
			_ordering.erase(id)
		_to_discard(id, String(native_face.get("suit", "")), card_type != "sha")
	if lost_lion:
		_heal(actor, actor, "baiyin")
	if not skill.is_empty():
		if _pcgz:
			Practice.activate(self, actor, skill)
		_emit("skill", {"actor": actor, "skill": MouCoop.LD if longdan else MouPhases.LIAO if liaoshi else skill})
	var response := {"actor": actor, "target": target, "card": card_type, "shown": native_face if _native_v3() else Wu.face(self, actor, id),
		"virtual": not skill.is_empty() or _is_fierce_peach(id)}
	var nature := _natural_sha(id, card_type, skill, String(native_face.get("suit", "")), actor)
	if _native_batch02_tactics() and card_type == "sha":
		nature = MouArcher.normalize_sha(self, actor, nature)
	if not nature.is_empty():
		response.nature = nature
	if native_hand:
		response.native_hand = true
	if lender != actor:
		response.provider = lender
		response.source_skill = Lusu.HAO
	if not j16_face.is_empty():
		response.materials=[native_face];response.shown=j16_face;response.j16_effective_face=j16_face;response.skill_form=Hand16.JIAN
	if _native_batch05() and Transforms5.uses(skill):response.skill_form=skill
	if _native_batch04() and skill==Piles4.JI:response.skill_form=skill
	if _native_batch04() and skill in [Design4.ZU,Design4.ZHAO]:
		_native_yj4_commit_form(actor,card_type,skill);response.skill_form=skill
	_emit("respond", response)
	if longdan and card_type in ["shan", "tao", "jiu"] and _present(actor):
		_draw(actor, 1)
	if _native_batch02_bingshi():
		Yu.after_answer(self, actor, fu)
	if _native_batch03():
		SPKin.response_finish(self, actor, fang_paid)


func _arm_mou_kanpo_reply(f: Dictionary, actor: int, card: String, details: Dictionary = {}) -> bool:
	if not _native_batch02_tactics():
		return false
	var pending := MouZhuge.pending_veto(self, actor, card)
	if pending.is_empty():
		return false
	pending.merge(details)
	f.b22_response = pending
	return true


func _resume_mou_kanpo_reply(f: Dictionary) -> bool:
	var pending: Dictionary = f.get("b22_response", {})
	if pending.is_empty():
		return false
	if MouZhuge.offer_veto(self, pending):
		return true
	f.erase("b22_response")
	var actor := int(pending.owner)
	match String(pending.card):
		"wuxie":
			_finish_counter_use(f, actor, int(pending.id), bool(pending.marked), bool(pending.unanswerable),
				String(pending.skill), bool(pending.canceled))
		"shan":
			if pending.canceled:
				_fail_card_target(f)
			else:
				_dodge_succeeded(f)
		"tao":
			if not pending.canceled:
				_finish_rescue_peach(f, actor)
			else:
				if _native_batch05():Forecast20.canceled_response(self,f,actor)
				f.erase("b77_rescue_bonus")
	return true


func _finish_counter_use(f: Dictionary, actor: int, id: int, marked: bool, unanswerable: bool, skill: String, canceled: bool) -> void:
	if _native_batch05():Xue5.counter_done(f,canceled)
	if canceled:
		f.cursor += 1
	else:
		if _native_batch02_tactics():
			f.b11_last_counter = actor
			f.erase("b41_counter_announced") # New counter, even when played by the same seat.
		if _native_batch04():
			var snapshot:Dictionary={}
			Debate4.stamp(self,snapshot,actor)
			f.sp4_counter_liedu=snapshot.get("jsrg_liedu",[])
		f.negated = not bool(f.negated)
		f.cursor = _seat_count if unanswerable or (_native_batch03() and _has_skill(actor, SPEdict.ZHEN)) else 0
	if marked:
		_hero_turn.b4_wanglie_lock = true
	if _native_v5():
		Cycle.counter_complete(self, actor, id)
	if _native_v4() and NativeCard.after_counter(self, actor):
		return
	if _has_skill(actor, "jizhi") and skill != "kanpo":
		_new_frame("jizhi", {"source": actor})


func _finish_rescue_peach(f: Dictionary, actor: int, fuyu_resolved:=false) -> void:
	if _native_batch05() and Forecast20.rescue(self,f,actor,fuyu_resolved):return
	if _native_batch05() and not fuyu_resolved and Wang11.rescue(self,f,actor):return
	var target := int(f.target)
	if _native_hero_rules and NativeHero.offer_jie_jiuyuan(self, actor, target):
		return
	var extra := int(_native_hero_rules and NativeHero.empowers_peach(self, actor, target))
	if _native_batch03():
		extra += int(f.get("b88_peach", 0))
		extra += int(f.get("b89_peach", 0))
		f.erase("b89_peach")
		f.erase("b88_peach")
	if _native_batch02_tactics():
		extra += MouGovern.peach_bonus(self, actor, target)
	_heal(actor, target, "", 1 + extra + int(f.get("b38_peach", 0)) + int(f.get("b77_rescue_bonus", false)))
	f.erase("b38_peach")
	f.erase("b77_rescue_bonus")


func _finish_dodge_use(f: Dictionary, actor: int) -> void:
	if not _arm_mou_kanpo_reply(f, actor, "shan"):
		_dodge_succeeded(f)


func _mou_kongcheng_judged(f: Dictionary, actor: int, id: int, taken: bool) -> void:
	MouZhuge.judged(self, f, actor, id, taken)


func _dodge_succeeded(f: Dictionary) -> void:
	if _native_batch05() and Vanguard7.rejects_dodge(self,f):
		f.step="dodge"
		return
	if _native_hero_rules:
		f.erase("hero_loan_failed")
	if _native_v3():
		NativeBattle.after_dodge(self, f)
	if Qun.enabled(self) and QunBattle.after_dodge(self, f):
		return
	_dodge_continuation(f)


func _dodge_continuation(f: Dictionary) -> void:
	if _native_hero_rules and f.effect == "sha" and NativeHero.needs_second(self, f, int(f.source)):
		f.armor_used = false
		return
	if _pcgz and Practice.needs_more(f, int(f.source)):
		if Shu.enabled(self):
			f.armor_used = false
		return
	if Shu.enabled(self) and f.has("sha_targets") and Shu.stage_dodge(self, f):
		return
	if _native_hero_rules and NativeHero.offer_mengjin(self, f):
		return
	_finish_dodge(f)


func _finish_dodge(f: Dictionary) -> void:
	if _native_v5():
		Restrict.sha_dodged(self, f)
	if _pc_junwei and f.effect == "sha":
		JW.responded_sha(f)
	if (_pc_yongjian or (_native_batch03() and f.get("nature", "") == "stab")) and Yongjian.stab_dodged(self, f):
		return
	if _native_batch03() and SPStrike.on_dodged(self, f):
		f.step = "sp_moukui_dodge_done"
		return
	if f.has("sha_targets"):
		Gear.dodged(self, f)
	else:
		f.step = _after_card_target(f)


func _qizheng_response(f: Dictionary) -> void:
	Sp.answer_qizheng(self, f, "sha")


func _resolve_yongjian_armor(f: Dictionary, actor: int, judged: int) -> void:
	Yongjian.resolve_armor_judge(self, f, actor, judged)


func _yongjian_sha_guard(f: Dictionary) -> void:
	Yongjian.begin_armor_judge(self, f)


func _announce_committed_restriction(f:Dictionary,target:int,counter:bool)->void:
	var is_counter_cast:=counter and int(f.get("b11_last_counter",-1))>=0
	var caster:=int(f.b11_last_counter) if is_counter_cast else int(f.source)
	if not _present(caster) or caster==target:return
	var mark:="b41_counter_announced" if is_counter_cast else "b41_card_announced"
	var heard:Array=f.get(mark,[])
	# Never ask whether a seat secretly holds a response. Lie Du has no target line.
	if SPStrike.FU not in heard and SPStrike.no_reply(self,f,target):
		heard.append(SPStrike.FU);f[mark]=heard;Ledger.skill(self,caster,SPStrike.FU)
	var blocked:Array=f.get("sp4_counter_liedu",[]) if is_counter_cast else f.get("jsrg_liedu",[])
	if Debate4.LIE not in heard and target in blocked and _has_skill(caster,Debate4.LIE):
		heard.append(Debate4.LIE);f[mark]=heard;Ledger.skill(self,caster,Debate4.LIE)


func _committed_court_no_reply(f:Dictionary,target:int)->bool:
	var blocked:=_native_court_no_reply(f,target)
	if blocked and _native_condition_hero_rules():_announce_committed_restriction(f,target,false)
	return blocked


func _native_court_no_reply(f: Dictionary, target: int, counter := false) -> bool:
	if _native_batch04() and Book4.cannot_answer(self,target,f,counter):return true
	if _native_batch04() and not counter and target in f.get("b4_cidai_blocked",[]):return true
	if _native_batch04() and not counter and target in f.get("sp4_luan_no_reply",[]):return true
	if _native_batch04() and not counter and Debate4.no_reply(f,target):return true
	return (_native_batch02_tactics() and DivineCourt.no_reply(self, f, target)) or (
		_native_batch03() and (SPStrike.no_reply(self, f, target) or SPTempo.no_reply(f, target)))


func _native_missed_reply(f: Dictionary, target: int) -> void:
	if _native_batch02_tactics() and not _native_court_no_reply(f, target):
		DivineAwake.missed(self, f, target)


func _fail_card_target(f: Dictionary) -> void:
	if f.effect in ["sha", "nanman", "wanjian"]:
		_native_missed_reply(f, int(f.target))
	f.step = _after_card_target(f)
	var source := int(f.get("shu_damage_source", f.source))
	if _native_batch02_tactics():
		source = MouCrowd.damage_source(self, f, source)
	var hit := {"source": source, "target": f.target, "material": f.material, "effect": f.effect}
	if _native_batch04() and f.effect=="sha" and f.has("sha_targets"):hit.sp4_sha_ref=int(f.id)
	if _native_v3() and f.get("hero_volley") == "jie_luanji":
		hit.hero_volley_frame = f.id
		hit.materials = f.materials
	elif (_native_v3() and f.get("hero_volley") == "luanji") or f.get("b8_virtual_trick", false):
		hit.materials = f.materials
	if f.has("nature"):
		hit.nature = f.nature
	if f.has("base_damage"):
		hit.amount = f.base_damage
	if _native_batch02_tactics() and int(f.get("b44_wei_bonus", -1)) == int(f.target):
		hit.amount = int(hit.get("amount", 1)) + 1
	if f.has("wine_boost"):
		hit.wine_boost = f.wine_boost
		hit.amount = int(hit.get("amount", 1)) + int(f.wine_boost)
	if Shu.current_hit(f).get("liegong_bonus", false) or (int(f.get("index", 0)) - 1 in f.get("b2_liegong_hits", [])):
		hit.amount = int(hit.get("amount", 1)) + 1
	if _pc_yongjian and f.get("yj_nvzhuang", false):
		hit.amount = int(hit.get("amount", 1)) + 1
	if _native_batch03() and f.effect == "sha" and int(f.source) >= 0:
		hit.amount = int(hit.get("amount", 1)) + Dress.basic_bonus(self, int(f.source))
		if f.has("sha_targets"):
			hit.amount += Att.sha_bonus(self, f, int(f.target))
			if _native_batch05():hit.amount+=int(f.get("b12_mang_bonus",0))
	if f.has("sha_targets"):
		hit.direct_sha = true
		if _native_batch05():Van18.hit(self,f,int(f.target),hit)
		if f.get("j17_hun_play",false) and source==int(f.get("j17_hun_source",-1)):hit.j17_fuhun_damage=true
		if f.has("j16_effective_face"):hit.j16_black=bool(f.get("black",false))
		hit.ignore_armor = f.ignore_armor
		hit.materials = f.materials
		if _native_hero_rules:
			hit.hero_red_sha = f.get("hero_red_sha", false)
	if _native_v5():
		Restrict.boost_hit(self, f, hit)
		if f.has("wusheng_spell_id"):
			hit.wusheng_spell_id = int(f.wusheng_spell_id)
	for mark: String in ["b27_pao", "b27_xie"]:
		if f.get(mark, false):
			hit[mark] = true
	if f.has("b10_xian_owner"):
		hit.b10_xian_card = int(f.id)
	if _native_batch02_tactics() and f.effect == "sha":
		MouStrike.classify_hit(self, f, hit)
	_new_frame("damage", hit)


func _duel_response(f: Dictionary, actor: int) -> void:
	if _native_hero_rules:
		f.erase("hero_loan_failed")
	if (_native_hero_rules and NativeHero.needs_second(self, f, int(f.other))) or (_pcgz and Practice.needs_more(f, int(f.other))):
		return
	f.duelist = f.other
	f.other = actor


func _fail_duel(f: Dictionary) -> void:
	if _native_batch02_tactics():
		Raiders.restore_event(self, int(f.other), int(f.duelist))
	_native_missed_reply(f, int(f.duelist))
	f.step = _after_card_target(f)
	var damage := {"source": f.other, "target": f.duelist, "material": f.material, "effect": "juedou"}
	if _native_batch05() and f.has("b9_feng_source"):damage.b9_feng_source=int(f.b9_feng_source)
	if f.get("b8_virtual_trick", false):
		damage.materials = f.materials
	if f.has("b9_duel_bonus"):
		damage.amount = 1 + int(f.b9_duel_bonus)
	if _native_hero_rules:
		damage.hero_duel_source = int(f.source)
		if _native_v3() and f.has("hero_duel_replies"):
			damage.hero_duel_replies = f.hero_duel_replies
	if WeiRules.enabled(self):
		damage.wei_card_source = int(f.source)
	if _native_batch02_tactics():
		MouStrike.classify_hit(self, f, damage)
	_new_frame("damage", damage)


func _can_recover(target: int) -> bool:
	var p := _players[target]
	return _present(target) and int(p.hp) < int(p.max_hp)


func _heal(actor: int, target: int, from_card := "", amount := 1) -> void:
	if not _can_recover(target):
		return
	var p := _players[target]
	if _native_batch04() and amount>0 and Stupa4.sect(self,actor):
		amount+=1
		if _native_form_rules():
			var sect_spell:=Stupa4.sect_id(self,actor)
			_form_cue(actor,sect_spell,sect_spell-1443)
	var applied := mini(amount, int(p.max_hp) - int(p.hp))
	p.hp = int(p.hp) + applied
	var change := {"actor": actor, "target": target, "amount": applied}
	if not from_card.is_empty():
		change.card = from_card
	if _native_batch03():
		SPKin.heal(self, actor, target, applied)
	_emit("heal", change)
	if _native_v3():
		NativeBattle.on_heal(self, target)


func _kill(source: int, target: int, reason := "death", before_reveal := true) -> void:
	if _native_batch03() and Court.enter_rest(self, target, reason):
		return
	if before_reveal and _native_batch03() and SPTrial.before_death(self, source, target, reason):
		return
	var victim := _players[target]
	if _native_batch03():
		if _native_batch04():
			victim.erase("yj4_zhui_death")
			victim.erase("b4_mob_dead")
			if _native_batch05():victim.erase("b5_jue_death")
			if _native_batch05():victim.erase("b9_chou_dead")
		SPLegacy.reset_death(self, target)
		SPPolicy.remove_shared(self, target)
	victim.alive = false
	if _native_batch05():
		Front12.clear_marks(self,target);victim.erase("b12_chen_seen")
		Star10.clear(self,target);victim.erase("b10_fear")
	if _pc_chain:
		victim.linked = false
	if _pc_wine:
		victim.wine_ready = false
	if _pc_guozhan:
		Country.reveal(self, target, 3, true)
	_emit("ma_npc_retire" if reason == "possession" else "death", {"actor": target, "source": source, "role": victim.role})
	if _native_batch04():
		Gold4.clear_mark(victim)
		victim.erase("b4_gold_stock")
	if _native_batch04():Challenge4.death(self,target,reason)
	if _native_batch03():
		SPTrial.revealed(self, target)
	if _native_batch02_tactics() and reason != "possession":
		Diplomacy.teacher_death(self, target)
		Raiders.death(self, target)
		DivineCourt.death(self, target)
		MouShu.cleanup(self, target)
		MouGan.cleanup(self, target)
		MouRenQi.cleanup(self, target)
		MouDaqiao.cleanup(self, target)
		MouLiuBei.on_death(self, source, target)
		MouJiang.cleanup(self, target)
		MouShang.on_death(self, target)
		MouWei.on_death(self)
		MouArcher.killed(self, source)
		ShanLi.death(self, target)
	if _native_batch02_bingshi():
		WeiYan.on_kill(self, source, target)
	if Qun.enabled(self) and QunBattle.offer_death(self, source, target, reason):
		return
	if _native_v3() and NativeReaction.begin_death(self, source, target, reason):
		return
	_after_death_skills(source, target, reason)


func _after_death_skills(source: int, target: int, reason: String) -> void:
	if _native_batch05() and Min12.death(self,source,target,reason):return
	if _native_batch05():Wen9.killed(self,source,target)
	if _native_batch05() and Oath5.death(self,source,target,reason):return
	if _native_batch05() and Strings5.death(self,source,target,reason):return
	if _native_batch04() and Seal4.death(self,source,target,reason):return
	if _native_batch04() and Mobil4.death(self,source,target,reason):return
	if _native_batch04() and Counsel4.death(self,source,target,reason):return
	if _native_batch04():Mission4.death(self,source,target,reason)
	if _native_batch04():Court4.death(self,target)
	if _native_batch03():
		SPChambers.on_death(self, target)
		if SPLegacy.death(self, source, target, reason):
			return
	if _native_batch02_tactics() and (Divine.on_death(self, source, target, reason) or DivineAwake.on_death(self, source, target, reason)):
		return
	if WeiComplete.enabled(self) and WeiComplete.offer_death(self, source, target, reason):
		return
	if _native_hero_rules and NativeHero.offer_polu(self, source, target, reason):
		return
	if _one!=null and DSkills.before_cleanup(self,source,target,reason):return
	_finish_death(source, target, reason)


func _clear_departed_cards(target: int, reason: String) -> void:
	var victim := _players[target]
	if _native_batch03():
		Att._restore_parked(self, target)
	if _native_v3():
		NativeBattle.cleanup(self, target)
	if _native_v4():
		NativeTurn.cleanup(self, target)
		NativeCard.cleanup(self, target)
	if _native_v5():
		if _native_batch04():
			Strat4.cleanup(self,target,false)
			War4.cleanup(self,target)
			Piles4.cleanup(self,target)
			if _native_batch05():Books5.cleanup(self, target)
			Fu4._clear(self,target)
			Letter4.cleanup(self,target)
			Stupa4.cleanup(self,target)
			Decree4.cleanup(self,target)
			FieldCards4.cleanup(self,target)
			if _native_batch05():Forecast20.clear(self,target)
			if _native_batch05():Household19.before_death(self,target)
			Front4.cleanup(self,target)
			Classics4.cleanup(self,target)
			YJSeal.cleanup(self,target)
		Ledger.cleanup(self, target)
	if _native_batch02_tactics():
		Cao.cleanup(self, target)
		Divine.cleanup(self, target)
		DivineRage.cleanup(self, target)
	for id: int in victim.hand.duplicate():
		_discard_held(target, id, reason)
	for slot in _equip_slots():
		_discard_equipment(target, slot, reason)
	if Shu.enabled(self):
		ShuFlow.cleanup_death(self, target)
	if Wu.enabled(self):
		Wu.restore_as_general(self, target)
	if _pc_delayed:
		for pending: Dictionary in victim.judgment.duplicate():
			_remove_judgment(target, int(pending.id), "death_judge")


func _finish_death(source: int, target: int, reason: String) -> void:
	var victim := _players[target]
	_clear_departed_cards(target, reason)
	if _one!=null:
		Sup.book_death(self,target)
		return
	if _variant in MA.RULESETS:
		Mid.after_departure(self, target)
		return
	if not _duel_setup.is_empty():
		_finish(Duel.winner(_players))
		return
	if _pc_guozhan:
		Country.death_rewards(self, source, target)
		if _pc_junwei and (JW.dying_camp(self, target) or JW.awaiting_death(self)):
			return
		if not Qun.enabled(self):
			Country.check_end(self)
		return
	if E.is_yuanshou(_variant):
		if E.is_commander(target):
			_finish("ys_b" if target % 2 == 0 else "ys_a")
		return
	if _variant in [V.HULAO, A.MYTH]:
		if target == 0 or target == 3:
			_finish("boss" if target == 0 else "coalition")
		return
	if source >= 0 and _players[source].alive:
		if victim.role == "fan":
			_emit("reward", {"actor": source, "amount": 3})
			_draw(source, 3)
		elif victim.role == "zhong" and source == _lord:
			_emit("penalty", {"actor": source})
			for id: int in _players[source].hand.duplicate():
				_discard_held(source, id, "penalty")
			for slot in _equip_slots():
				_discard_equipment(source, slot, "penalty")
	if _native_batch03():
		SPBlood.death(self, source, target)
		SPRaid.cleanup(self, target)
		SPParcel.cleanup(self, target)
		SPMomentum.cleanup(self, target)
	if _native_batch02_tactics():
		MouElite.death_reward(self, source, target)
		# Let a death-triggered 武魂 and all deaths it causes settle before victory.
		if Divine.settling_death(self):
			return
	var alive: Array[Dictionary] = []
	for p in _players:
		if p.alive or (_native_batch03() and Court.waiting(p)):
			alive.append(p)
	if not _players[_lord].alive and not (_native_batch03() and Court.waiting(_players[_lord])):
		if alive.is_empty():
			_finish("draw")
		elif alive.size() == 1 and alive[0].role == "nei":
			_finish("nei")
		else:
			_finish("fan")
	elif not alive.any(func(p: Dictionary) -> bool: return p.role in ["fan", "nei"]):
		_finish("lord")


func _finish(winner: String) -> void:
	_winner = winner
	_choice = {}
	if _pc_wine:
		_players[_active].wine_ready = false
	if _native_batch03():
		for i in range(_frames.size() - 1, -1, -1):
			if _frames[i].has("harvest_cards"):
				_close_harvest(_frames[i])
	elif not _frames.is_empty() and _frames[0].has("harvest_cards"):
		_close_harvest(_frames[0])
	if _pc_special or _native_batch05():
		for f: Dictionary in _frames:
			if f.has("sp_reveal"):
				Sp.restore_reveal(self, f)
	if Shu.enabled(self):
		for frame in _frames:
			_raw_discard_many(frame.get("shu_private", []))
	if _native_hero_rules:
		for frame: Dictionary in _frames:
			_raw_discard_many(frame.get("hero_private", []))
	_frames.clear()
	_yj_moves.clear()
	_rel_losses.clear()
	_jw_pearl_pending.clear()
	if _native_hero_rules:
		_hero_pending.clear()
	for id in _ordering:
		_settle_shown_material(id, &"discard")
	_raw_discard_many(_ordering)
	_ordering.clear()
	_advance_phase("finished")
	_emit("match_end", {"winner": winner})


func _gain_hand(actor: int, id: int, source_skill := "", observe_batch := true) -> void:
	if _native_batch05():Wild7.gained(self,actor,[id])
	if _native_batch05():Fields18.gain(self,actor,[id])
	if _native_batch05():Post9.clear_gains(self,[id])
	if _native_batch05():Xue5.gained(self,actor,[id],source_skill)
	if _native_batch05():Phases5.leave_ordering(self, id, false)
	_players[actor].hand.append(id)
	if _native_batch05() and observe_batch:_native_b5_hand_gain(actor,[id])
	if _native_batch04():
		Records4.gained(self,actor,[id])
		Decree4.gained(self,actor,1)
		Supply4.gained(self,actor,[id])
		Counsel4.wake(self,actor)
	if _native_batch03():
		SPContest.gain_hand(self, actor, 1)
		if observe_batch:
			Dress.receive(self, actor, [id])
	if _native_batch02_tactics():
		MouDeck.note_gain(self, actor, id)
		MouRenQi.gained(self, actor, id)
		Cheng.note_gain(self, actor, source_skill)
		Zhou.note_gain(self, actor)
		if observe_batch:
			MouShu.observe_gain(self, actor)
			MouFlow.note_gain(self, actor, [id], source_skill)
	if _native_batch02_routes():
		Huang.on_gain(self, id)
	if _native_batch02_bingshi():
		Lu.gain(self, actor)
	if _native_v5():
		Ledger.on_gain(self, actor)


func _gain_hand_many(actor: int, ids: Array, source_skill := "") -> void:
	if _native_batch05():Wild7.gained(self,actor,ids)
	if _native_batch05():Fields18.gain(self,actor,ids)
	if _native_batch05():Post9.clear_gains(self,ids)
	if _native_batch05():Xue5.gained(self,actor,ids,source_skill)
	if _native_batch05():
		for id: int in ids:Phases5.leave_ordering(self, id, false)
	_players[actor].hand.append_array(ids)
	if _native_batch05():_native_b5_hand_gain(actor,ids)
	if _native_batch04():
		Records4.gained(self,actor,ids)
		Decree4.gained(self,actor,ids.size())
		Supply4.gained(self,actor,ids)
		if not ids.is_empty():Counsel4.wake(self,actor)
	if _native_batch03():
		SPContest.gain_hand(self, actor, ids.size())
		Dress.receive(self, actor, ids)
	if _native_batch02_tactics() and not ids.is_empty():
		for id: int in ids:
			MouDeck.note_gain(self, actor, id)
			MouRenQi.gained(self, actor, id)
		Cheng.note_gain(self, actor, source_skill)
		Zhou.note_gain(self, actor)
		MouShu.observe_gain(self, actor)
		MouFlow.note_gain(self, actor, ids, source_skill)
	if _native_batch02_routes():
		for id: int in ids:
			Huang.on_gain(self, id)
	if _native_batch02_bingshi() and not ids.is_empty():
		Lu.gain(self, actor)
	if _native_v5() and not ids.is_empty():
		Ledger.on_gain(self, actor)


func _native_sp_group_loss(actor: int, ids: Array) -> void:
	if _native_batch05() and not ids.is_empty():Min12.loss(self,actor,ids)
	if _native_batch04():Gate4.lost(self,ids)
	if _native_batch03():
		SPSupply.note_loss(self, actor, ids)
		SPLinks.note_loss(self, actor, ids)
		SPGrant.note_loss(self, actor, ids)


func _native_b5_hand_gain(actor:int,ids:Array)->void:
	Fa11.gained(self,actor,ids)
	Cao15.gain(self,actor,ids)


func _native_sp_group_gain(actor: int, ids: Array, origin: String) -> void:
	if _native_batch04():Classics4.gained(self,ids)
	if _native_batch04():Gift4.gained(self,actor,ids)
	if _native_batch03():
		SPSupply.note_gain(self, actor, ids, origin)
		SPLinks.gained(self, actor, ids)
		Counsel.gain(self, actor, ids, origin)


func _native_sp_supply_draw(actor: int, origin: String) -> void:
	_draw(actor, 1, [], origin)


func _draw(actor: int, amount: int, receipt: Array = [], origin := "", from_end := -1) -> void:
	var count := 0
	var earned: Array[int] = []
	var drawn: Array[int] = []
	var bottom := (from_end == 1) if from_end >= 0 else (_native_v5() and Cycle.bottom_draw(self, actor))
	for _i in range(amount):
		var id := _pop_bottom() if bottom else _pop_draw()
		if id < 0:
			break
		if _native_batch05():Fields18.forget(self,id)
		drawn.append(id)
		_gain_hand(actor, id, origin, false)
		if _pc_yongjian or _native_batch02_tactics():
			earned.append(id)
		if _native_batch02_shi():
			receipt.append(id)
		count += 1
	if count > 0:
		if _native_batch05():_native_b5_hand_gain(actor,earned)
		if _native_batch02_tactics():
			MouShu.observe_gain(self, actor)
			MouFlow.note_gain(self, actor, earned, origin)
		_emit("draw", {"actor": actor, "amount": count}, false, drawn)
		if bottom and from_end < 0 and _native_committed_passive_rules():
			Ledger.skill(self, actor, "cunmu")
		if _native_batch03():
			if _native_batch04():Court4.drawn(self,actor,origin)
			SPLegacy.drawn(self, actor, origin)
		if _pc_yongjian:
			Yongjian.queue_draw(self, actor, earned)
		CV.after_gain(self, actor, count)


func _replenish_deck() -> void:
	if _deck.is_empty() and not _discard.is_empty():
		_deck.append_array(_discard)
		if _native_batch05():
			_hero_turn.erase("b5_jian_armors")
			_hero_turn.erase("b5_li_discards")
		_discard.clear()
		_rng.shuffle(_deck)
		_emit("shuffle")


func _pop_draw() -> int:
	_replenish_deck()
	return -1 if _deck.is_empty() else int(_deck.pop_front())


func _pop_bottom() -> int:
	_replenish_deck()
	return -1 if _deck.is_empty() else int(_deck.pop_back())


func _standard_sha_limit(actor: int, weapon: String) -> int:
	var bonus := int(_hero_turn.get("v4_zhajiang", 0)) if NativeTurn.red_sha(self, actor) else 0
	if _native_batch03():
		if _native_batch05():bonus+=Van18.extra_uses(self,actor)
		bonus += SPVitals.extra_sha(self, actor)
		bonus += Dress.stat(self, actor, 1)
		if _native_batch04():
			if _native_batch05() and Phases5.mode(self,actor)<0:bonus += 1
			if _native_batch05():bonus+=Vanguard7.sha_bonus(self,actor)
			if YJDraw.mode(self,actor)<0:
				bonus += 1
			bonus += int(Gold4.mark(self,actor)==1093)
			bonus += Rulers4.bonus(self,actor)
			bonus += Sha4.extra(self,actor)
			bonus += int(_has_skill(actor,Court4.BAH))
			bonus -= Piles4.sha_penalty(self,actor)
			var stars := Omens4.stars(self, actor)
			bonus += int(2 in stars) - int(1 in stars)
		if _native_batch04() and _has_skill(actor, SPFour.JIN):
			bonus += 1
	if _native_batch02():
		bonus += Second.qimou_bonus(self, actor)
	if _native_batch02_advanced():
		bonus += int(_players[actor].get("b3_yanyan_extra_sha", 0))
	if _native_batch02_bingshi():
		bonus += WeiYan.sha_bonus(self, actor)
	if _native_batch02_tactics():
		bonus += Zhong.bonus(self, actor) + DivineRage.quota_bonus(self, actor) + DivineCourt.shenzhu_bonus(self, actor) + Raiders.camp_bonus(self, actor)
	if _native_batch02_tactics():
		bonus += MouArmor.sha_bonus(self, actor) + MouLiuBei.bonus(self, actor) + int(MouYangWei.live(self, actor)) + MouShang.sha_bonus(self, actor)
	return Practice.sha_limit(self, actor, weapon) + int(Wu.tianyi(self, actor)) + Pindian.extra_sha(self, actor) + bonus + (Restrict.extra_sha(self, actor) if _native_v5() else 0)


func _sha_in_range(actor: int, target: int, weapon: String, spend_mount := false, real_range := false, free_distance := false, rank_range := 0, range_materials:Array = []) -> bool:
	if (target == actor or not _present(target) or (_native_hero_rules and NativeHero.blocks_target(self, target, "sha"))
			or (_native_batch02_shi() and ShiAttack.blocks_target(self, actor, target))):
		return false
	if not real_range and not _native_target_allowed(actor, target, "sha"):
		return false
	if _native_batch05() and not real_range and Phases5.mode(self,actor)<0:return true
	if _native_batch04() and not real_range and _has_skill(actor, SPFour.JIN):
		return true
	if _native_batch03() and SPRaid.reaches(self, actor, target):
		return true
	if _native_batch02_tactics() and (DivineCourt.reaches(self, actor, target) or (not real_range and DivineCourt.unlimited(self, actor, target))):
		return true
	if _native_v3() and not real_range:
		if Pindian.sha_blocked(self, actor):
			return false
		if _native_batch04() and YJDraw.mode(self,actor)<0:
			return true
		if (Pindian.extra_sha(self, actor) > 0 or NativeCard.first_unlimited_distance(self, actor)
				or Restrict.no_range(self, actor, target) or (_native_batch04() and Round4.hunt_range(self,actor,target)) or _native_sp_unrestricted(actor, target, "sha") or free_distance or (_native_batch03() and (ShanJia.no_distance(self, actor) or SPPhase.range_free(self, actor) or SPCharge.unlimited_range(self, actor)))
				or (_native_batch02_tactics() and (MouMartial.range_exempt(self, actor, target, "sha") or MouCoop.wide_sha(self, actor, weapon)))
				or (_native_batch02_routes() and _has_skill(actor, Huang.CHI))
				or (_native_batch02_tactics() and (Zhong.unrestricted(self, actor) or Zhao.ranged(self, actor) or MouYangWei.live(self, actor))) or _native_zha_ready(actor)):
			return true
	return _native_attack_contains(actor,target,_distance(actor, target, spend_mount) <= maxi(rank_range, _attack_reach(actor,weapon,spend_mount,range_materials)))


func _native_attack_contains(source:int,target:int,natural:bool)->bool:
	return natural or (_native_batch04() and Rulers4.lord_reach(self,source,target))


func _attack_reach(actor: int, weapon: String, spending_mount := false, range_materials:Array = []) -> int:
	if _native_batch05() and Martial13.wide(self,actor,spending_mount,range_materials):return 999
	if _native_batch04() and YJField.wide(self,actor):
		return 999
	var reach := _weapon_printed_range(actor, weapon)
	if _native_batch05():reach += Ordinance5.bonus(self,actor,2)
	if _native_batch04() and _has_skill(actor,Sha4.ZHEN):reach+=1
	if _pc_guozhan:
		reach += Country.bonus_reach(self, actor)
	if _native_batch02_tactics():
		reach += MouArcher.reach_bonus(self, actor) + MouLiuBei.bonus(self, actor) + MouStrike.range_bonus(self, actor)
	return maxi(0,reach+Mobil4.reach(self,actor)) if _native_batch04() else reach


func _weapon_printed_range(actor: int, weapon: String) -> int:
	var reach := 4 if weapon == "pc_wushuangfangtianji" else int(M.RANGES.get(weapon, Y.WEAPON_RANGES.get(weapon, 1)))
	if weapon == EC.PILICHE:
		reach = 9
	elif weapon == MA.CROSSBOW:
		reach = 3
	if (_advanced or _native_batch03()) and A.REACH.has(weapon):
		reach = A.REACH[weapon]
	if _pc_guozhan:
		reach = int(Gz.RANGE.get(weapon, Shibei.RANGES.get(weapon, reach)))
		if _pc_relics:
			reach = Rel.weapon_reach(self, actor, weapon, reach)
		if _pc_junwei:
			reach = int(J.WEAPON_RANGE.get(weapon, reach))
	return reach


func _present(seat: int) -> bool:
	return _players[seat].alive and (not _pc_shibei or not _players[seat].sb_away)


func _reveal_locked(seat: int) -> bool:
	return (_pc_shibei and Sb.reveal_locked(self, seat)) or Qun.reveal_locked(self, seat)


func _distance(from: int, to: int, spend_mount := false, spend_field := false) -> int:
	if _pc_shibei and (not _present(from) or not _present(to)):
		return 999
	if _native_batch04() and Front4.fixed_one(self,from,to):return 1
	if Wu.distance_one(self, from, to) or (_native_batch03() and (SPStrike.distance_one(self, from, to) or SPHand.distance_one(self, from, to) or SPPhase.distance_one(self, from, to))):
		return 1
	var living: Array[int] = []
	for offset in _seat_count:
		var seat := _seat_offset(0, offset)
		if _present(seat):
			living.append(seat)
	var delta := absi(living.find(from) - living.find(to))
	var distance := mini(delta, living.size() - delta)
	if _pc_military and from != to:
		if _pc_yongjian and _equipment(to, "offensive_mount") == "numa":
			return 1
		var inbound := int(_players[to].defensive_mount)
		var outbound := int(_players[from].offensive_mount)
		if _pc_relics:
			inbound = maxi(inbound, int(_players[to].combined_mount))
			outbound = maxi(outbound, int(_players[from].combined_mount))
		distance += int(inbound >= 0)
		if not spend_mount and outbound >= 0:
			var mount: String = _cards[outbound].type
			distance -= 3 if mount == J.SIX else (2 if mount == "pc_shenjuchitu" else 1)
		if (_native_hero_rules and _has_skill(from, "mashu")) or (Shu.enabled(self) and _has_skill(from, "mashu") and Shu.known(self, from, "mashu")):
			distance -= 1
		if _native_v4():
			distance -= NativeTurn.distance_bonus(self, from, spend_field)
		if _native_batch02():
			distance -= Second.qimou_bonus(self, from)
		if _native_batch02_tactics():
			distance += MouMartial.distance_delta(self, from, to)
			if _has_skill(to, Divine.FEI):
				distance += 1
		if _native_batch04():
			if _native_batch05():distance-=Ben21.reduction(self,from)
			distance += Front4.distance_delta(self,from)
			distance += Gate4.distance(self,from,to)
			if _native_batch05():distance+=Hand16.distance(self,from,to)
			if _native_batch05():distance += Frontier11.distance(self,from,to)
			distance += War4.distance(self,from,to)
			distance += YJField.distance(self, from, to)
		if _native_batch03():
			distance += SPStock.distance_bonus(self, from, to) + SPRaid.distance_delta(self, to) + SPLegacy.distance(self, from)
		return maxi(1, distance)
	return distance


func _seat_offset(origin: int, offset: int) -> int:
	var order: Array = _v5_state.get("b45_seating", [])
	if order.is_empty():
		return posmod(origin + offset, _seat_count)
	return int(order[posmod(order.find(origin) + offset, _seat_count)])


func _seat_delta(origin: int, target: int) -> int:
	var order: Array = _v5_state.get("b45_seating", [])
	if order.is_empty():
		return posmod(target - origin, _seat_count)
	return posmod(order.find(target) - order.find(origin), _seat_count)


func _next_normal_turn(seat: int) -> int:
	return Court.turn_next(self, seat) if _native_batch03() else _next_alive(seat)


func _next_alive(seat: int) -> int:
	for offset in range(1, _seat_count + 1):
		var candidate := _seat_offset(seat, offset)
		if _present(candidate):
			return candidate
	return -1


func _equip_slots() -> Array:
	return Rel.SLOTS if _pc_relics else M.SLOTS


func _owned_cards(actor: int) -> Array[int]:
	var p := _players[actor]
	var result := _hand_materials(actor)
	for slot in _equip_slots():
		var id := int(p.get(slot, -1))
		if id >= 0:
			result.append(id)
	return result


func _cargo_for(actor: int) -> Array:
	return _ox_cargo.get(int(_players[actor].get("treasure", -1)), [])


func _hand_materials(actor: int) -> Array[int]:
	var cards: Array[int] = _players[actor].hand.duplicate()
	if _pc_military and (not _pc_relics or _equipment(actor, "treasure") == "muniu"):
		cards.append_array(_cargo_for(actor))
	return cards


func _is_hand_material(actor: int, id: int) -> bool:
	return ((_native_batch05() and Bells10.usable(self,actor,id)) or _players[actor].hand.has(id) or (_pc_military and (not _pc_relics
		or _equipment(actor, "treasure") == "muniu") and _cargo_for(actor).has(id))
		or (_native_batch02_tactics() and ((MouZhuge.is_star(self, actor, id) and _has_skill(actor, MouZhuge.STAR))
			or (MouMartial.is_hu(self, actor, id) and _has_skill(actor, MouMartial.YI)))))


func _armor_effects_enabled(actor: int) -> bool:
	return not _native_batch02_tactics() or not DivineRage.armor_disabled(self, actor)


func _native_yj4_petals(owner:int,id:int,suit:String)->void:
	FieldCards4.petals(self,owner,id,suit)


func _native_yj4_reverse_payment(actor:int,target:int,key:String,counted:bool,targets:Array,bonus:int,fields:Dictionary)->bool:
	if not _native_batch04() or key!=FieldCards4.REVERSE or fields.get("b4_reverse_paid",false):return false
	FieldCards4.reserve(self,actor,target,counted,targets,bonus,fields)
	return true


func _native_yj4_front_dodged(f:Dictionary)->bool:
	return _native_batch04() and Front4.dodged(self,f)


func _native_yj4_armor_bypass(source:int,target:int) -> bool:
	return _native_batch04() and (Contest4.marked(self,source,target) or (source!=target and Front4.pierced(self,source)))


func _effect_armor(actor: int) -> String:
	if _native_batch04() and Contest4.ignores_armor(self,actor,Front4.pierced(self,_active)):return ""
	if not _armor_effects_enabled(actor):
		return ""
	var worn := _equipment(actor, "armor")
	return SPStock.armor(self, actor) if worn.is_empty() and _native_batch03() else worn


func _equipment(actor: int, slot: String) -> String:
	var id := int(_players[actor].get(slot, -1))
	return "" if id < 0 else String(_cards[id].type)


func _hero_profile(hero: String) -> Dictionary:
	if _native_hero_rules:
		return HeroBatch.profile(hero)
	if hero == MA.WUGANG:
		return MA.WUGANG_PROFILE
	return _pack_catalog.heroes.get(hero, C.HEROES.get(hero, {}))


func _visible_sex(seat: int) -> int:
	if _pcgz:
		var p := _players[seat]
		if int(p.gz_revealed) == 0:
			return -1
		return int(PracticeData.hero_for(p.gz_pair[0 if int(p.gz_revealed) & 1 else 1]).female)
	if _pc_guozhan:
		return Country.player_sex(_players[seat])
	if _native_v5() and _players[seat].has("avatar_public"):
		return int(HeroBatch.profile(HeroBatch.key(int(_players[seat].avatar_public))).female)
	return int(_hero_profile(_players[seat].hero).get("female", false))


# Seat-private display rows, not an input surface. A potential acquisition is not ownership.
func _own_native_skill_buttons(actor: int, profile: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _native_092_skill_cast_rules():
		out = Advisers5.weipo_buttons(self, actor)
	var attached_weipo := not out.is_empty()
	var ids: Array = profile.spell_ids.duplicate()
	for spell: int in HeroBatch.acquired_spells(int(profile.native_id)):
		if spell not in ids:
			ids.append(spell)
	if _native_condition_hero_rules():
		# These are grants to another player's seat. The recipient need not
		# have Ji Kang's or Yu Ji's printed profile to display the acquired skill.
		var p:Dictionary=_players[actor]
		for key:String in p.get("hero_gained",[]):
			var granted:=int(p.get("b5_string_grants",{}).get(key,470 if key=="chanyuan" else -1))
			if granted>0 and granted not in ids:ids.append(granted)
	for spell: int in ids:
		if spell == 845 and attached_weipo:
			continue
		var row := HeroBatch.skill_row(spell)
		if row.is_empty() or not _has_skill(actor, row[0], true):
			continue
		var variant := "default"
		if int(profile.native_id) == 783 and spell in [1251, 1252, 1253, 1254]:
			variant = "qianlong"
		elif spell == 11176:
			variant = "level2" if _players[actor].get("jie_wine_awake", false) else "level1"
		var button:={"spell":spell,"key":row[0],"name":row[1],"variant":variant,"enabled":_has_skill(actor,row[0])}
		if spell == 1104 and _native_mou_fanjian_declaration() and MouDisclose.blocked(self, actor):
			button.enabled = false
		if _native_shi_zhouyu_forms():
			Zhou.present_skill(self, actor, button)
		if _native_shi_weiyan_forms() and int(profile.native_id) == 835 and spell == 1399:
			button.kuanggu_level = int(_players[actor].get("b5_kuang_level", 1))
		if spell == 1674 and _native_batch02_tactics():
			button.remaining_uses = Zhao.cui_remaining(self, actor)
		# Project the actual next side from the corresponding rule; never flip on a click or by counting announcements.
		var field:String=EXCHANGE_SIDES.get(spell,"")
		if not field.is_empty():button.exchange_dark=bool(_players[actor].get(field,false))
		out.append(button)
	# SelfPlayView:928–937 moves 835's acquired 狂骨 behind the other passive skills.
	for index in out.size():
		if out[index].has("kuanggu_level"):
			out.append(out.pop_at(index))
			break
	return out

const EXCHANGE_SIDES:={
	141:"v5_juzhan_yin",151:"v5_shenshi_yin",152:"v5_chenglve_yin",156:"v5_zhenliang_yin",
	172:"b42_next_thunder",982:"b11_yin",1198:"b15_zhen_yin",1240:"sp4_xue_yin",1242:"sp4_xue_yin",
	1248:"b12_zuo_yin",1348:"b30_tian_yin",1612:"b3_yanyan_yin"
}


# Cache only the immutable printed keys. Faction, life, copied/granted powers,
# suppression, awakenings and replacement heroes are still resolved from the current seat on every query.
func _printed_hero_has(hero: String, skill: String) -> bool:
	if not _native_printed_skill_keys.has(hero):
		var keys: Array = HeroBatch.profile(hero).get("skills", [])
		keys.make_read_only()
		_native_printed_skill_keys[hero] = keys
	return _native_printed_skill_keys[hero].has(skill)


func _has_skill(actor: int, skill: String, ownership_only := false) -> bool:
	if _pcgz:
		return Practice.has(self, actor, skill)
	if _variant == MA.SKILL_RULESET:
		return actor >= 0 and actor < _seat_count and _players[actor].ma_skills.has(skill)
	if _pc_guozhan or _variant in MA.RULESETS:
		# Do not substitute identity skills for unported mode-specific skill pools.
		return false
	if _native_hero_rules:
		var p: Dictionary = _players[actor]
		var steadfast:=_native_batch05() and (Cao15.persistent(skill) or Sima22.steadfast(skill))
		if _native_batch05() and not ownership_only and Sima22.wrong_faction(self,actor,skill):return false
		if _native_batch05() and not steadfast and not ownership_only and Cao15.blocks(p,skill):return false
		if _native_batch05() and Mission8.lost(p,skill):return false
		if _native_batch05() and (Regent9.lost(p,skill) or (not ownership_only and Wen9.wrong_faction(self,actor,skill))):return false
		if _native_batch04() and Stupa4.lost(p,skill):return false
		if _native_batch04() and Decree4.lost(p,skill):return false
		if _native_batch04() and Rulers4.lost(p,skill):return false
		if _native_batch04() and Mission4.lost(p,skill):return false
		if _native_batch04() and Court4.lost(p,skill):return false
		if _native_batch03() and (SPSchemes.lost(self, actor, skill) or SPVitals.lost_skill(self, actor, skill) or SPBlood.lost_skill(self, actor, skill) or SPLegacy.lost(self, actor, skill) or SPTargets.missing_skill(self, actor, skill)):
			return false
		if (_native_batch02_bingshi() and WeiYan.lost(self, actor, skill)) or (_native_batch02_routes() and Guo.lost(self, actor, skill)):
			return false
		if _native_v3() and p.get("hero_severed", false):
			return false
		if _native_v5():
			if not steadfast and _native_batch02_tactics() and not ownership_only and (MouWei.skills_forbidden(p) or MouArcher.locked(p, skill) or Tempest.locked_out(self, actor, skill)):
				return false
			if not steadfast and not ownership_only and int(p.hp) == 1 and skill != "chanyuan" and p.get("hero_gained", []).has("chanyuan"):
				return false
			if not steadfast and not ownership_only and p.get("v5_nonlocked_off", -1) == _turn and not HeroBatch.LOCKED.has(skill):
				return false
			if skill == "jueyan" and p.get("v5_poshi", false):
				return false
			if _native_batch02_tactics() and (Qiao.lost(self, actor, skill) or MouZhuge.skip_skill(p, skill)):
				return false
			if not skill.is_empty() and p.get("avatar_ability","") == skill:
				return true
		if _native_batch02_tactics():
			if not steadfast and not ownership_only and Raiders.blocked(self, actor, skill):
				return false
			if Raiders.borrowed(self, actor, skill):
				return true
			if Qiao.present_copy(self, actor, skill):
				return true
			if MouWei.base_lost(p, skill):
				return false
			if skill == "wushuang" and (MouStrike.borrowed_wu(p) or DivineRage.has_wushuang(self, actor)):
				return true
			if skill == Zhong.KE:
				return Zhong.ke_present(self, actor)
			if Huan.GRANTS.has(skill) and Huan.temporary(self, actor, skill):
				return true
		if _native_batch05() and Jewels9.grants(p,skill):return true
		if _native_batch04() and Seal4.grants(p,skill):return true
		if _native_batch05() and Battle17.given(self,actor,skill):return true
		if _native_batch04() and YJDraw.grants(self, actor, skill):
			return true
		return (_printed_hero_has(p.hero, skill) or (_native_v3() and p.get("hero_gained", []).has(skill))
			or (_native_batch03() and p.get("b89_keys", []).has(skill))
			or (_native_batch03() and (SPExchange.temporary_skill(self, actor, skill, ownership_only)
				or SPStock.provides(self, actor, skill, ownership_only) or SPWard.provides(self, actor, skill, ownership_only) or SPLinks.provides(self, actor, skill, ownership_only) or SPRecon.borrowed(self, actor, skill, ownership_only) or SPPhase.gained(self, actor, skill, ownership_only))))
	var profile := _hero_profile(_players[actor].hero)
	return profile.skill == skill or (_pc_skills and profile.get("secondary", "") == skill)


## Returns a pending Silver Lion recovery in v17. The caller commits the
## destination first: the recovery follows the move, not just removing a slot.
func _resume_after_personal_damage_skill(f: Dictionary) -> void:
	if _pcgz or (_native_hero_rules and int(f.get("hero_fankui_left", 0)) > 0):
		f.step = "after"
	else:
		_complete_damage(f)


func _practice_revealed(seat: int, old: int, death: bool) -> void:
	Practice.on_reveal(self, seat, old, death)


func _practice_judged(f: Dictionary, face: int, effect: String, taken := false) -> void:
	Practice.judge_done(self, f, face, effect, taken)


func _wei_virtual_sha(actor: int, target: int, skill: String) -> void:
	Gear.begin_sha(self, actor, target, [], skill, false, [])


func _qun_sha(actor: int, target: int, materials: Array, skill: String) -> void:
	Gear.begin_sha(self, actor, target, materials, skill, false, [])


func _qun_begin_judge(actor: int, effect: String) -> void:
	Skills.begin_judge(self, actor, effect)


func _qun_hero(key: String) -> Dictionary:
	return PracticeData.hero_for(key)


func _practice_spend_fish_limit(actor: int) -> void:
	Practice.spend(self, actor, "gz_fish")
	_practice.fish_bonus += 2
	_emit("hand_limit_changed", {"actor": actor, "amount": 2, "card": "gz_fish"})


func _qun_note_hand_empty(actor: int) -> void:
	Qun.note_hand_empty(self, actor)


func _practice_skill_known(actor: int, skill: String) -> bool:
	return Practice.known(self, actor, skill)


func _native_hero_judged(parent: Dictionary, result: int, effect: String, taken: bool) -> void:
	NativeHero.judged(self, parent, result, effect, taken)


func _offer_native_tiandu(judge: Dictionary, result: int) -> bool:
	return NativeHero.offer_tiandu(self, judge, result)


func _wei_start_judge(actor: int) -> void:
	Skills.begin_judge(self, actor, "wei_ganglie")


func _practice_trigger(actor: int, skill: String) -> void:
	Practice.trigger(self, actor, skill)


func _activate_practice_skill(actor: int, skill: String) -> void:
	if _pcgz:
		Practice.activate(self, actor, skill)


func _native_swap_hands(a: int, b: int) -> Array[int]:
	var from_a: Array = _players[a].hand.duplicate()
	var from_b: Array = _players[b].hand.duplicate()
	for id: int in from_a:
		_take(a, id, false, false)
	for id: int in from_b:
		_take(b, id, false, false)
	_gain_hand_many(a, from_b)
	_gain_hand_many(b, from_a)
	_native_finish_hand_loss(a, from_a.size())
	_native_finish_hand_loss(b, from_b.size())
	for peer: int in [a, b]:
		if _players[peer].hand.is_empty():
			_native_shi_empty_again(peer)
	return [from_a.size(), from_b.size()]


func _take(actor: int, id: int, face_up := false, hand_empty_trigger := true, to_own_equipment := false) -> bool:
	if _native_batch05() and Bells10.release(self,actor,id):return false
	if _native_batch05():Wild7.note_take(self,actor,id)
	if _native_batch05():Mission8.note_take(self,actor,id)
	if _native_batch05():Fields18.take(self,actor,id)
	if _native_batch05():Post9.note_take(self,actor,id)
	if _native_batch05() and _phase=="play" and actor!=_active and _has_skill(actor,Command6.DIAN) and id in Ledger.he(self,actor):Command6.lost(self,actor)
	if _native_batch03():
		SPLinks.take(self, actor, id)
	if _native_batch02_tactics():
		MouDeck.note_loss(self, actor, id)
		MouFlow.note_loss(self, actor, id)
		MouPhases.leave_card(self, actor, id)
		if MouZhuge.is_star(self, actor, id):
			Ledger.pile(self, actor, MouZhuge.PILE).erase(id)
			return false
		if MouMartial.is_hu(self, actor, id):
			Ledger.pile(self, actor, MouMartial.PILE).erase(id)
			return false
		Deng.note_loss(self, actor, id)
		ChenQun.note_loss(self, actor)
	Ledger.on_loss(self, actor, id)
	var p := _players[actor]
	if p.hand.has(id):
		if _native_batch04():
			Slander4.left(self,actor,id)
			Records4.left(self,actor,id,true)
			Fu4.lost(self,actor,id)
			Deck4.lost(self,actor,id)
			Supply4.lost(self,actor,id)
			Counsel4.wake(self,actor)
		if _native_batch03():
			Counsel.hand_leaves(self, actor)
			Dress.leave(self, actor, id)
		p.hand.erase(id)
		if not face_up:
			_private_hand_departures[id] = actor
		else:
			_private_hand_departures.erase(id)
		if actor == _active and _turn_hand_red_epoch == _turn:
			_turn_hand_red_tags.erase(id)
		if _native_batch02_tactics():
			MouDisclose.forget_card(self, actor, id)
		if _native_batch02_routes():
			Huang.from_hand(self, actor, id)
			if hand_empty_trigger and p.hand.is_empty():
				Tian.hand_empty(self, actor)
		if _native_batch02_shi():
			Shi.hand_loss(self, actor, id)
		if _native_v5() and not _v5_state.get("guhuo_payment", {}).is_empty():
			var payment: Dictionary = _v5_state.guhuo_payment
			if int(payment.actor) == actor and int(payment.card) == id:
				return false
		if _native_batch02_bingshi() and not to_own_equipment:
			Lu.lose(self, actor)
		if hand_empty_trigger:
			Qun.note_hand_empty(self, actor)
		if _native_hero_rules:
			NativeHero.note_hand_loss(self, actor, id, hand_empty_trigger and not _native_v4())
		if _native_v4():
			if hand_empty_trigger:
				_hero_hand_losses[actor] = int(_hero_hand_losses.get(actor, 0)) + 1
			NativeTurn._field_loss(self, actor)
		ShuFlow.note_loss(self, actor)
		if _variant == A.MYTH:
			AE.on_loss(self, actor)
		if _pc_yongjian and face_up:
			Yongjian.queue_public_loss(self, actor, id)
		return false
	if _pc_military and _cargo_for(actor).has(id):
		_cargo_for(actor).erase(id)
		if _variant == A.MYTH:
			AE.on_loss(self, actor)
		return false
	for slot in _equip_slots():
		if int(p.get(slot, -1)) != id:
			continue
		if _native_batch04():Records4.left(self,actor,id,false)
		var had_whirl := _native_batch03() and _has_skill(actor, SPWard.XUAN)
		p[slot] = -1
		if _native_batch03():
			JiTrio.lost_equipment(self, actor, id)
		if _native_batch02_tactics():
			MouShang.equip_lost(self, actor)
		if _native_batch02_bingshi():
			Lu.lose(self, actor)
		ShuFlow.note_loss(self, actor)
		if Wu.enabled(self):
			WuTurn.note_equip_loss(self, actor)
		if _native_hero_rules:
			NativeHero.note_equip_loss(self, actor)
		if _native_batch03():
			ShanJia.equip_lost(self, actor)
			SPMomentum.equip_removed(self, actor)
			SPWard.equip_loss(self, actor, had_whirl)
		if _native_v4():
			NativeTurn._field_loss(self, actor)
		if _pc_junwei and JW.destroy_on_leave(self, actor, id):
			return false
		if _variant == A.MYTH:
			AE.on_loss(self, actor)
		if _pc_relics and slot == "armor" and _cards[id].type == "gz_taiping" and p.alive:
			_rel_losses.append(actor)
		if _native_batch02_tactics() and slot == "armor" and _cards[id].type == MouDaobing.ARMOR and _armor_effects_enabled(actor):
			MouDaobing.armor_loss(self, actor)
		if _native_batch02_tactics() and slot == "armor" and _cards[id].type == C.JX_LION and p.alive and _armor_effects_enabled(actor):
			Ledger.skill(self, actor, C.JX_LION)
			_heal(actor, actor, C.JX_LION)
			_draw(actor, 2)
		if _pc_military and _cards[id].type == "baiyin" and _armor_effects_enabled(actor):
			if _pc_card_rules:
				return true
			_heal(actor, actor, "baiyin")
		if _pc_military and slot == "treasure" and _ox_cargo.has(id):
			var abandoned: Array = _ox_cargo[id]
			_ox_cargo.erase(id)
			for cargo: int in abandoned:
				_to_discard(cargo)
				_emit("discard", {"actor": actor, "card": _cards[cargo].type,
					"shown": _public_card(cargo), "reason": "ox_lost"})
		return false
	if _native_v4() and p.get("hero_fields", []).has(id):
		p.hero_fields.erase(id)
		return false
	push_error("Card %d is not controlled by seat %d" % [id, actor])
	return false


func _discard_held(actor: int, id: int, reason: String, defer_lion := false, detox := false,
		discarder := -2, inside_limit_batch := false) -> bool:
	if (_native_batch03() and discarder in [actor, -2] and _present(actor)
			and reason not in ["death", "possession", "replace", "recast"]
			and not _native_sp_discard_allowed(actor, id)):
		_emit("discard_prevented", {"actor": actor, "reason": reason})
		return false
	if (_advanced or _native_batch03()) and AE.prevent_leave(self, actor, id, reason):
		return false
	var hungry: bool = (_variant in MA.RULESETS and _players[actor].alive and _players[actor].hand.has(id)
		and _cards[id].type == MA.RABBIT and reason not in ["death", "possession"])
	if Wu.enabled(self):
		WuTurn.note_discard(self, actor, id, _players[actor].hand.has(id))
	Qun.note_discard(self, actor, id, reason)
	var face := Wu.face(self, actor, id) if _native_v3() else _public_card(id)
	var was_hand: bool = _native_v4() and _players[actor].hand.has(id)
	var b4_equipped := _native_batch04() and _equip_slots().any(func(slot:String)->bool:return int(_players[actor].get(slot,-1))==id)
	var deferred_limit := _native_batch02_tactics() and reason == "limit" and actor == _active and _phase == "discard"
	if deferred_limit and not inside_limit_batch:
		_native_move_begin(actor)
	var lost_lion := _take(actor, id, not detox)
	if deferred_limit and not inside_limit_batch:
		_native_move_end()
	if not _pc_junwei or not _removed.has(id):
		# Only committed discards (not recasts, consumed uses or another player paying for you) count for drill.
		_to_discard(id, String(face.suit),false,deferred_limit)
		if _native_batch05():
			Conduct6.discarded(self,actor,id,reason,discarder)
			if id in _discard:Drill6.discarded(self,actor,face,reason,discarder)
		if _native_batch02_tactics() and discarder in [-2, actor] and reason not in ["death", "recast"]:
			MouBonds.note_discard(self, actor, id)
			Divine.note_discard(self, actor, was_hand)
		if _native_v4():
			NativeTurn.note_discard(self, actor, id, was_hand)
	if _native_batch03():
		SPCharge.discarded(self, actor, reason, discarder)
		SPSchemes.note_discard(self, actor, String(face.suit), reason, discarder)
	if _native_batch04():
		Testimony4.discarded(self,actor,id,reason)
		Records4.discarded(self,actor,id,face,reason)
		FieldCards4.discarded(self,actor,id,face,reason)
		Judges4.discarded(self,actor,id,reason)
		Strat4.discarded(self,actor,id,reason)
		War4.discarded(self,actor,id,reason)
		if b4_equipped:Classics4.board(self,actor,id)
		if id in _discard:Rulers4.discarded(self,actor,face,reason,discarder)
		Deck4.discarded(self,actor,id,face,reason,discarder)
	_emit("discard", {"actor": actor, "card": _cards[id].type, "shown": face, "reason": reason})
	if _native_batch05():Post9.discarded(self,actor,id,reason)
	if _pc_junwei:
		JW.after_discard(self, actor, reason, discarder)
	if hungry:
		Mid.mooncake(self, actor, -1, Mid.HUNGER)
	if lost_lion and not defer_lion:
		_heal(actor, actor, "baiyin")
	return lost_lion and defer_lion


func _discard_equipment(actor: int, slot: String, reason: String, defer_lion := false, discarder := -2) -> bool:
	if NativeCard.can_protect(self, actor, discarder, slot):
		return false
	var id := int(_players[actor].get(slot, -1))
	return _discard_held(actor, id, reason, defer_lion, false, discarder) if id >= 0 else false


func _raw_discard(id:int)->void:
	if _native_batch05() and Cao15.removes(self,id):
		Cao15.exile(self,id)
	else:_discard.append(id)

func _raw_discard_many(ids:Array)->void:
	if _native_batch05() and _v5_state.has("dx_aura"):
		for id:int in ids:_raw_discard(id)
	else:_discard.append_array(ids)


func _to_discard(id: int, suit := "", from_card_use := false, limit_batch := false) -> void:
	if _native_batch05():Fields18.forget(self,id)
	if _native_batch05():Conduct6.left_discard(self,id)
	if _native_batch05() and Cao15.removes(self,id):
		Cao15.exile(self,id)
		return
	_discard.append(id)
	if _native_batch05():Dong11.entered(self,id,from_card_use,limit_batch)
	if _native_batch04():Testimony4.discarded_suit(self,id)
	if _native_batch04():Records4.abandon_origin(self,id)
	if _native_batch04():Classics4.ordered_discard(self,id)
	if _native_batch02_tactics():
		HeQi.clear_mark(self, id)
	if _native_batch02_shi():
		ShiAttack.on_discard(self, id)
	if _native_batch02_bingshi():
		Yu.on_discard(self, id)
	if _native_batch02_routes():
		Huang.on_discard(self, id)
	if _native_batch02_sharing():
		Sun.discard_suit(self, String(_cards[id].suit) if suit.is_empty() else suit)
	if (_native_v3() and not _hero_turn.is_empty() and _present(_active) and _has_skill(_active, "jie_zaiqi")
			and C.is_red(_cards[id].suit if suit.is_empty() else suit)):
		_hero_turn.red_to_discard = int(_hero_turn.get("red_to_discard", 0)) + 1
	if _native_batch02_tactics() and not from_card_use:
		MouMarks.collect(self, id)
		ShanLi.discard(self, id)
	if _native_batch03():
		SPLegacy.note_discard(self, id)
		SPLinks.forget_origin(self, id)
		Foundry.note_discard(self, id)
		Counsel.discarded(self, id)


func _discard_ordered(id: int, from_card_use := true) -> void:
	if _ordering.has(id):
		if _native_batch05():Phases5.leave_ordering(self, id, from_card_use)
		_ordering.erase(id)
		_to_discard(id, "", from_card_use)
		if _native_batch03():
			SPSupply.note_ordered_discard(self, id)
		if _discard.has(id):
			_settle_shown_material(id, &"discard")

