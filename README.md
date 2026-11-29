# 青璃杀Godot

独立维护的本地卡牌游戏工程，基于 Godot 4.8.beta3，使用 GDScript。此仓库是开发用源码，不附带本机安装提取的图片、字体、声音、视频或骨骼资源，不是官方客户端，也不连接官方服务器。

- [开发指南](doc/开发指南.md)：环境、目录、无素材开发和 Windows 导出。
- [API 指南](doc/API指南.md)：规则内核、对局会话、视图及录像接口。
- [注意事项](doc/注意事项.md)：素材和许可、暗手边界、兼容与验证。
- [版本范围](doc/版本范围.md)：本次从主工程纳入的内容与验收边界。

运行规则测试不需要素材。从仓库根启动对应版本 Godot，先扫描项目，再运行：

```powershell
& $Godot --headless --editor --path game --import
& $Godot --headless --path game --script res://tests/test_rules.gd
```

目录 `game/` 是实际 Godot 项目；仓库根没有外置 Node 服务。源码沿用 GPLv3，见 [LICENSE](LICENSE) 和 [来源与署名](NOTICE.md)。第三方素材及上游引擎不因本仓库的源码许可证而获得额外许可。
