# DJI Mic Mini 2 按键映射技术调研

调研日期：2026-12-21。本文记录原型开发前的硬件调研与候选方案。当前实现、实机结果和重启后的故障排查见[项目设计](design.md)。

## 结论

当前 Mac 已检测到 Wireless Mic Rx（USB HID，VID 0x2CA3、PID 0x4011，Consumer Control）。这与社区方案的设备标识一致。尚未实际记录本机按键报告。

发射器的配对/快门键经 DJI 无线链路传给 USB-C 接收器，再由接收器产生音量控制 HID 信号。多份社区实现说明蓝牙直连只提供音频，无快门按键事件。长按约两秒是设备配对功能，短长按是否可判定取决于实际 HID 按下、释放报告。

## 市面已有方案

| 项目 | 实现 | 适用场景与限制 |
|---|---|---|
| [MicTrigger](https://github.com/josh-vincent/dji-mic-mini) | Swift 菜单栏应用，直接监听 HID | 支持单/双/三击、Codex 语音及听写预设、自定义快捷键；不映射实体长按；项目较新，尚未在本机测试 |
| [dji-mic-wispr-flow](https://github.com/caezium/dji-mic-wispr-flow) | Karabiner-Elements 配置 | Mini 2 实测案例；按设备过滤音量键并映射成快捷键，需要系统扩展以及输入监控 |
| [dji-mic-for-wispr-flow](https://github.com/saqibnizami/dji-mic-for-wispr-flow) | hidutil + Hammerspoon (Lua) | MIT 许可；系统级限定设备映射为 F18，再执行动作；重连和唤醒时需恢复映射 |
| [DJI Mic Command](https://github.com/hueyluox/dji-mic-command) | hidutil + LaunchAgent | 适合个人快捷键映射的轻量实现 |

建议先用现成方案验证体验。MicTrigger 的公开仓库未见明确复用许可文件，若商业化或分发衍生源码，应先确认授权。

## 独立开发选型（候选）

Swift / SwiftUI + IOKit IOHIDManager + Core Graphics CGEvent。

- 输入：按 VID/PID 及 Consumer Control 接口识别接收器，避免拦截普通键盘音量键。
- 手势：在确认释放事件的基础上，利用短时间窗口判定单击、双击或三击。单击等待窗口与响应速度存在取舍。
- 动作：调用用户在目标应用内设置的快捷键，例如实时语音对话、听写切换、听写按住/释放。
- UI：菜单栏状态、快捷键录入、映射设置、接收器连接状态。
- 权限：原生输入监控、辅助功能。音频由目标应用直接使用接收器提供的音频输入。
- 可靠性验证：断开/重连、系统睡眠、快捷键被其他应用占用、合成按键释放、音量键隔离。

个人原型可先通过 hidutil + Hammerspoon 实现，长期维护独立菜单栏应用则考虑 Swift 原生方案。

## 原始文档

- [DJI Mic Mini 2 官方说明书](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf)
- [ChatGPT Voice 官方文档](https://learn.chatgpt.com/docs/features/voice)：Settings > Voice > Voice chat hotkey。已有任务语音、实时双向聊天与听写模式是不同交互。
- 上述各项目链接包含实现细节及社区测试记录。

## 下一步访谈

已确认目标应用、语音听写和 USB-C 接收器。随后需确定手势映射、目标任务选择、是否保留长按、现有应用或独立实现的取舍。
