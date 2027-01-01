<div align="center">
  <img src="docs/readme/hero.png" width="100%" alt="DotBubble：一个陪在桌面上的小机器人">
  <br><br>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/版本-v0.15.2-8DF0C0?style=flat-square&labelColor=26372F" alt="v0.15.2"></a>
  <a href="#安装"><img src="https://img.shields.io/badge/macOS-13+-242B28?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+"></a>
  <br><br>
  <b><a href="README.md">English</a> · <a href="#安装">安装</a> · <a href="#接入助手">接入助手</a></b>
</div>

# DotBubble：陪在你桌面上的小机器人

平时，它只是一个小小的悬浮球。它会偶尔眨眨眼、动一动，有时自言自语，有时提醒你一件真正需要处理的事。说完一句话就退回角落，不会强行打开一个巨大的面板。

如果你想了解详情，点开气泡就好；点击小球即可查看整个待办清单。

<div align="center">
  <img src="docs/readme/desktop-demo.gif" width="900" alt="桌面小球、短对话气泡和按需展开的待办详情演示">
  <br><sub>以真实原生界面和虚构内容制作的示意演示。</sub>
</div>

## 已实现

- **陪伴**：可拖动的 48 点小球，眨眼、小幅动作、短气泡和可关闭的闲聊。
- **自定义形象**：导入本地 PNG、JPG 或 GIF，调节大小，可随时切换回默认机器人。
- **提醒**：1–120 分钟间隔，10–30 秒停留，安静时段、暂停、任务轮换与延后。
- **待办**：创建、编辑、删除，优先级、计划日期、开始提醒时间、搜索与分类。
- **历史**：查看处理记录，在来源仍存在时恢复误标的事项。
- **助手**：明确请求协助，本地排队，外部助手处理后才能确认回应。
- **原生体验**：深色、浅色和跟随系统，多屏位置适配，可选登录启动。

<div align="center">
  <img src="docs/inbox.png" width="300" alt="深色待办清单">
  <img src="docs/inbox-light.png" width="300" alt="浅色待办清单">
</div>

## 安装

macOS 13 或以上，Xcode 或 Xcode Command Line Tools（提供 Swift）。可选 Python 3 用于接入提醒数据。

```bash
git clone https://github.com/leoohuang/DotBubble.git
cd DotBubble
./scripts/build.sh
./scripts/install.sh
```

安装后应用位于 `~/Applications/DotBubble.app`。本地待办与闲聊不需要 API Key，不需要登录，也不必支付 API 费用。

默认每 3 分钟可以提醒一次，气泡停留 15 秒，允许弹出的时间为 08:00–22:00。你可以通过菜单栏或待办页面调整设置。升级会保留已有设置和本地待办。

- **移动**：按住小球拖动，位置会记住。
- **查看**：点击小球打开待办；点击短气泡打开对应详情。
- **体验**：菜单栏中选择「预览一句话提醒」，再通过待办页面的「新建」创建一个自己的提醒，不用先连接外部助手。
- **换形象**：在菜单栏选择「自定义桌宠形象」，导入自己的图片或 GIF（10 MB 以内，推荐透明背景），选择大小即可。素材仅存本地。
- **管理**：在「提醒设置」中调整频率、主题、闲聊、小动作及可选登录启动。

卸载时先关掉可选登录项，再运行 `./scripts/uninstall.sh`。应用会被移到废纸篓，提醒数据和设置保留。

## 接入助手

DotBubble 的本地提醒可独立工作；可选外部脚本或授权助手可以将邮件、日历、工作事项等写入本地 JSON 提醒数据。DotBubble 本身不读取邮箱、不发送邮件，也不直接调用大模型。

点击「协助」后立即显示请求已收到；等待连接的助手下次同步，不代表实时发送。也可选择「复制请求，立即去问」，到自己的助手对话粘贴并自行发送。复制内容带有唯一协助编号；连接的助手应按编号核对已回应的请求，避免重复回复。仅复制不会发送、确认或完成待办。

首次测试脚本，请使用 [接入指南中的临时目录示例](docs/INTEGRATION.md#feed)：它只演示命令行，不影响正在运行的应用。正式接入时，`replace` 会原子替换整个外部提醒清单，不是追加一条；请提供完整快照，不要将示例数据写入实际使用的目录。手工待办和本地状态单独保存。

## 隐私与项目状态

提醒数据位于 `~/Library/Application Support/DotBubble/`，不应上传到 GitHub。个人创建的任务与外部同步数据分别保存在本地。应用没有内置网络请求或遥测；闲聊为本地预设表达。

当前 v0.15.2 是可用的开发预览，已完成多轮迭代，仍在进行真实日常使用验证。它不是官方 ChatGPT 插件；当前分发方式是本地构建而非经过公证的安装包，也不应作为关键期限的唯一闹钟。

[迭代路线](ROADMAP.md) · [更新日志](CHANGELOG.md) · [测试说明](docs/QA.md) · [反馈问题](https://github.com/leoohuang/DotBubble/issues)
