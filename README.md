# 上班鼓励器（WorkMotivator for macOS）

原生 **Swift + SwiftUI** 打造的 macOS 菜单栏小插件（支持 macOS 14+），灵感来自网页版 [上班鼓勵器](https://kevin-kuantso.github.io/work-motivator/)，针对桌面菜单栏体验进行了全新视觉设计与原生能力增强。

## 核心特性

- **自适应进度圆环 / 跑道胶囊顶栏图标**
  - **实时已赚金额**：跑道胶囊外圈顺时针走进度，内部居中显示实时收入（如 `¥260.87`）
  - **下班倒计时**：跑道胶囊内部显示距下班 / 午休复工时间（如 `2:15`、`45m`）
  - **今日进度**：`20×20pt` 纯圆环，中间居中显示百分比数字（如 `40`）
  - **仅进度环**：仅展示空心进度圆环，保护隐私不露金额
  - 左键点击弹窗，右键菜单或弹窗右上角可一键切换顶栏模式
- **极简今日卡片 Popover（浅色 & 深色模式自适应）**
  - 内置 **翡翠墨绿、午夜青蓝、暖金琥珀、暮色玫瑰、极简石墨** 5 套主题配色，支持跟随系统 / 浅色 / 深色模式
  - 覆盖 7 种工作状态（搬砖中、午休中、尚未开工、已下班、休息日/法定假日、带薪休假、无薪休假）与调休补班标记
  - 大号表格数字实时计数（末两位微元淡化）、胶囊工时进度条、2×2 数据指标格、公历农历、发薪日倒计时与可点击轮换的鼓励语
- **独立「月历」窗口**
  - 固定 6 行网格，内置 **2026–2027 中国大陆法定节假日与调休补班表**（及 2028–2035 兜底）与农历显示
  - 点击任意日期可手动标记：**按默认规则 / 加班（工作日） / 休息 / 带薪假 / 无薪假**
- **独立「设置」窗口**
  - 日薪口径支持 **当月实际工作日** 与 **法定 21.75 天** 切换
  - 支持自定义每周工作日（兼容双休、单休等）、午休时段扣除
  - 发薪日支持 **每月 1–31 日** 及 **每月最后一个工作日**（自动结合节假日与排班）
  - 支持自定义鼓励语、**开机自启动**（`SMAppService`）以及 **节点系统通知**（午休开始、下班前 15 分钟、下班打卡、发薪日提醒）

---

## 快速安装

### 方式一：命令行一键安装（推荐，无 Gatekeeper 拦截弹窗）

在终端中运行：

```bash
curl -fsSL https://raw.githubusercontent.com/smoky96/WorkMotivator/main/scripts/install.sh | bash
```

### 方式二：下载 Release 安装包

前往 [Releases](https://github.com/smoky96/WorkMotivator/releases/latest) 下载 `WorkMotivator-1.0.0.dmg` 或 `WorkMotivator-1.0.0.zip`，拖入「应用程序」文件夹。

> **首次打开提示**：由于个人开源版本暂未购买 Apple Developer 公证，通过浏览器/聊天软件下载后首次打开若被系统拦截，请在弹窗点击「好」，然后打开 **系统设置 → 隐私与安全性** 点击底部的 **「仍要打开」** 即可（或执行 `xattr -dr com.apple.quarantine /Applications/WorkMotivator.app`）。

### 方式三：从源码本地编译安装

环境要求：macOS 14+，Xcode / Swift 5.9+。

```bash
git clone https://github.com/smoky96/WorkMotivator.git
cd WorkMotivator
swift test
./scripts/build_app.sh --install
```

配置数据保存在本地：`~/Library/Application Support/WorkMotivator/settings.json`。

## 致谢

功能设计灵感来源于 [kevin-kuantso/work-motivator](https://kevin-kuantso.github.io/work-motivator/)。
