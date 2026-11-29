# API 指南

以下是此源码快照已有的 **GDScript 内部开发接口**，不是远程 HTTP API，不承诺跨版本稳定，也不是 Mod ABI。

## 对局会话

`game/application/match_session.gd` 负责把规则、AI 与 UI 连接起来：

- `start_military_identity(seed_value, hero, mode, ...)` 开始军争。模式 ID 来自 `game/content/pc_military_identity.gd` 的 `EIGHT` / `FIVE`；合法武将 ID 由相应目录与版本提供，不要用显示名替代。
- `changed(view: Dictionary)` 发布当前操作者可见的投影；`current_view()` 读取同一边界的快照。
- `local_choice(request_id, revision, option_id)` 只提交当前请求给出的选项。用 `view.decision` 当前的 `request_id` 与 `revision`，以及其中的 `option.id`；返回 `false` 时应刷新视图，不强行重试旧请求。
- `presentation_events(events, view)` 是表现通知；不要用动画完成回调直接改规则状态。音视频节奏可以延后呈现，不改变已接受请求的顺序。
- `stop()` 停止当前会话。录像通过 `start_replay_record(data, mode, ...)` 启动，在回放中不要再提交本地规则选择。

## 规则和录像

- `game/rules/match_kernel.gd`：`waiting_seat()`、`view_for(seat)`、`submit(actor, request_id, revision, option_id)` 是规则测试的常用入口。以合法请求驱动，不直接写 HP、牌区、身份或日志伪造结果。
- `game/rules/replay_codec.gd`：`validate_replay(record, allow_identity_fixture, catalog)` 校验记录、规则版本和终局。保留旧版本路由；不要给旧录像补写现代规则事件。`start_record(...)` 生成可校验的模拟器。
- 对照 `game/tests/test_rules.gd` 和对应模式专项测试理解初始化、种子、提交与重放示例。完整 README 命令不依赖本机美术。

## 表现与扩展

素材加载经 `game/appearance/local_resources.gd` 和各素材适配器。规则、私有投影和显示保持分层；一般效果走公共机制，专属效果需要有已知触发和清理条件。当前不加载用户 Mod，不承诺 `mods/` 清单格式，不把外部 PCK 任意注入到运行中。
