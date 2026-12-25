extends Node

## 全局事件总线（供场景层与规则层解耦通信）。
## Antigravity 维护信号连接；Codex 在实现 T1-04~T1-07 时可直接发出或监听以下信号。

signal dialogue_requested(payload: Dictionary)
signal scene_change_requested(scene_id: String, spawn_id: String)
signal props_updated(props: Dictionary)
signal state_changed()
signal combat_requested(route: String)
signal combat_finished(result: Dictionary)
signal toast_requested(message: String)
signal save_notice(message: String)
signal ferry_choice_requested()
