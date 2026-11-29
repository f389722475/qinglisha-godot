extends RefCounted
## Offline seat policy: receives only the same viewer projection and legal operations as a human.
## Never consult another seat's hidden hand, role or the actual top of the pile.
static func score(d:Dictionary, own:Dictionary, op:Dictionary, hostility:int, keep:int, cheap:int) -> Variant:
	var a:=String(op.action)
	var s:=String(op.get("skill","")) if String(d.kind)=="play" else String(d.get("effect",""))
	if a=="pc_native_sp4_letter_play":return 36+hostility*5 if int(own.hand_count)>2 or int(own.hp)>1 else -4
	if a=="pc_native_jsrg_testimony_play":return 42 if int(own.hand_count)>=2 else 14
	if a=="pc_native_jsrg_testimony_reply":return 56
	if a=="pc_native_sp4_strategy_play":return 41
	if a=="pc_native_sp4_slander_play":return 44+hostility*4
	if a=="pc_native_sp4_commission_play":return 40-hostility*3 if s=="sp4_daming" else 46
	if a=="pc_native_sp4_seals_play":return 44
	if a=="pc_native_sp4_stupa_play":return 48
	if a=="pc_native_jsrg_merit_play":return 37+hostility*4
	if a=="pc_native_sp4_gold_play":return 40
	if a=="pc_native_yj4_orders_play":return (44+hostility*5 if s=="yj_zhanjue" else 41+hostility*4)-keep/4
	if a=="pc_native_yj4_shifei_reply":return 55
	if a=="pc_native_yj4_designate_play":return 42
	if a=="pc_native_sp4_council_play":return 41
	if a=="pc_native_sp4_round_campaign_play":return 35+hostility*5 if s=="sp4_luannian" else 47
	if a=="pc_native_sp4_mobilize_play":return 36-hostility*5
	if a=="pc_native_yj4_field_card_play":
		if op.skill=="yj_jiushi":return 94 if d.kind=="rescue" else (28 if cheap>0 and not own.get("wine_ready",false) else -9)
		return 43+hostility*4
	if a=="pc_native_sp4_frontline_play":return 36+hostility*5 if int(own.hand_count)<=3 else 12+hostility*3
	if a=="pc_native_sp4_classics_play":return 31 if int(own.hand_count)>=2 else -5
	if a=="pc_native_yj4_ruler_play":
		if s=="yj_mingjian":return 22-hostility*6 if int(own.hand_count)<=3 else 0-hostility*3
		return 40+hostility*5
	if a=="pc_native_yj4_contest_play":
		if s=="yj_fencheng":return 35 if int(own.hp)<=2 else 14
		return 43+hostility*3
	if a=="pc_native_yj4_gift_play":return 42 if s=="yj_xuanhuo" else (52 if int(own.hp)<=2 else -4)
	if a=="pc_native_sp4_challenge_play":return 41+hostility*2
	if a=="pc_native_yj4_stratagem_play":return 38 if s=="yj_dingpin" or int(own.hand_count)>=2 else -9
	if a=="pc_native_sp4_mission_play":
		if s=="sp4_luanqun":return 65
		return 49+hostility*4 if s=="sp4_xuetu_lv3" else 45-hostility*4
	if a=="pc_native_sp4_battle_play":
		if s=="sp4_zhoulin":return 55
		return 33+hostility*4 if s=="sp4_shihe" else 27
	if a=="pc_native_sp4_deck_play":return 48 if int(own.hand_count)>2 else -13
	if a=="pc_native_yj4_counsel_play":return 48
	if a=="pc_native_sp4_pingtao":return 40+hostility*2
	if a=="pc_native_yj4_supply_play":return 45+hostility if s=="yj_duliang" else (39 if int(own.hand_count)>=3 else 16)
	if a=="pc_native_yj4_handplay_play":
		if s=="yj_huaiyi":return 42
		return 38 if int(own.hand_count)<=int(own.hp)+1 else -4
	if a=="pc_native_sp4_debate_play":return 54
	if a=="pc_native_sp4_court_play":return 35-hostility*4 if hostility<0 and int(own.hp)>1 else -5
	if a=="pc_native_sp4_piles_play":return 58
	if a=="pc_native_sp4_fuqian_play":return 57 if int(own.hp)>2 and int(own.hand_count)<5 else -6
	if a=="pc_native_sp4_bureau_play":return 40+hostility if s=="sp4_hannan" else 32
	if a=="pc_native_yj4_sealed_play":return 48
	if a=="pc_native_yj4_field_play":return 52 if s!="yj_jiefan" else (62 if int(own.hp)<=2 or int(own.hand_count)<=2 else -1)
	if a=="pc_native_yj4_hand_play":
		if s in ["yj_shenxing","jie5_shenxing"]:return 31 if cheap>=2 else -9
		return 62 if cheap>0 else 5
	if a=="pc_native_sp4_command_play" or a=="pc_native_sp4_tiansuan":return 63
	if (not String(d.kind).begins_with("pc_native_yj4_") and not String(d.kind).begins_with("pc_native_sp4_") and not String(d.kind).begins_with("pc_native_jsrg_")):return null
	match a:
		"pass":return 0
		"sp4_letter_mask":return 36
		"sp4_letter_guess":return 41
		"sp4_letter_pardon":return 90
		"test_cost","test_collect":return -96 if op.selected else 56-keep/4
		"test_done","test_confirm":return 78
		"test_give":return 43-hostility*5
		"book_toggle":return -98 if op.selected else 48-keep/4
		"book_send":return 40
		"book_peer":return 49-hostility*5
		"book_draw":return 52
		"slander_use":return 43
		"slander_swap":return 38
		"slander_mark":return 49 if op.card_key=="sha" else 40
		"slander_clear":return 88
		"slander_cost":return 46
		"slander_pay":return 75-keep
		"mandate_card","mandate_return","commission_card":return 69-keep
		"mandate_peer","commission_peer":return 38-hostility*3
		"b4_cast":return 43+hostility*5
		"seal_give","seal_move":return 44-hostility*5
		"seal_look":return 55
		"seal_recast":return 43
		"deck_cast":return 46+hostility*3 if s in ["sp4_seal_lianhuan","sp4_seal_huoji"] else null
		"seal_select":return -95 if op.selected else 47
		"seal_peer":return 43+hostility*5 if d.stage=="firepeer" else 46-hostility*5
		"seal_commit":return 51
		"seal_amount":return 43-int(op.quantity)
		"seal_cost":return 74-keep
		"stupa_shield":return 86
		"stupa_both":return 80
		"stupa_black","stupa_red":return 51
		"stupa_compare":return 41+hostility*3
		"stupa_face":return 34+int(op.shown.rank)*3
		"stupa_target":return 40+hostility*5 if d.stage=="hurt" else 40-hostility*5
		"stupa_hit":return 42
		"stupa_help":return 40
		"stupa_take_set":return 45 + 16 * int(op.zone_selection.count) + op.zone_selection.slots.size()
		"merit_flip","merit_look":return 39 if a=="merit_look" else 32
		"merit_recast":return -94 if op.selected else 50-keep/4
		"merit_done":return 31
		"merit_prize":return 47
		"merit_gain":return 49-hostility*5
		"sp4_gold_token":return 42
		"sp4_gold_peer":return 38+hostility if d.stage=="victim" else 38-hostility
		"sp4_gold_gain":return 40
		"yj4_ord_draw":return 42
		"yj4_ord_assist":return 47-hostility*5
		"yj4_ord_leader","yj4_ord_strip":return 46+hostility*5
		"yj4_des_compare","yj4_des_peer":return 38+hostility*4
		"yj4_des_recover","yj4_des_upgrade":return 58
		"yj4_des_add":return 34+hostility*5
		"yj4_des_remove":return 32-hostility*5
		"yj4_des_shield":return 36-hostility*4
		"yj4_des_pick","yj4_des_show","yj4_des_reduce","yj4_des_substitute":return 44-keep
		"yj4_des_join":return 22
		"yj4_des_give":return 59-hostility*5
		"yj4_des_name":return 55 if op.card_name=="sha" else 37
		"yj4_des_draw":return 64 if int(own.hand_count)<2 else 49
		"sp4_rec_guess","sp4_rec_type":return 48 if int(op.number)==1 else 45
		"sp4_rec_suit":return 44 if op.suit=="heart" else 42
		"sp4_rec_hit","sp4_rec_peer":return 35+hostility*5
		"sp4_rec_inspect":return 34+keep
		"sp4_rec_drop_seen","sp4_rec_drop_batch":return 30
		"sp4_rec_send_seen","sp4_rec_give":return 59-hostility*5
		"sp4_rec_pick","sp4_rec_discard","sp4_rec_other","sp4_rec_tax":return 48-keep
		"sp4_campaign_side":return 42 if not op.help else 39
		"sp4_campaign_mark","sp4_campaign_hunt":return 45+hostility*4
		"sp4_campaign_peer":return -97 if op.selected else 37+hostility*2
		"sp4_campaign_go":return 43
		"sp4_campaign_card","sp4_campaign_wu":return 72-keep
		"sp4_campaign_benefit":return 54-hostility*5
		"sp4_campaign_number":return 48-int(op.quantity)
		"sp4_campaign_take":return 43 if op.zone=="hidden" else 49
		"sp4_campaign_accept":return 57
		"sp4_ed_rule":return 41 if int(op.rule)==0 else 39
		"sp4_ed_law":return 52
		"sp4_ed_toggle":return -93 if op.get("selected",false) else 32+hostility*6
		"sp4_ed_fort":return 26
		"sp4_ed_bar":return 45
		"sp4_ed_drop_sha","sp4_ed_tribute":return 65-keep
		"sp4_ed_suffer":return 8
		"sp4_ed_strike","sp4_ed_hit":return 22+hostility*6
		"sp4_ed_strip":return 26+hostility*4
		"sp4_ed_buy":return 60-keep
		"sp4_ed_pile":return -99 if op.get("selected",false) else 60
		"sp4_ed_assign":return 70-hostility*4
		"sp4_mob_toggle":return -96 if op.get("selected",false) else (33-hostility*5 if s=="jsrg_zuozhan" else 34+hostility*6)
		"sp4_mob_commit":return 28
		"sp4_mob_inherit":return 50-hostility*5
		"sp4_mob_start":
			if s=="sp4_anda":return 24-hostility*6
			return (40 if int(own.hand_count)<=2 else -3) if s=="jsrg_zhaobing" else 36
		"sp4_mob_purge_peer","sp4_mob_foe","sp4_mob_board":return 32+hostility*6
		"sp4_mob_replenish":return 55-hostility*5 if int(own.hp)<=2 else 30-hostility*6
		"sp4_mob_hurt":return 4+hostility*4
		"sp4_mob_drop","sp4_mob_give_sha":return 83-keep
		"sp4_mob_lose":return 1
		"sp4_mob_aid_card":return -95 if op.get("selected",false) else 47-keep
		"sp4_mob_pair":return 80
		"sp4_mob_heal":return 46-hostility*4
		"sp4_mob_attack":return 35+hostility*5
		"yj4_field_petal","yj4_field_stand":return 78
		"yj4_field_peer":return -85 if op.get("selected",false) else 20+hostility*5
		"yj4_field_collect":return 15
		"yj4_field_take":return 35 if op.get("zone","")=="hidden" else 55
		"yj4_field_cost":return -90 if op.get("selected",false) else 63
		"yj4_field_strike":return 92
		"yj4_field_raid","yj4_field_supply":return 22+hostility*6
		"yj4_front_pin","yj4_front_peer":return 27+hostility*5
		"yj4_front_fire":return 32 if int(own.hp)>2 else -5
		"yj4_front_give":return 55-keep
		"yj4_front_join":return 10
		"sp4_front_toll":return 50-keep if cheap>0 else -3
		"sp4_front_silent":return 1
		"yj4_front_reward":return 35-hostility*6
		"yj4_front_again":return 18+hostility*5
		"yj4_front_brew":return -90 if op.get("selected",false) else 45-keep
		"yj4_front_store":return 30
		"yj4_front_wine":return 33-hostility*6
		"sp4_front_stock":return 75
		"sp4_book_toggle":return -110 if op.get("selected",false) else 71-keep
		"sp4_book_commit":return 90
		"sp4_book_volume":return 40
		"sp4_book_jian_cost","sp4_book_again":return 35-keep
		"sp4_book_salvage":return 60
		"sp4_book_strike":return 20+hostility*5
		"yj4_ruler_judge":return 33-hostility*6
		"yj4_ruler_call":return 80
		"yj4_ruler_help":return 19-hostility*6 if int(own.hp)>1 else -20-hostility*4
		"yj4_ruler_decline":return 4
		"yj4_ruler_surrender":return 15-hostility*2
		"yj4_ruler_drop","yj4_ruler_stack":return 73-keep
		"yj4_ruler_heal":return 62
		"yj4_ruler_draw":return 45
		"yj4_ruler_toggle":return -85 if op.get("selected",false) else 24-hostility*6
		"yj4_ruler_study":return 35
		"yj4_contest_show":
			var form:=String(op.get("shown",{}).get("type",""))
			return 70-keep+int((d.get("stage","")=="own" and form=="sha") or (d.get("stage","")=="other" and form=="shan"))*30
		"yj4_contest_take":return 43
		"yj4_contest_hit","yj4_contest_mie":return 20+hostility*7
		"yj4_contest_top","yj4_contest_discard":return 80-keep
		"yj4_contest_mark":return -95 if op.get("selected",false) else 68-keep
		"yj4_contest_pay":return 93
		"yj4_contest_burn":return 18
		"yj4_fen_skip":
			if op.get("phase","")=="discard":return 42
			return 19 if op.get("phase","")=="play" and int(own.hand_count)<=1 else -8
		"sp4_huan_pay":return 20-keep
		"sp4_huan_care":return 44-hostility*4
		"sp4_huan_trade":return 40
		"sp4_gate_card":return -92 if op.get("selected",false) else 79-keep
		"sp4_huan_send","sp4_ji_assign":return 96-hostility*2
		"sp4_bi_save":return 10-hostility*7
		"yj4_ping_toggle":return -80 if op.get("selected",false) else 12+hostility*7
		"yj4_ping_begin":return 29
		"sp4_bo_card":return 50 if op.get("shown",{}).get("type","") in ["tao","wuzhong","wuxie"] else 35
		"sp4_bo_peer":return 45-hostility*6
		"sp4_ji_red","sp4_ji_black":return 44 if op.action=="sp4_ji_black" else 40
		"yj4_gift_price","yj4_gift_heart":return 78-keep
		"yj4_gift_lose":return 3
		"yj4_gift_peer":return 32-hostility*3 if s=="yj_xianzhou" else 35+hostility*3
		"yj4_gift_take":return 70
		"yj4_gift_relay":return 2-hostility*4
		"yj4_gift_tu":return 19-hostility*4 if int(own.hp)>2 else -4
		"yj4_gift_toggle":return -95 if op.get("selected",false) else 80-keep
		"yj4_gift_send":return 90
		"yj4_gift_draw":return 43
		"yj4_gift_equip":return 55
		"yj4_gift_recover":return 42-hostility*4
		"yj4_gift_target":return -95 if op.get("selected",false) else 29+hostility*5
		"yj4_gift_strike":return 43
		"sp4_gift_show":return 45-hostility*3
		"sp4_gift_bless":return 30-hostility*5
		"sp4_gift_pay":return 80-keep
		"sp4_challenge_peer":return 40+hostility*4 if s=="sp4_liantao" else 40-hostility*3
		"sp4_challenge_red","sp4_challenge_black":return 40 if a=="sp4_challenge_red" else 39
		"sp4_challenge_give","sp4_challenge_equip":return 90-keep
		"sp4_challenge_sha":return 28+hostility*6-keep/5
		"sp4_challenge_refuse":return 12
		"sp4_challenge_hurt":return 17+hostility*6
		"yj4_strat_pay":return -90 if op.get("selected",false) else 85-keep
		"yj4_dan_commit","sp4_cheng_target":return 102+hostility*3
		"yj4_strat_hide","yj4_strat_strip":return 30+hostility*3
		"yj4_strat_price","yj4_strat_give":return 80-keep
		"yj4_ding_target","yj4_grace_draw":return 45-hostility*5
		"yj4_qian_judge":return 16+hostility*3
		"sp4_wang_draw":return 27+hostility*3
		"sp4_wei_record":return 40-hostility*4
		"sp4_xue_pay","sp4_luan_vote":return 90-keep
		"sp4_luan_take":return -99 if op.get("selected",false) else 45+hostility*4
		"sp4_luan_done":return 30
		"sp4_zhen_shield","sp4_yi_sha":return 24-hostility*5
		"sp4_yi_give":return 30-hostility*5
		"sp4_yi_card":return 75-keep
		"sp4_yi_peer":return 45-hostility*5
		"sp4_zhou_beast":return 63 if op.get("beast","")=="豹" else 31
		"sp4_shou_target":return 4+hostility*6
		"sp4_ming_take":return 30+int(op.amount)*20
		"sp4_ming_normal":return 42
		"sp4_qi_gain":return 70
		"sp4_jing_peer","sp4_ming_snatch","sp4_bing_hit","sp4_bing_strip":return 23+hostility*3
		"sp4_bing_own":return -5
		"sp4_bing_draw":return 36-hostility*3
		"sp4_yu_place":return 53 if op.get("shown",{}).get("type","") in ["tao","wuxie","wuzhong"] else 22
		"sp4_yu_switch":return 30
		"sp4_jue_toggle":
			if op.get("selected",false):return -80
			return 80-keep if not d.options.any(func(x:Dictionary)->bool:return x.action=="sp4_jue_spend") else -4
		"sp4_jue_spend":return 60
		"yj4_mi_start","yj4_xiang_start":return 75
		"yj4_zhen_top":
			var suit:=String(op.get("shown",{}).get("suit",""))
			return 41 if (d.get("judge_effect","")=="lebu" and suit!="heart") or (d.get("judge_effect","")=="bingliang" and suit!="club") or (d.get("judge_effect","")=="yj4_miji_judge" and suit in ["heart","diamond"]) else -4
		"yj4_ren_pay":return 37-keep-hostility*2 if not own.get("face_down",false) else 65-keep
		"yj4_zhi_peer","yj4_mi_give":return 48-hostility*4
		"yj4_deck_pick":
			if op.get("selected",false):return -80
			if s=="yj_zongxuan":return -3
			return 98-int(op.get("shown",{}).get("rank",13))+(10 if op.get("shown",{}).get("type","") in ["tao","wuxie"] else 0)
		"yj4_deck_done":return 26
		"yj4_shang","yj4_yu_reveal":return 75
		"yj4_an_give","yj4_ming_card","yj4_counsel_pay":return 90-keep
		"yj4_jun_add":return 63-keep if not d.options.any(func(x:Dictionary)->bool:return x.action=="yj4_jun_commit") else 12
		"yj4_jun_commit":return 40
		"yj4_an_duo","yj4_ming_victim":return 29+hostility*3
		"yj4_zhui":return 41-hostility*4
		"yj4_counsel_peer":return 26-hostility*3 if s=="yj_mingce" else 26+hostility*3
		"yj4_an_heal":return 63 if int(own.hp)<3 else 40
		"yj4_ming_draw","yj4_an_draw":return 45
		"yj4_ming_sha":return 42+hostility*4
		"yj4_counsel_refuse":return (92 if own.get("face_down",false) else 35) if s=="yj_junxing" else 36
		"sp4_ping_give":return (65 if int(own.hp)<=2 else 43)-keep
		"sp4_ping_sha":return 26
		"sp4_sha_pay":return 62-keep if s=="jsrg_juelie" else 47-keep
		"sp4_sha_strip":return 52
		"sp4_ji_save":return 35-hostility*4 if int(own.hp)>=3 else -14
		"sp4_ji_heal":return 25-hostility*3
		"sp4_fu_pick":return (27+hostility*3) if int(own.hp)>=2 else -10
		"sp4_fu_commit":return 26
		"sp4_fu_secret":return 36+hostility*3
		"yj4_du_top":return 46 if hostility<=0 else 36
		"yj4_du_next":return 41
		"yj4_du_claim":return 50
		"yj4_qiao_pair","yj4_yan_draw":return 28-hostility*3
		"yj4_huai_red","yj4_huai_black":
			# amount comes from the decision seat's own visible hand, never from the opponents.
			var n:=int(op.get("amount",0))
			return 50-absi(n-1) if n>0 else 15
		"yj4_huai_take":return (54 if int(own.hp)>1 else 24)+hostility*2
		"yj4_huai_done","yj4_ji_confirm":return 25
		"yj4_ji_link":return 23+hostility*3
		"sp4_court_draw","sp4_court_collect","sp4_debate_chao":return 69
		"sp4_court_cost":return 72-keep
		"sp4_court_remove":return 65 if op.get("shown",{}).get("type","")=="lebu" else 53
		"sp4_debate_pick":
			if op.get("selected",false):return -80
			var gain:=hostility if s=="jsrg_shelun" else -hostility
			return (25+gain*3) if d.options.any(func(x:Dictionary)->bool:return x.action=="sp4_debate_begin") else maxi(5,25+gain*3)
		"sp4_debate_begin","sp4_debate_punish":return 25
		"sp4_debate_fayi","sp4_debate_hit":return 23+hostility*3
		"sp4_debate_vote":
			var red:bool=op.get("shown",{}).get("suit","") in ["heart","diamond"]
			return 58 if (red and s=="jsrg_chaozheng") or (not red and s in ["jsrg_shelun","jsrg_shanzheng"]) else 42
		"sp4_debate_bonus","sp4_debate_take","sp4_debate_strip":return 66
		"sp4_debate_plain","sp4_debate_done":return 10
		"sp4_bing_store","yj4_si_store","yj4_quan_draw":return 69
		"yj4_quan_skip":return 0
		"yj4_si_block","yj4_pai_card","yj4_quan_store":return 99-keep
		"yj4_zi_draw":return 55
		"yj4_zi_heal":return 68 if int(own.hp)<=2 else 45
		"yj4_pai_peer":return 58-hostility*2
		"sp4_bing_judge":return 15+hostility*3
		"sp4_po_give":return 96-keep
		"sp4_po_peer":return 28-hostility*2
		"sp4_jue_collateral":return 26+hostility*2
		"sp4_bing_cost":return 57-keep
		"sp4_bing_suit":return int(op.amount)*18 + 5*int(op.again)
		"sp4_qing_recast":return 55-keep
		"sp4_jie_take":return 35+hostility
		"sp4_rang":return 27-hostility
		"sp4_xiang_gain":return 67
		"yj4_seal_peer":return 30-hostility if s=="yj_kuangbi" else 23+hostility
		"yj4_buy_reveal":
			return (70 if op.get("shown",{}).get("type","") not in ["sha","shan","tao","jiu"] else 20)-hostility*4
		"yj4_yue_cost":return 65-keep
		"yj4_yue_park":return 47-keep
		"yj4_yue_refuse":return 9
		"yj4_yue_strip":return 42
		"yj4_kuang_park":return 45-keep
		"yj4_kuang_done":return 15
		"yj4_sao_mark":return 75 if op.get("shown",{}).get("type","") in ["tao","shan","wuxie"] else 32
		"yj4_sao_discard":return 90-keep
		"yj4_gong_cost":return 66-keep
		"yj4_duo_cost":return 79-keep
		"yj4_field_peer":return 30-hostility*2 if s=="yj_jiefan" else 30+hostility*2
		"yj4_field_zone":return 46 if op.get("zone",{}).get("action","")=="remove_weapon" else 37
		"yj4_jie_weapon":return 24-keep
		"yj4_jie_draw":return 35-hostility*2
		"yj4_qing_ask":return 30+hostility*2
		"yj4_qing_pay":return (110 if int(own.hp)<=1 else 45)-int(d.get("price",1))*8-keep
		"yj4_qing_damage":return 5
		"yj4_fuli","yj4_zhiyu","yj4_fuhun":return 78
		"yj4_shou":return 39 if int(own.hand_count)<=2 else -3
		"yj4_jiang_more":return 48 if int(d.get("self_sha",0))==0 else -2
		"yj4_jiang_less":return 48 if int(d.get("self_sha",0))>=2 else -3
		"yj4_yu_pay":return 100-keep
		"yj4_draw","yj4_reveal","sp4_star_reveal":return 71
		"yj4_cost":return 57-keep if s in ["yj_shenxing","jie5_shenxing"] else 80-keep
		"yj4_target","yj4_strip":return 6+hostility*2 if s in ["yj_sanyao","yj_yaoming"] else 8-hostility*2
		"yj4_help","yj4_bing_peer":return 6-hostility*2
		"yj4_bing_done":return 3
		"yj4_rem_draw":return 50
		"yj4_rem_heal":return 70 if int(own.hp)<=2 else 46
		"yj4_rem_restore":return 65 if own.get("turned_over",own.get("face_down",false)) else 12
		"sp4_protect","sp4_jiao_give":return 34-hostility*2
		"sp4_toggle":
			if op.get("selected",false):return -80
			var commit:bool=d.options.any(func(x:Dictionary)->bool:return x.action=="sp4_commit")
			var affinity:=hostility if s=="sp4_duansuo" else -hostility
			# Once a valid group is formed, don't add a harmful target. Never deselect and reselect.
			return 25+affinity*3 if commit else (maxi(2,25+affinity*3) if s=="sp4_zhujian" else 10+affinity*3)
		"sp4_commit":return 25
		"sp4_jiao_type":return [65 if int(own.hp)<=2 else 50,56,46][int(op.category)]
		"sp4_draw_lot":return 64 if int(op.tier)==0 else 12
		"sp4_assign":return 45+(-hostility if int(d.get("sign_tier",2))<=1 else hostility)*3
		"sp4_take_seen","sp4_take_area":
			var t:String=String(op.get("shown",{}).get("type",op.get("zone",{}).get("effective","")))
			return 64 if t in ["tao","wuzhong","wuxie"] else 52
		"sp4_top":return -5 # Optional: keep the draw rather than leaking an unknown advantage.
		"sp4_star_pay":return 100-keep
		"sp4_star_peer":return 7+hostility*2 if int(d.get("star",0))==0 else 7-hostility*2
	return null
