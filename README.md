# 青璃杀Godot

仿某杀移动版的开源游戏软件，基于 Godot 4.8.beta3，使用 GDScript。

- [开发指南](docs/开发指南.md)：环境、目录、无素材开发和 Windows 导出。
- [API 指南](docs/API指南.md)：规则内核、对局会话、视图及录像接口。
- [注意事项](docs/注意事项.md)：素材和许可、暗手边界、兼容与验证。
- [资源目录](docs/资源目录.md)：散文件、修改与覆盖方式。
- [版本范围](docs/版本范围.md)：本次从主工程纳入的内容与验收边界。
- 智能体协作：[AGENTS.md](AGENTS.md) · [CLAUDE.md](CLAUDE.md)。

从仓库根启动对应版本 Godot，先下载本项目，再运行：

```powershell
& $Godot --headless --editor --path game --import
& $Godot --headless --path game --script res://tests/test_rules.gd
```

目录 `game/` 是实际 Godot 项目。源码沿用 GPLv3，见 [LICENSE](LICENSE) 和 [来源与署名](NOTICE.md)。
