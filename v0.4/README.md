# LocalMaxxer 0.4 简体中文原生 i18n 资源与最小接入补丁

本目录提供 **LocalMaxxer 0.4.0** 的简体中文语言资源（`zh-CN.json`，1243 条）以及一套**最小必要的原生 i18n 接入补丁**，用于向官方仓库 [LocalMaxxer/LocalMaxxer](https://github.com/LocalMaxxer/LocalMaxxer) 提交 PR。

与 0.3 的运行时覆盖式补丁（`apply.ps1` / `files/zh-cn.js`）不同，0.4 方案**不把中文硬编码进 ts/js 源码**，也不改动任何业务逻辑：界面语言切换后即时生效，切回 English 可完整还原；0.3 已有词条的译法全部沿用，保持术语一致。

> 基线：官方 tag `v0.4.0`（`app/` TypeScript 源码 + `engine/` Rust 引擎）
> 翻译记忆：0.3 汉化包 `source/dict.cjs`（859 条 `exact` + 248 条 `rules`）

## 目录内容

```text
v0.4/
├── i18n/
│   └── locales/
│       ├── zh-CN.json          # 简体中文语言资源（1243 条：静态 1064 + 占位符模板 179）
│       └── languages.json      # 语言下拉框显示名（en / zh-CN）
├── i18n-zh-CN.patch            # 可直接 git apply 到 v0.4.0 的完整补丁（语言资源 + 最小接入代码）
├── i18n-code.diff              # 去掉大 JSON 后的代码部分 diff（便于审阅）
├── 测试报告.md                  # Windows 本机编译、启动、逐屏巡检与问题修复记录
└── README.md
```

## 变更摘要

| 类别 | 数量 | 说明 |
|---|---|---|
| 0.3 → 0.4 保持不变（逐字复用 0.3 译法） | **702 条** | 0.3 `exact` 中在 0.4 仍存在的条目 |
| 修改/改写（沿用 0.3 术语，含由 0.3 规则句式改写为 `{name}` 模板） | **74 条** | 0.3 的 PC/Mac 双份文案在 0.4 合并为 `${PC}`、`{0}` 统一为 `{name}`、`Jobs → Bots` 等 |
| 新增（0.4 全新 UI 文本） | **467 条** | MaxxBot / 机器人 / 循环、用量限制页、模型发现与版本、GPU/内存同载提示、图像/视频/配音、技能上限、应用锁、更新提示、原生对话框与错误提示、硬件报告与引擎（Rust）输出文案等 |
| **合计交付** | **1243 条** | 静态 1064 条 + 占位符模板 179 条 |
| 废弃删除（0.3 有、0.4 已无，按规则丢弃） | **146 条** | 旧 Jobs/Agent Jobs 面板、旧右键菜单、旧 PC/Mac 分叉文案等；另有 11 条实为引擎 `tuner.rs` 仍输出的硬件提示，已保留 |

**术语约定**

- 沿用 0.3：Model=模型、Draft=草稿、Quant=量化、Context Length=上下文长度、Prompt=提示词、Completion=补全、Sampler=采样器、Temperature=温度、Top-P=Top-P、KV Cache=KV 缓存、Tokenizer=分词器、Chat=对话、Skill=技能、Job=任务、Voice typing=语音输入、Ask first/Bypass permissions=先询问/跳过确认；Vulkan / CUDA / GGUF / GGML / LoRA / Qwen 4 / PC Maxxer / LocalMaxxer 保留原文。
- 0.4 新增统一：MaxxBot（保留）、**Bot=机器人**、**Cycle=循环**、**Turbo Models=Turbo 模型**、**Turbo drafter=Turbo 草稿模型**、**Mixture of experts=混合专家模型**、**Dense=稠密模型**、**Uncensored=无审查**、**Popular=热门**、**Installed=已安装**、**Interface language=界面语言**（与语音识别的 `Language=语言` 区分）；`{PC}` 占位符原样保留，译作“这台 {PC}”“你的 {PC}”。

**资源结构**：扁平键值对，**键 = 0.4 源码英文原文，值 = 简体中文**；动态模板键使用 `{name}`、`{n}`、`{model}` 等具名占位符，如 `"Bot {step} of {total} is working": "第 {step}/{total} 个机器人正在工作"`。所有占位符标识符均未翻译、未改动。

## 最小接入内容（补丁包含什么）

`i18n-zh-CN.patch` 共 12 个文件，`+1504 / -11` 行：

1. **语言资源**：仓库根 `i18n/locales/zh-CN.json`、`i18n/locales/languages.json`。
2. **构建复制脚本** `app/scripts/copy-locales.mjs`：`npm run build` 时把 `i18n/locales/*.json` 复制到 `app/ui/i18n/`（随现有打包脚本的 `app/ui` 进安装包，**不改三平台打包脚本**；`app/ui/i18n/` 已加入 `.gitignore`）。
3. **渲染层 `app/src/renderer/i18n.ts`**（不含任何中文）：提供 `t(text, vars)`、`initI18n()`、`setLocale()`、`languageChoices()`、`currentLocale()`；在源码未全量改为 `t()` 之前，用 MutationObserver 对静态 UI 文本及 `title` / `placeholder` / `aria-label` / `data-tip` 做兜底替换（模板按“占位符多者优先、字面量长者优先”匹配），跳过 `.md`（AI 回复）、`.think-body`、`.tool-pre`、`code/pre`、`textarea`、`.composer-input` 与 `[data-no-i18n]`；切回 English 能完整还原。
4. **主进程 `main.ts`**：新增 `lmx:i18n` IPC，只从 `ui/i18n/` 按 `languages.json` 白名单读取并返回 `{ languages, locale, strings }`；同时缓存给主进程 `tr()`，用于 5 处 `dialog.showOpenDialog` 的标题/过滤器与 5 处工具结果标题。**不改 `index.html` 与 CSP**。
5. **`preload.ts` / `api.ts`**：各 1 行桥接与类型声明。
6. **设置页语言下拉**：`chat.ts` 设置 → 外观 新增“界面语言 / Interface language”一行；`select.ts` 增加 `noI18n` 选项，使 `English` / `简体中文` 按语言原名显示、不被再次翻译。
7. **入口**：`app.ts` 的 `boot()` 开头 `await initI18n()`。

## 使用方法

在 LocalMaxxer 0.4.0 源码根目录执行：

```bash
git apply --check i18n-zh-CN.patch   # 干跑校验
git apply i18n-zh-CN.patch           # 应用补丁
cd app
npm ci
npm run build                        # 先复制语言包到 app/ui/i18n，再编译 main / renderer
```

构建后按正常流程打包或替换 `resources/app` 中的 `dist` / `ui` / `assets` 即可（本补丁"未改动"安装版；测试时使用复制出的隔离沙箱）。启动后在 **设置 → 外观 → 界面语言** 选择“简体中文”。

## 验证情况

详见 [`测试报告.md`](测试报告.md)。摘要：

- **编译**：Windows x64、Node v22.23.4、TypeScript 5.9.3；`npm ci` → `npm run build` 退出码 0，`npm run typecheck` 退出码 0。
- **自动校验**：严格 JSON（1243 条、0 重复键、0 尾随逗号、UTF-8 无 BOM）；键值占位符集合逐条一致；补丁在干净 `v0.4.0` 上 `git apply --check` 通过。
- **运行实测**：在隔离沙箱启动 0.4，巡检引导 6 步、主界面、设置 10 个分区、模型库、机器人空态与编辑器、视频/图像视图、用量限制页、命令面板、模型选择弹层、原生文件对话框；1320×860 与 980×660 下文字横向溢出/省略截断 0 处、未替换占位符 0 处；语言切换即时生效、切回英文可还原、刷新后保持；原生文件夹选择框标题随语言切换；页面重载无控制台异常与 CSP 违规。
- **实测中修掉的问题**：18 条 0.3 规则句式改为 `${...}` 后漏译、过宽模板 `{used} of {experts}` 误伤正文、模板同优先级抢匹配、`"Resets in "` 尾随空格永不命中、语言下拉 `English` 被翻译、引擎（Rust）输出的档位标题/硬件提示/模型简介未覆盖等。

**尚未实测**：未下载 23.9 GB 的 Qwen 4，模型加载/推理/流式回复/工具调用/图像·视频生成结果/下载进度等真实状态未在界面出现（相关字符串已进词典并做函数级验证）；MaxxBot 全屏告警窗、PC Maxxer 浮层、视频播放页为独立页面，暂未接入；macOS / Linux 未实机验证。

## 给维护者与上游的说明

- 官方仓库当前**没有 i18n 基础设施**（无 `i18n/` 目录、无 `en.json`）。本目录的资源与最小接入用于先落地中文，不做大规模架构重构。
- 若上游采用正式 i18n 框架（约定 `t()` 调用点与语言包目录），只需迁移同一份 `zh-CN.json`（键即英文原文），无需重新翻译。
- 渲染层的 DOM 兜底是过渡方案（默认语言仍为 English，仅在选择 zh-CN 后生效），后续可逐步把源码界面字符串替换为显式 `t('English source', { vars })` 调用并移除兜底逻辑。
- 本目录内容以 **MIT License** 发布，与仓库根 [`LICENSE`](../LICENSE) 一致；LocalMaxxer 名称与相关权利归原作者所有，本仓库为非官方第三方汉化项目。
