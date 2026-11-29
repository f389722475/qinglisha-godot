extends RefCounted
## Static installed PC description, not live room eligibility.
## Both config layers and both section arrays give identical show text.

const INFO := {
	3: "\
[font_size=28][color=#dd1717]欢乐斗地主长期开放[/color][/font_size]\n\
[color=#219007]每天的8点至第二天2点[/color]\n\
[color=#219007]开战最低门槛120欢乐豆[/color]\n\
[color=#773f1c]游戏规则：[/color]\n\
[color=#773f1c]1.游戏开始后，3名玩家依次叫价1遍[/color]\n\
[color=#773f1c]  任何玩家叫价3倍，则直接成为地主[/color]\n\
[color=#773f1c]  否则叫价最高者成为地主[/color]\n\
[color=#773f1c]2.地主可以获得两个额外的武将供选择[/color]\n\
[color=#773f1c]  并且可以获得地主专属技能[/color][color=#219007]飞扬、跋扈[/color]\n\
[color=#773f1c]    飞扬：判定阶段开始时，若你的判定区有牌[/color]\n\
[color=#773f1c]                你可以弃2张手牌，并弃掉自己判定区的一张牌[/color]\n\
[color=#773f1c]                每回合限1次[/color]\n\
[color=#773f1c]    跋扈：锁定技，准备阶段开始时你立即摸1张牌[/color]\n\
[color=#773f1c]                出牌阶段你出杀次数上限+1[/color]\n\
[color=#773f1c]3.每局游戏报名费=底价*地主叫价倍数[/color]\n\
[color=#773f1c]4.如果地主胜利，则两名农民均扣除欢乐豆=报名费数额[/color]\n\
[color=#773f1c]  地主扣除欢乐豆*20作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*2的金票作为地主的奖励[/color]\n\
[color=#773f1c]5.如果地主失败，则地主扣除欢乐豆=报名费数额*2[/color]\n\
[color=#773f1c]  每个农民扣除欢乐豆*10作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*1的金票作为每个农民奖励[/color]\n\
[color=#773f1c]6.逃跑的玩家会扣除报名费，不会获得奖励并额外扣除豆子作为惩罚[/color]\n\
[color=#773f1c]7.玩家只能使用身份场可选的武将哦[/color]\n\
[color=#773f1c]  先做好准备调整下武将启用状态吧[/color]\n\
[color=#773f1c]8.一局游戏达到最大游戏时间15分钟后，按照全场表现最佳阵营获胜[/color]\n\
[color=#773f1c]9.注意：当你在游戏中阵亡提前退出后，我们会暂时冻结你本局可能消耗的欢乐豆[/color]\n\
[color=#773f1c]  本局游戏结束后会根据实际上的欢乐豆消耗进行扣除[/color]\n\
[color=#773f1c]10.模式强制启用武将说明：[/color]\n\
[color=#773f1c]将池中模式强制启用武将分类的武将，无论玩家是否禁用这些武将，[/color][color=#219007]在本模式中均作为武将开启状态，正常使用[/color]\n\
	",
	4: "\
[font_size=28][color=#dd1717]欢乐斗地主至尊场荣耀开放[/color][/font_size]\n\
[color=#219007]每天的8点至第二天2点[/color]\n\
[color=#219007]至尊场开战最低门槛2000欢乐豆[/color]\n\
[color=#773f1c]游戏规则：[/color]\n\
[color=#773f1c]1.游戏开始后，3名玩家依次叫价1遍[/color]\n\
[color=#773f1c]  任何玩家叫价3倍，则直接成为地主[/color]\n\
[color=#773f1c]  否则叫价最高者成为地主[/color]\n\
[color=#773f1c]2.地主可以获得两个额外的武将供选择[/color]\n\
[color=#773f1c]  并且可以获得地主专属技能[/color][color=#219007]飞扬、跋扈[/color]\n\
[color=#773f1c]    飞扬：判定阶段开始时，若你的判定区有牌[/color]\n\
[color=#773f1c]                你可以弃2张手牌，并弃掉自己判定区的一张牌[/color]\n\
[color=#773f1c]                每回合限1次[/color]\n\
[color=#773f1c]    跋扈：锁定技，准备阶段开始时你立即摸1张牌[/color]\n\
[color=#773f1c]                出牌阶段你出杀次数上限+1[/color]\n\
[color=#773f1c]3.每局游戏报名费=底价*地主叫价倍数[/color]\n\
[color=#773f1c]4.如果地主胜利，则两名农民均扣除欢乐豆=报名费数额[/color]\n\
[color=#773f1c]  地主扣除欢乐豆*80作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*2的金票作为地主的奖励[/color]\n\
[color=#773f1c]5.如果地主失败，则地主扣除欢乐豆=报名费数额*2[/color]\n\
[color=#773f1c]  每个农民扣除欢乐豆*40作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*1的金票作为每个农民奖励[/color]\n\
[color=#773f1c]6.逃跑的玩家会扣除报名费，不会获得奖励并额外扣除豆子作为惩罚[/color]\n\
[color=#773f1c]7.玩家只能使用身份场可选的武将哦[/color]\n\
[color=#773f1c]  先做好准备调整下武将启用状态吧[/color]\n\
[color=#773f1c]8.一局游戏达到最大游戏时间15分钟后，按照全场表现最佳阵营获胜[/color]\n\
[color=#773f1c]9.注意：当你在游戏中阵亡提前退出后，我们会暂时冻结你本局可能消耗的欢乐豆[/color]\n\
[color=#773f1c]  本局游戏结束后会根据实际上的欢乐豆消耗进行扣除[/color]\n\
[color=#773f1c]10.模式强制启用武将说明：[/color]\n\
[color=#773f1c]将池中模式强制启用武将分类的武将，无论玩家是否禁用这些武将，[/color][color=#219007]在本模式中均作为武将开启状态，正常使用[/color]\n\
	",
	7: "\
[font_size=28][color=#dd1717]欢乐斗地主·时光场开放[/color][/font_size]\n\
[color=#219007]每天的8点至第二天2点[/color]\n\
[color=#219007]开战最低门槛120欢乐豆[/color]\n\
[color=#773f1c]游戏规则：[/color]\n\
[color=#773f1c]1.模式将池固定，采用2020年及以前的全部非重制武将[/color]\n\
[color=#773f1c]2.游戏开始后，3名玩家依次叫价1遍[/color]\n\
[color=#773f1c]  任何玩家叫价3倍，则直接成为地主[/color]\n\
[color=#773f1c]  否则叫价最高者成为地主[/color]\n\
[color=#773f1c]3.地主可以获得两个额外的武将供选择[/color]\n\
[color=#773f1c]  并且可以获得地主专属技能[/color][color=#219007]飞扬、跋扈[/color]\n\
[color=#773f1c]    飞扬：判定阶段开始时，若你的判定区有牌[/color]\n\
[color=#773f1c]                你可以弃2张手牌，并弃掉自己判定区的一张牌[/color]\n\
[color=#773f1c]                每回合限1次[/color]\n\
[color=#773f1c]    跋扈：锁定技，准备阶段开始时你立即摸1张牌[/color]\n\
[color=#773f1c]                出牌阶段你出杀次数上限+1[/color]\n\
[color=#773f1c]4.每局游戏报名费=底价*地主叫价倍数[/color]\n\
[color=#773f1c]5.如果地主胜利，则两名农民均扣除欢乐豆=报名费数额[/color]\n\
[color=#773f1c]  地主扣除欢乐豆*20作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*2的金票作为地主的奖励[/color]\n\
[color=#773f1c]6.如果地主失败，则地主扣除欢乐豆=报名费数额*2[/color]\n\
[color=#773f1c]  每个农民扣除欢乐豆*10作为本场参赛消耗[/color]\n\
[color=#773f1c]  并发放报名费*1的金票作为每个农民奖励[/color]\n\
[color=#773f1c]7.逃跑的玩家会扣除报名费，不会获得奖励并额外扣除豆子作为惩罚[/color]\n\
[color=#773f1c]8.玩家只能使用身份场可选的武将哦[/color]\n\
[color=#773f1c]  先做好准备调整下武将启用状态吧[/color]\n\
[color=#773f1c]9.一局游戏达到最大游戏时间15分钟后，按照全场表现最佳阵营获胜[/color]\n\
[color=#773f1c]10.注意：当你在游戏中阵亡提前退出后，我们会暂时冻结你本局可能消耗的欢乐豆[/color]\n\
[color=#773f1c]  本局游戏结束后会根据实际上的欢乐豆消耗进行扣除[/color]\n\
	",
}
