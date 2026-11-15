# 窝瓜

中式民俗怪谈 · 横版卷轴 · 限时护送 —— 阶段 1 可玩原型（Godot 4）。

提灯引魂走过一段夜路：走得太快，魂会掉队；摇铃能唤回，但要耗灯油。

## 技术栈

- 引擎：Godot 4.7（GDScript）
- 渲染：GL Compatibility（可直接 Web 导出，浏览器运行）
- 视口：1280×720，`canvas_items` 拉伸

## 目录

```
autoload/    全局单例：GameConfig（参数）、GameClock（倒计时）
scenes/      main / level / player / soul / lamp / ui
scripts/     与 scenes 同构的脚本目录
assets/      art / audio / fonts
docs/        技术基线与策划规格
tools/       一次性脚本与校验工具
```

## 运行

1. 用 Godot 4.7 打开 `project.godot`
2. F5 运行（入口为 `scenes/main/main.tscn`）

## 输入

| 动作 | 键位 |
| --- | --- |
| 移动 | ← → / A D |
| 快走 | Shift |
| 摇铃 | Space |
| 重开 | R |

## 文档

| 文件 | 内容 |
| --- | --- |
| `docs/README.md` | **文档索引（唯一入口）**：读取协议、文档状态、冲突裁决顺序 |
| `docs/文档规则.md` | 文档体系规则：类型、状态、命名、读写流程 |
| `docs/MVP v0.0.1.md` | 当前版本规格：范围、FR / UR、验收标准 |
| `docs/design/MVP-v0.0.1-设定基线.md` | 可实现规格：判定口径、状态机、参数 P01–P14、矛盾裁决 |
| `docs/tech/技术基线.md` | 工程约定：目录职责、信号契约、输入映射、完成度 |

## 提交约定

- 主分支：`main`
- 提交信息：Conventional Commits（`feat:` / `fix:` / `docs:` / `chore:`）

## 当前状态

工程配置、参数与时钟单例、入口装载已就绪；Level / Player / Soul / Lamp / HUD / ResultPanel 待实现，目录与信号接口已定。
