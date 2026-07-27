# TimeWeaver — Product Requirements Document

**Status:** Draft
**Initiative:** timeweaver
**Owner:** Walter Chen
**Context:** Jac Language Hackathon
**Budget:** ~4 hours build
**LLM:** DeepSeek (OpenAI compatible)

---

## 1. Overview

TimeWeaver is a full-stack Jac web app where your past memories and your future plans live as nodes on a single, self-persisting graph — rendered as a 3D Monopoly-style board. The protagonist is **You**: a Chinese tourist based in Shanghai, who has been to Tokyo (woven memories: loves walkable cities, had amazing sushi) and is choosing between two regions — USA (New York, San Francisco, Los Angeles) or Europe (Paris, Rome). Cities rise as low-poly landmarks on a Monopoly-style board; every city card shows a match score against your memories (walkable score / car-city score). A game piece (plane or car) carries you between cities (drive legs open a rental car chooser). Arriving drills one level deeper into attractions, where the agent has already placed the best sushi in town because you loved sushi in Tokyo. Trips are scheduled plan nodes chained by Next edges; choosing more spots (+1 day) makes the trip schedule ripple downstream and asks you to re-pick. When a trip completes, it flips into a memory that feeds the next plan. **The board IS the graph** — traveling is literally walker traversal you can watch.

---

## 2. Problem & Motivation

### 2.1 The AI World Problem

The two hottest least-solved problems in agents right now are **long-term memory** (agents that remember you across sessions) and **agentic planning** (agents that reason forward from what they know). Today these are two separate hard stacks: a memory store + a planner + a state machine + a graph DB + a vector store + an agent framework, glued together in Python.

### 2.2 The Insight

Memory and plan are the same thing at different points in time. A plan is a not-yet-happened memory; a memory is a plan that came true. Modeled as a graph, the two are one node type separated by a single status field — and "a past experience informs a future plan" is literally one edge.

### 2.3 Why This Is a Jac Showcase

Jac's Object Spatial Programming makes this closed loop nearly free. Below is a direct comparison — what Python + LangGraph forces you to build vs what Jac gives you for free.

#### 能力对比

| 你要做的事 | Python + LangGraph | Jac |
|-----------|-------------------|-----|
| **数据持久化** | 选 DB + ORM + migration + session管理（~200行） | **0 行** — 节点挂 `root` 下自动持久化，per-user 天然隔离 |
| **记忆↔计划翻转** | 两张表 + 迁移脚本 + 外键处理 + 子节点迁移 + 事务回滚（~50行+测试） | **一行 `kind = MEMORY`** — 同节点、同边、同图，颜色从蓝变金 |
| **递归层级（4层钻取）** | 4 个函数或手写递归状态管理，每层不同参数 | **1 个 walker 走 4 次** — `enter_place` 沿 `Within` 边递归自己 |
| **交通规则** | 散落在 `booking_agent.py` 和 UI 组件里 | **在 `Route` 边上** — `modes: [PLANE, CAR]`，规则在图里不在代码里 |
| **行程变动传播** | 手写 `cascade_update()` 遍历链表 + 标记 + 边界条件（~40行） | **Walker 沿 `Next` 边链走过去** — 顺延日期、标记 `NEEDS_REVIEW` |
| **AI 调用** | LangGraph `create_react_agent` → tool schema → ReAct loop → 解析 → 类型校验 | **`by llm(tools=[...])`** — 语言原语。编译器构建 prompt，强制返回类型 |
| **AI Schema ≠ Storage Schema** | Agent 返回 dict 直接塞 ORM → 字段名变更即炸 | **`by llm` 返回 Obj，不能返回 node** — AI schema 和 storage schema 永不互撞 |
| **人脉/图谱** | Graph DB（Neo4j） + ORM + Agent 框架 三套独立系统 | **同一张图** — Memory + Plan + Person + Place 全部是同一张 persisted graph |

#### Judge Soundbite

| Python + LangGraph | Jac |
|-------------------|-----|
| "我们用 FastAPI + LangGraph + PostgreSQL + Neo4j + Redis，9 个子系统通过 REST 通信" | "一个文件。一张图。Walker 在上面走。" |
| 脚手架代码 ~400 行 | 脚手架代码 **0 行** |
| 4 小时搭基础架构 | 4 小时写 demo |

**一句话：Python 选手花 2 小时搭脚手架，你花 4 小时秀 demo。**

### 2.4 布局：聊天即控制台（Chatbot → Walker Command）

**页面布局（Chatbot 作为思考 + 决策双面板）：**

```
┌──────────────────┬──────────────────────────────────────────┐
│                  │                                          │
│   💬 Chatbot     │          🗺️ 3D 棋盘 / 侧边栏               │
│  (对话+思考流)    │                                          │
│                  │   ┌──────────────────────────────────┐   │
│  ┌────────────┐  │   │                                  │   │
│  │ 🧠 正在分析  │  │   │     🏙️ SF    🗽 NYC    🗼 Tokyo  │   │
│  │ 李薇的记忆… │  │   │                                  │   │
│  │            │  │   │        ✈️                         │   │
│  │ 🧠 东京步行 │  │   │    上海 ────▶ SF                   │   │
│  │ 偏好匹配:   │  │   │                                  │   │
│  │ SF 94% ✅  │  │   │  侧边栏弹出 →                      │   │
│  │            │  │   │  [城市速写] [机票] [酒店]            │   │
│  │ 🧠 正在生成 │  │   │  [餐厅] [交通] [朋友]              │   │
│  │ 机票选项…   │  │   │                                  │   │
│  │ 东航 MU589  │  │   │                                  │   │
│  │ ¥4,200 推荐 │  │   │                                  │   │
│  │            │  │   │                                  │   │
│  │ 🧠 正在生成 │  │   │                                  │   │
│  │ 酒店选项…   │  │   │                                  │   │
│  │            │  │   │                                  │   │
│  │ 李薇:       │  │   │                                  │   │
│  │ 把我移到SF  │  │   │                                  │   │
│  └────────────┘  │   └──────────────────────────────────┘   │
│                  │                                          │
│  [输入框_______]  │                                          │
│                  │                                          │
└──────────────────┴──────────────────────────────────────────┘
```

**核心交互模式：UI 点击 = 自动打字，聊天是唯一通道**

**所有操作走同一条路：** 用户打字和 UI 点击没有区别。点击城市、点 Add to Trip、拖拽棋子——系统自动把操作翻译成自然语言消息，输入聊天框。LLM 收到的永远是自然语言，更新 graph 的永远是同一个流程。

```
UI 点击「旧金山」
  → 聊天框自动输入 "I choose 旧金山"
  → by llm 收到消息 → 理解意图 → spawn walker → 更新 graph
  → SSE 流式输出 🧠思考 + 侧边栏数据 + 棋盘更新

UI 点击 [+ Add to Trip] Mustang
  → 聊天框自动输入 "I choose the Mustang convertible for SF to LA"
  → by llm → 创建 Step → 费用更新 → 🧠流式输出

用户打字 "SF 加一天"
  → 同上。和点击走完全一样的路径。
```

**没有两套逻辑。** 打字和点击是同一个入口的两张皮。LLM 只认识自然语言。

| 用户操作 | 聊天框自动输入 | LLM 理解后做什么 |
|---------|--------------|-----------------|
| 点击城市「旧金山」 | "I choose 旧金山" | 生成城市速写 + 机票/酒店/餐厅/交通/朋友 → 侧边栏 + 🧠思考流 |
| 点击 [+ Add to Trip] Mustang | "I choose the Mustang convertible for SF to LA" | 创建 RENTAL Step → HasStep → Plan → 费用更新 |
| 点击 [👋 打招呼] 陈一鸣 | "I want to meet 陈一鸣 in SF" | 创建 MEET Step → 检查 availability |
| 点击 [🚀 出发] | "I'm ready to enter 旧金山" | enter_place walker → Within边 → 景点棋盘 |
| 拖拽天数 +1 | "SF +1 day" | reschedule walker → Next链传播 |
| 打字 "SF 加一天" | （原样） | 同上，完全一样的路径 |
| 粘贴旅行日记 | （原样） | memory_weaver 提取标签+偏好 → Memory 节点 |

**3D 棋盘交互：**

| 操作 | 效果 |
|------|------|
| 左键拖拽 | 旋转棋盘 |
| 右键/中键拖拽 | 平移棋盘 |
| 滚轮 | 缩放 |
| 键盘 1-5 | 快速选择对应城市（NY/SF/LA/Paris/Rome） |
| 双击 3D 地标 | = 点击城市卡片 |
| B / 0 / W 键 | 返回世界棋盘 |

**城市选择 → 进入城市（先选交通工具，再飞入，到了再订）：**

1. **点击城市卡片** → 显示可用交通方式（✈️ Plane / 🚗 Car / 🚄 Train），取决于 Route 边的 `modes`
2. **选择交通方式** → ✈️/🚗 动画沿弧线飞到城市 → **直接进入城市内部**
3. **进入后** → 右侧面板出现 5 个可展开分类，每类 3 个 LLM 选项，各有 **「+ Add to Trip」** 按钮
4. **点击 Add to Trip** → 按钮变为 **「✓ Added」**（再点取消）→ 底部 **「✅ Confirm Booking」** 创建 Step 节点

**左侧面板：双标签 Chat + Diary**

| 标签 | 内容 |
|------|------|
| **💬 Chat** | AI 对话面板。所有操作（点击城市、Add to Trip、Confirm Booking）自动生成聊天消息。LLM 思考过程流式展示：Pull 小红书 → Extract tags → Match → Generate |
| **📖 Diary** | 李薇的历史旅行日记。3 篇完整小红书风格 vlog，每篇在新标签打开（`diary-tokyo.html` / `diary-seoul.html` / `diary-singapore.html`），包含每日详情、LLM 提取的记忆标签和关键偏好信号 |

**进入城市后：**
- 城市棋盘居中放大，占据中央视野
- 世界棋盘、海洋、其他城市全部隐藏
- 圆形区域（半径 8）+ 金色边框 + 网格线
- 景点/餐厅/朋友棋子沿圆环排列（半径 6.5），柱子 + emoji 图标 + 名称标签
- AI 推荐选项带紫色发光环
- 中心金色圆柱 + 金球 + 城市名
- ← Back 按钮返回世界

**设计原则：**

1. **聊天是唯一通道。** UI 点击 ≠ 独立操作。UI 点击 = 系统帮你把自然语言输入聊天框。LLM 收到的永远是消息，不是结构化 payload。

2. **LLM 统一入口。** 所有消息（用户打的 + 系统代打的）→ 同一条路径 → `by llm` 理解意图 → spawn walker → 更新 graph → SSE 流式返回 🧠思考 + 数据。不存在"聊天走 A 路径、点击走 B 路径"。

3. **聊天框有记忆。** 聊天历史（用户消息 + LLM 思考 + 系统代发的选择）全部存为 Entry(kind="chat")，ChatHistory 边链起来。翻聊天记录 = 翻这次旅行的完整决策日志。

4. **LLM 思考过程全部可见。** 🧠 不管消息来源是打字还是点击，chatbot 面板始终流式展示 `by llm` 的推理过程。用户点「旧金山」→ 系统输入 "I choose 旧金山" → chatbot 显示 `🧠 正在匹配李薇的记忆图谱…东京步行偏好匹配中…旧金山综合评分: 94%…正在生成机票选项…`。用户看到的是 LLM 在背后翻阅记忆、匹配偏好、推理决策的完整链路。

---

## 3. Goals & Non-Goals

### 3.1 Goals

- **G1:** Demonstrate Jac's unique OSP + `by llm` combo — something no other language does concisely
- **G2:** Ship a live, working, visually striking demo in the browser within ~4 hours
- **G3:** Solve a problem that already reads as genuinely useful (a personal life/travel planner with memory)
- **G4:** Show real technical depth: forward reasoning agent, tool calling, status migration loop

### 3.2 Judging Alignment

Targets all our criteria the user confirmed: language showcase + WOW demo + technical depth. Tiebreaker when scoping decisions collide: maximize WOW.

### 3.3 Non-Goals (explicit YAGNI for 4h)

- **No real APIs — all data is mock.** 机票、酒店、景点门票、小红书爬虫、LinkedIn 人脉 — 全部由 `by llm` 根据世界知识生成逼真的 mock data。不接任何外部 API。场景真实感靠 LLM 的世界知识保证，不靠实时数据。
- No mobile native / WASM targets (Jac supports them; out of scope here)
- No production auth hardening — use Jac's built-in login/signup as-is
- No multi-user collaboration on a shared graph (per-user is enough for the demo)
- No fine-grained editing UI (delete/rename nodes) beyond what the demo needs

---

## 4. Users & Primary Scenario

**Primary user:** You — a Shanghai-based developer/hacker. Past trips: Beijing (798 + 胡同迷路), Tokyo (秋叶原 Arduino + 钱汤咖啡 + 系统设计)。Hackathon history: ETHGlobal Shanghai 2025 (3D 可视化 🏆), HackShanghai 2025 (AI 旅行助手 Top 10), JacHackathon 2026 (进行中)。Diaries at `diary-me-beijing.html` / `diary-me-tokyo.html` / `diary-me-hackathon.html`。

**LLM Memory → Graph → Search → Match flow:**

1. **LLM pulls your diaries** → extracts preferences: 系统设计思维、3D可视化、轻框架执念、咖啡馆远程办公
2. **LLM updates your graph** → 你的 Memory/Plan 节点 + 偏好信号写入
3. **LLM searches the graph** → 找到匹配用户 **李薇 @VitaWei**（82% match: 建筑爱好、咖啡文化、步行城市）
4. **LLM loads 李薇's SF diary** → 李薇去过旧金山，写了 6 天详细日记（`diary-liwei-sf.html`）
5. **Cross-reference recommendation** → 李薇的 SF 体验 × 你的偏好 → 个性化推荐：
   - 🍣 李薇说 Japantown omakase "比东京更甜" → 匹配你的东京寿司记忆
   - ☕ Sightglass Coffee（旧仓库改造，6m高窗）→ 匹配你的远程办公+建筑爱好
   - 🌉 金门大桥 → 李薇认证"雾里像悬空城市"→ 匹配你的系统设计美学

**The Journey Board demo:** 3D Monopoly-style world board. Shanghai home + US/EUROPE zones + 5 low-poly city landmarks. Click city → select transport (✈️/🚗/🚄) → fly/drive animation → enter city → right panel shows LLM-generated recommendations, each referencing 李薇's SF diary where applicable. Options have **「+ Add to Trip」** toggle → Confirm Booking creates Step nodes.

**Seeded from chat:** Past diaries pasted into chat → `MemoryWeaver` extracts tags, preference signals, emotional anchors → memory nodes in the graph. Chat is the primary UI (left panel, §2.4).

**Travel:** From Shanghai, every route is plane only (the Pacific is a missing car edge on `Route`). Pick SF → plane traces arc → pawn relocates. SF→LA is drive-eligible (Route edge has both PLANE + CAR) → car rental chooser appears (Mustang convertible, Highway 1).

**Recursive drill-down:** Enter city → attraction board → sub-spot board. ONE generic walker (`enter_place`) at every level; `by llm` lazily generates unvisited levels; the graph persists them.

**TimeWeave:** +1 day in SF → `reschedule_walker` walks the Next edge chain → LA slides from Aug 16 to 17 → Mustang rental dates mismatch → Step status flips to NEEDS_REVIEW → user gets re-pick prompt.

**Plan → Memory:** "Trip complete" → walker flips `kind: MEMORY` → the same node becomes reference for the next trip. One field flip. No migration.

**Under the hood:** One click reveals the real graph: regions → Within → cities → Route edges → Next chained trips → HasStep → the walkers walking on it.

---

## 4b. 详细用户故事线 — 李薇的旅程

### 4b.1 用户画像

| 属性 | 值 |
|------|-----|
| **姓名** | 李薇 |
| **年龄** | 28岁 |
| **常住** | 中国上海 |
| **职业** | 自媒体内容创作者 / 社交媒体运营 |
| **旅行风格** | 🚶 步行风景 · 🍜 美食体验 · 📸 网红打卡 |
| **预算** | ¥72,000（约 $10,000 USD） |
| **时间窗口** | 2026年8月10日–20日（10天） |
| **困境** | 欧洲 🇪🇺 还是美国 🇺🇸 — 选不出来 |

李薇是小红书重度用户。每一次旅行都记录在案，每一顿饭都拍照，每一条街道都可能是素材。她的旅行决策由三个核心驱动：**步行体验**（她在东京一天走过38,000步，那是她最快乐的旅行记忆）、**美食品质**（愿意为了一贯寿司提前两个月预约）、**视觉出片率**（不能拍照发小红书的旅行等于白去）。

### 4b.2 过往旅行记忆 — 虚构Vlog日记

以下是李薇写的小红书风格旅行日记。每一篇都是 App 摄入的**记忆节点**——由 `by llm` 自动提取标签、情感锚点和偏好信号。

---

#### 📍 Tokyo, Japan — March 2024 (5 days, ¥8,000 budget)

> **Day 1 — 到达东京！✨**
>
> 下午三点落地成田，Skyliner 直达上野。Airbnb 藏在巷子深处，推开窗就能看到神社的鸟居⛩️。晚上直奔**新宿思い出横丁**——窄到只能一个人过的巷子，两边全是烧鸟店，烟雾缭绕。第一家店老板是个70多岁的老爷爷，只会说日语，我指着鸡心说了句 "kore"，他烤出了我这辈子吃过最好吃的鸡心。汁水在嘴里爆开的瞬间，我知道——这趟来对了。
>
> 🏷️ #烧鸟 #思い出横丁 #hiddenGem

> **Day 2 — 步行狂魔模式 🚶‍♀️ 38,000步**
>
> 浅草 → 晴空塔 → 两国 → 秋叶原。东京真的太适合走路了——每个街区都不一样。吉祥寺的安静、下北泽的古着店、代官山的咖啡香。路上随便拐进一家地下拉面店，豚骨汤浓到**勺子能立住**。老板看我拍照，特意把碗转了个角度说 "kocchi no hou ga kirei dayo"（这边更好看）。这就是东京——连拉面师傅都有美学。
>
> 🏷️ #步行城市 #豚骨拉面 #街拍 #38k步

> **Day 3 — 涉谷十字路口 → 明治神宫 🌅**
>
> SHIBUYA SKY 日落，整个东京尽收眼底。晚上去了只有**8个座位**的寿司店（提前两个月预约的！），主厨做了40年，每一贯都像艺术品。海胆入口即化，甜到不真实。大トロ的油脂在舌头上慢慢化开的时候，我觉得排两个月队也值了。
>
> 🏷️ #SHIBUYASKY #omakase #海胆 #寿司之神

> **Day 4 — 镰仓一日游 🚃**
>
> 江之电沿着海岸线开，灌篮高手的那个路口全是打卡的人🏀。高德院的镰仓大佛，安静地坐了700多年。在镰仓高校前站拍到了和动画一模一样的画面。
>
> 🏷️ #镰仓 #灌篮高手 #江之电 #大佛

> **Day 5 — 最后一天 🥲**
>
> 筑地市场凌晨5点看金枪鱼拍卖。离开前在代代木公园坐了一下午，看人来人往。在机场买了 Tokyo Banana 和 Royce 生巧克力。东京——我一定会再回来的。
>
> 🏷️ #筑地市场 #代代木公园 #东京再会

**🏷️ 提取的记忆标签：**
`[步行城市]` `[街头小吃]` `[寿司爱好者]` `[寺庙游览]` `[咖啡文化]` `[隐藏小店]` `[公共交通]` `[夜市]` `[海滨小镇]` `[日落观景]` `[omakase]` `[古着购物]`

**📊 关键偏好信号：**
- 🔴 **步行友好度 = 刚需。** 38,000步的那一天是她最快乐的旅行记忆。不能步行的城市直接扣分。
- 🔴 **美食品质 > 预算。** 愿意提前两个月预约对的寿司店。品质优先于价格。
- 🔴 **真实性 > 观光化。** 隐藏小巷 > 攻略景点。思い出横丁 > 东京塔。
- 🟡 **视觉叙事很重要。** 每一顿饭、每一条街都是内容。拍照友好度影响体验评价。

---

#### 📍 韩国首尔 — 2024年10月（4天，预算 ¥5,000）

> **Day 1 — 首尔初印象 🔥**
>
> 仁川机场 AREX 到首尔站，第一感觉：**这座城市不睡觉**。住在弘大附近，下楼就是街头表演——练习生跳舞、独立乐队演出、rap battle。晚上明洞街头辣炒年糕+鱼饼，辣到流眼泪但停不下来。韩国人吃辣是真的狠。
>
> 🏷️ #弘大 #街头表演 #辣炒年糕 #不夜城

> **Day 2 — 景福宫 + 北村韩屋村 👘**
>
> 穿了韩服进景福宫（免门票！），感觉自己穿越了。北村的坡路走了三个小时，每个转角都是不一样的韩屋屋顶线。附近一家**开了40年的参鸡汤店**——汤底白得像牛奶，鸡肚子里塞满了糯米和人参。人生鸡汤。
>
> 🏷️ #韩服体验 #景福宫 #北村 #参鸡汤

> **Day 3 — 梨泰院 + 南山塔 ☕**
>
> 梨泰院的咖啡店密度令人发指。选了一家**屋顶咖啡**，能看到南山塔全景。下午爬南山（这次才15,000步😂）。晚上在塔上挂了锁，许了愿。然后——炸鸡+啤酒在汉江边吃，本地人都是铺个垫子直接坐草地上，氛围感拉满。
>
> 🏷️ #梨泰院咖啡 #南山塔 #挂锁 #汉江炸鸡

> **Day 4 — 最后的逛吃 + 汗蒸房 🧖‍♀️**
>
> 广藏市场：绿豆煎饼、生拌牛肉、**活章鱼**（真的会动！）、麻药紫菜包饭——名字没骗人，真的上瘾。离开前去了一家地下室的 jjimjilbang（汗蒸房），躺在地暖上敷着羊角毛巾，整个人活过来了。以后每次旅行最后一天都要安排汗蒸。
>
> 🏷️ #广藏市场 #活章鱼 #汗蒸房 #旅行仪式

**🏷️ 提取的记忆标签：**
`[街头小吃]` `[夜生活]` `[宫殿历史]` `[咖啡文化]` `[辛辣食物]` `[夜市]` `[韩屋建筑]` `[公共交通]` `[城市观景台]` `[汗蒸养生]` `[屋顶咖啡]` `[汗蒸房仪式]`

**📊 关键偏好信号：**
- 🔴 **夜生活很重要。** 早睡的城市扣分。弘大凌晨四点的街头表演是她对"活着"的定义。
- 🔴 **咖啡文化是决策因子。** 屋顶景观 > 一切。梨泰院的咖啡密度是衡量城市品质的标尺。
- 🟡 **食物 = 冒险。** 活章鱼？来。辣到流泪？继续。美食就是旅行的主线剧情。
- 🟡 **养生仪式感。** 最后一天汗蒸房 = 旅行标配。这个习惯会带到以后每一次旅行。

---

#### 📍 新加坡 — 2025年6月（3天，预算 ¥4,000）

> **Day 1 — 花园城市是真的 🌿**
>
> 樟宜机场出来就是花园——**Jewel 室内瀑布**太震撼了，40米高的水幕从穹顶倾泻下来。住在滨海湾附近，窗外就是 Marina Bay Sands。晚上老巴刹：沙爹烤串一条街，炭火味和花生酱的甜香混在一起，冰椰子水是赤道生存法则🥥。
>
> 🏷️ #樟宜机场 #Jewel瀑布 #老巴刹 #沙爹

> **Day 2 — 多元文化一日游 🌏**
>
> 上午**小印度**：竹脚中心的印度煎饼+拉茶，彩色房子怎么拍都好看。中午**甘榜格南**：苏丹回教堂金色圆顶在阳光下发光，阿拉伯街的香水店一瓶一瓶地闻。下午**牛车水**：佛牙寺、麦士威熟食中心，排了40分钟买到**天天海南鸡饭**——皮滑肉嫩鸡油饭，值得。晚上克拉码头喝新加坡司令，河对岸的CBD灯光像科幻片。
>
> 🏷️ #小印度 #甘榜格南 #牛车水 #海南鸡饭 #3cultures1day

> **Day 3 — 最后一天 🌺**
>
> 滨海湾花园 Cloud Forest + Supertree Grove。那个室内瀑布和兰花展美到哭。然后在机场买了斑斓蛋糕和肉骨茶料包——把新加坡的味道带回家。
>
> 🏷️ #滨海湾花园 #CloudForest #SupertreeGrove

**🏷️ 提取的记忆标签：**
`[花园城市]` `[小贩美食]` `[多元文化]` `[现代建筑]` `[热带氛围]` `[鸡尾酒文化]` `[街拍摄影]` `[高效交通]` `[美食市场]` `[植物园]` `[一日三文化]`

**📊 关键偏好信号：**
- 🔴 **小贩中心是魔法。** $3 的米其林推荐 > 米其林三星。天天海南鸡饭排队40分钟也值。
- 🔴 **建筑激发灵感。** Jewel瀑布、MBS、Supertree——她是来拍建筑的，不只是来旅游的。
- 🟡 **多元文化密度 = 理想模式。** 一天内步行穿越三个文化区——这是她评估目的地的新标准。
- 🟡 **热带天气无所谓**，只要有空调和冰椰子水。

---

### 4b.3 当下的困境 — 去哪？

现在是2026年7月。李薇打开 TimeWeaver，输入：

> **"我有10天假期（8月10-20日），预算1万美金。欧洲或者美国。我选不出来。帮帮我。"**

三份丰富的记忆档案已加载：

| 记忆 | 天数 | 关键信号 | 规划权重 |
|------|------|----------|----------|
| 东京 🗼 | 5天 | 步行城市、寿司执念、隐藏小巷、omakase | **主权重** — 情感锚点最强 |
| 首尔 🇰🇷 | 4天 | 夜生活、咖啡文化、辛辣食物、汗蒸房 | **次权重** — 生活方式偏好 |
| 新加坡 🇸🇬 | 3天 | 小贩美食、多元文化密度、建筑摄影 | **辅助权重** — 效率+多样性模式 |

### 4b.3b 城市侧边栏 — 点击城市 ≠ 直接进入景点

**核心交互规则：** 用户在世界棋盘上点击城市卡片 → **不直接跳进景点层**。屏幕右侧弹出一个侧边栏，LLM 综合该城市的所有信息，生成一套完整的「城市速写 + 出行建议」。用户可以在这里选择机票、酒店、餐厅、交通等，也可以什么都不选，直接进去，以后再说。

#### 侧边栏内容结构

```
┌─────────────────────────────────────────────────────────┐
│  🏙️ 旧金山 — 城市速写                    [✕ 关闭]        │
│  ─────────────────────────────────────────────────────  │
│                                                         │
│  📝 LLM 城市总结                                         │
│  ┌──────────────────────────────────────────────────┐   │
│  │ "旧金山和你的东京记忆高度匹配（94%）。步行友好，Ferry  │   │
│  │  Building 像你的筑地市场，寿司不输东京。8月均温18°C， │   │
│  │  早晚需薄外套。上海直飞约11小时。市区景点集中在东北角， │   │
│  │  步行+缆车搞定一切。"                                │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  ✈️ 机票选择                       [由 LLM 生成3个选项]    │
│  ┌──────────────────────────────────────────────────┐   │
│  │ ○ 东航 MU589  8/11 09:00→08:30  ¥4,200  推荐⭐     │   │
│  │   直飞，上午到，下午就能开始玩                         │   │
│  │ ○ 国航 CA985  8/11 13:00→11:30  ¥3,600             │   │
│  │   直飞，便宜但到达已中午                              │   │
│  │ ○ 大韩 KE23   8/11 08:00→12:00  ¥3,100             │   │
│  │   首尔转机，便宜但多花5小时。你说过喜欢首尔机场？😏      │   │
│  │                                          [以后再说]  │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  🏨 酒店选择                       [由 LLM 生成3个选项]    │
│  ┌──────────────────────────────────────────────────┐   │
│  │ ○ The Marker (联合广场)  ¥1,200/晚  推荐⭐           │   │
│  │   精品酒店，步行10分钟到Ferry Building，楼下3家咖啡馆  │   │
│  │   匹配你首尔的咖啡文化偏好                            │   │
│  │ ○ Hotel Kabuki (日本城)  ¥950/晚                    │   │
│  │   日式风格，离金门大桥近，匹配你的东京情结              │   │
│  │ ○ HI SF Fisherman's Wharf  ¥350/晚                 │   │
│  │   青旅，省钱留给好吃的                                 │   │
│  │                                          [以后再说]  │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  🍽️ 餐厅推荐                      [由 LLM 根据记忆生成]    │
│  ┌──────────────────────────────────────────────────┐   │
│  │ ☐ Omakase (银座次郎风格)  ¥800/人                   │   │
│  │   "匹配你东京omakase记忆"               [+ Add to Trip]│
│  │ ☐ Ferry Building海鲜  ¥200/人                      │   │
│  │   "类似筑地市场的逛吃体验"               [+ Add to Trip]│
│  │ ☐ 屋顶酒吧 (Mission区)  ¥150/人                      │   │
│  │   "匹配首尔屋顶咖啡偏好。陈一鸣推荐"      [+ Add to Trip]│
│  │                                          [以后再说]  │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  🚗 市内交通                                               │
│  ┌──────────────────────────────────────────────────┐   │
│  │ ○ 步行 + 缆车  ¥50/天  推荐⭐                        │   │
│  │   "旧金山步行友好，匹配你38,000步的东京模式"            │   │
│  │ ○ 租车 (仅SF→LA段触发)                                │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  👥 朋友在附近                                             │
│  ┌──────────────────────────────────────────────────┐   │
│  │ 🧑 陈一鸣 (大学同学) — Mission区                    │   │
│  │   懂吃、知道隐藏酒吧。周末有空。上次联系：2025年3月     │   │
│  │   [👋 打招呼]                      [+ Add to Trip]  │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  🎫 景点门票预告                                          │
│  ┌──────────────────────────────────────────────────┐   │
│  │ 恶魔岛 — ⚠️ 需提前2周订票                              │   │
│  │ 金门大桥 — 免费，随时可去                              │   │
│  │ 进入城市后可逐个景点选择 →                              │   │
│  │                                          [以后再说]  │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  📊 费用预估                                             │
│  ┌──────────────────────────────────────────────────┐   │
│  │ 机票 ¥4,200 + 酒店 ¥6,000 (5晚) + 预估消费 ¥5,000    │   │
│  │ = 约 ¥15,200 / 用掉 $2,100 of $10,000              │   │
│  │ 剩余预算充足 ✅                                       │   │
│  └──────────────────────────────────────────────────┘   │
│                                                         │
│  [🔄 重新生成建议]   [以后再说，先进城]   [🚀 出发！进入城市] │
└─────────────────────────────────────────────────────────┘
```

#### 侧边栏交互规则

1. **不选也行。** 机票、酒店、餐厅、门票都不是必选项。用户可以直接点「以后再说，先进城」或「🚀 出发！进入城市」跳过所有选择。进了城市之后，随时可以在右下角打开侧边栏补选。

2. **选中即 +Add to Trip。** 每一行旁边有一个 `[+ Add to Trip]` 按钮。点了之后：
   - 该项立即创建为 `Step` 节点（status: `CHOSEN`），挂到当前城市的 Plan 节点下
   - 费用预估实时更新
   - 按钮变为 `[✓ Added]`（绿色勾）
   - 可以点 `[✕ Remove]` 撤销

3. **以后再说。** 每个品类（机票/酒店/餐厅/门票）都有 `[以后再说]` 链接。点击后该品类折叠，不影响其他品类的选择。用户可以在城市内任何时间重新打开侧边栏补选。

4. **LLM 生成时机。** 点击城市的瞬间，后台 `by llm` 并行拉起 `DestinationMatcher` + `BookingAgent` + `SocialGraphExplorer` 三个技能。城市速写先出（1-2秒），其他卡片流式加载。

5. **记忆关联标注。** 每个推荐都标注"匹配了你哪段记忆"——酒店"楼下3家咖啡馆 → 匹配首尔咖啡偏好"。让用户感知到推荐不是随机的。

6. **朋友高亮。** `SocialGraphExplorer` 在该城市找到联系人时，橙色边框突出显示，提供 `[👋 打招呼]` 和 `[+ Add to Trip]`（把拜访朋友也加进行程）。

7. **关闭侧边栏。** 点 `[✕]` 回到世界棋盘，什么都没丢——已选的 Step 节点已经在 Plan 里了。

### 4b.4 LLM 规划技能

Agent（基于 `by llm` + ReAct tool calling）部署以下技能来回答李薇的问题：

---

#### 🧠 技能1：`MemoryWeaver` — 偏好与味觉提取

| | |
|---|---|
| **触发条件** | 用户粘贴旅行日记或在聊天中谈论过往旅行 |
| **输入** | 自然语言——vlog 文本、小红书帖子、聊天消息 |
| **输出** | 结构化 `Memory` 节点：`tags[]`（标签）、`preference_signals[]`（偏好信号）、`emotional_anchors[]`（情感锚点）、`weight: float`（权重） |
| **示例** | "在东京走了38000步..." → `{tags: [步行城市, 街头小吃], anchors: [三万八千步之日, omakase吧台], weight: 0.9}` |

---

#### 🧠 技能2：`DestinationMatcher` — 个性化城市评分

| | |
|---|---|
| **触发条件** | 用户问"我该去哪里？" |
| **输入** | 候选城市 + 用户完整记忆图谱 |
| **输出** | 每个城市的评分卡：匹配百分比 + 解释 |

| 城市 | 评分 | 裁判理由 |
|------|------|----------|
| **旧金山** | ★★★★★ 94% | "步行体验匹配你的东京记忆。Ferry Building = 筑地市场海鲜版。寿司水平不输东京。SF→LA 沿海自驾 = 你镰仓江之电海岸线体验的升级版。" |
| **巴黎** | ★★★★☆ 82% | "步行友好、咖啡文化匹配首尔。博物馆密度极高。但没有小贩中心等价物——美食是坐下吃而非街头逛吃。" |
| **纽约** | ★★★★☆ 78% | "24小时不夜城（首尔匹配）。曼哈顿步行友好。但出城依赖飞机，多城市串联不如加州灵活。" |
| **罗马** | ★★★☆☆ 65% | "美食+历史深度。但八月酷暑+人潮。夜生活密度不如首尔。没有海岸自驾选项。" |
| **洛杉矶** | ★★☆☆☆ 38% | "汽车城市警告 ⚠️ 38,000步的东京日在这里物理上不可能。美食很棒但分散在1300平方公里上。" |

---

#### 🧠 技能3：`ItineraryBuilder` — 逐日行程构建

| | |
|---|---|
| **触发条件** | 用户选定区域+城市 |
| **输入** | 城市、日期窗口（8.10-8.20）、预算（$10k）、记忆图谱 |
| **输出** | 逐日计划：活动、时间段、预订占位符、每天"为什么适合你"的注解 |
| **约束条件** | 步行友好路线、美食密度、Instagram黄金时刻、Route边的交通模式（飞机/汽车） |
| **示例** | "Day 1（8月11日）：下午2点落地SFO → Ferry Building午餐（匹配筑地市场记忆）→ 金门大桥日落步行（匹配SHIBUYA SKY日落记忆）→ 晚：__寿司（匹配omakase锚点）" |

---

#### 🧠 技能4：`BookingAgent` — 机票/酒店/景点/租车一站式预订（Mock Data）

| | |
|---|---|
| **触发条件** | 用户确认行程中的一段 |
| **输入** | 行程段详情（出发地→目的地、日期、人数1人、记忆图谱偏好） |
| **输出** | 每个品类3个排序选项，各附"为什么适合你"说明。选定 → `Step` 节点 |
| **数据来源** | ⚠️ **全部 Mock。** 不接任何订票 API。机票/酒店/租车/门票数据由 `by llm` 根据世界知识生成逼真 mock（真实航司名、合理价格区间、真实酒店名）。场景说服力靠 LLM 世界知识，不靠实时查询。 |
| **机票排序** | 性价比优先（非最便宜）：出发时间便利性 × 价格 × 航司品质 |
| **酒店排序** | 精品酒店 > 连锁酒店，步行可达 > 一切，附近有咖啡馆 = 加分（首尔偏好） |
| **租车** | 仅当 Route 边有 `CAR` 模式时触发。SF→LA 推荐 Mustang 敞篷（1号公路，匹配镰仓海岸线记忆） |
| **景点门票** | 预售+时间段，"黄金时刻"时段优先分配给拍照打卡点 |

---

#### 🧠 技能5：`RescheduleWeaver` — 时间编织传播

| | |
|---|---|
| **触发条件** | 用户增减城市天数（"SF +1天"） |
| **输入** | 变更的计划节点 + 新的住宿天数 |
| **动作** | 沿 `Next` 边链步进 → 下游日期顺延 → 受影响的 `CHOSEN` Step 标记为 `NEEDS_REVIEW` |
| **输出** | 更新后的下游计划 + 每个 NEEDS_REVIEW step 的重新选择提示 |
| **示例** | "SF +1天" → LA 从8.16滑到8.17 → Mustang租车日期不匹配 → NEEDS_REVIEW → "你的LA租车日期已变更。重新选择？" |

---

#### 🧠 技能6：`SocialGraphExplorer` — 好友与内行情报发现（Mock Data）

| | |
|---|---|
| **触发条件** | 用户选定目的地 |
| **输入** | 城市 + 用户社交图谱 |
| **数据来源** | ⚠️ **全部 Mock。** 不接 LinkedIn API，不爬小红书。朋友信息（姓名、关系、本地情报）和内行帖子内容全部由 `by llm` 根据世界知识虚构生成，逼真即可。 |
| **动作** | 1) `by llm` 为该城市虚构1-3个合理的"联系人" → `Friend` 节点 + `FriendIn` 边。2) `by llm` 虚构几条"高互动帖子" → `InsiderTip` 节点。3) 按与用户记忆偏好的相关度排序。 |
| **输出** | 好友节点 + 内行情报节点，展示在城市侧边栏 |
| **示例** | SF："陈一鸣（大学同学）住在SF——知道Mission区的隐藏酒吧。上次活跃：2天前（虚构）。" + "小红书：37篇关于SF咖啡步行路线的高互动帖子（虚构），匹配你的首尔咖啡馆偏好" |

---

### 4b.5 旅行图谱 — 每个节点都是独特的个体

TimeWeaver 的图谱**不是**分类数据库。每个人、每个景点都是一个独立的节点，拥有**被发现**而非**被预定义**的属性。

#### 景点节点都是独一无二的

两家寿司店绝不相同——它们有完全不同的属性：

| 地点 | 独特属性（发现而来，非模板填充） |
|------|----------------------------------|
| **数寄屋桥次郎（银座）** | `步行可达: 是`, `座位: 8个`, `风格: "江户前"`, `主厨经验: 40年`, `预约: "提前数月"`, `人均: "¥¥¥¥"`, `拍照政策: "禁止视频"`, `氛围: "严肃专注"` |
| **筑地鱼河岸（筑地）** | `步行可达: 是`, `座位: 0`（立食）, `风格: "休闲"`, `预约: "直接walk-in"`, `人均: "¥"`, `拍照政策: "随意"`, `氛围: "热闹市场"`, `最佳时间: "凌晨5点"` |
| **金门大桥** | `可步行: 是`, `打卡机位: 12个`, `最佳时间: "日落"`, `拥挤程度: "高"`, `附近美食: ["Ferry Building"]`, `费用: 0`, `起雾概率: 60%`, `附近可租自行车: 是` |
| **弘大** | `可步行: 是`, `夜生活密度: "首尔最高"`, `平均打烊时间: "凌晨4点"`, `街头表演: 是`, `年龄段: "20代"`, `购物: "独立设计师品牌"`, `咖啡馆聚集: 是` |
| **滨海湾金沙** | `可步行: 否`, `拍照角度: 4个`, `费用: "¥¥¥"`, `屋顶酒吧: 是`, `无边泳池: "仅限住客"`, `最佳时间: "蓝调时刻"`, `购物: "奢侈品"` |
| **恶魔岛** | `可步行: 部分`, `需渡轮: 是`, `预约: "提前数周"`, `语音导览: 是`, `游览时长: "3小时"`, `夜间tour: 有`, `拍照风格: "暗调黑白"` |

#### 人脉节点 — 朋友也是图谱的一部分

LinkedIn 爬虫发现联系人后，每个人成为一个独立节点：

| 联系人 | 独特属性 | 与地点的边 |
|--------|----------|------------|
| **陈一鸣** | `关系: "大学同学"`, `懂吃: 是`, `本地情报: "SF隐藏酒吧"`, `空闲时间: "周末"`, `最近联系: "2025年3月"`, `来源: "LinkedIn"` | `FriendIn` → 旧金山 |
| **Sakura Tanaka** | `关系: "前同事"`, `懂吃: 是`, `本地情报: "东京咖啡地图"`, `空闲时间: "晚上6点后"`, `最近联系: "2025年11月"`, `来源: "LinkedIn"` | `FriendIn` → 东京 |
| **朴敏智** | `关系: "语伴"`, `懂吃: 否`, `本地情报: "首尔最好的汗蒸房"`, `空闲时间: "灵活"`, `来源: "小红书"` | `FriendIn` → 首尔 |

#### 图谱构建 — 爬取小红书 + LinkedIn

图谱是**爬虫建出来的**，不是手写的：

```
┌─────────────────────────────────────────────────────────────┐
│                      图 谱 构 建                              │
├──────────────────────┬──────────────────────────────────────┤
│  小红书爬虫            │  LinkedIn爬虫                          │
├──────────────────────┼──────────────────────────────────────┤
│ 搜索:                 │ 扫描:                                 │
│ "SF 步行路线"          │ 用户的一度 + 二度人脉                     │
│ "Paris 隐藏咖啡馆"     │ 筛选: 所在地 = 候选城市                   │
│ "LA 美食 tour"        │ 提取: 公司、职位、活跃度、共同联系人          │
│                       │                                      │
│ ↓                     │ ↓                                    │
│ 提取互动量 > 1000       │ 创建 Friend 节点 + FriendIn 边           │
│ 的高质量帖子            │                                      │
│ ↓                     │                                      │
│ 创建 InsiderTip       │                                      │
│ 节点 → 关联Place       │                                      │
└──────────────────────┴──────────────────────────────────────┘
```

#### 图谱探索查询（Walker 遍历）

图谱建好后，旅行规划就是 **walker 沿着边行走**——不是 SQL/Cypher 查询，而是 walker 在图上的原生遍历：

| 用户的问题 | Walker 如何回答 |
|-----------|----------------|
| "哪个城市有我没见的朋友？" | `friend_finder` walker 从用户 root 出发 → 沿 `FriendIn` 边走到各城市 → 检查 `friend.last_contact > 1年` → 收集结果排序 |
| "哪个城市最适合步行？" | `walkability_ranker` walker 遍历城市节点 → 统计每个城市下 `Place{可步行: true}` 的密度 → 排名 |
| "有哪里可以一天步行穿越三种文化？" | `culture_matcher` walker 读取新加坡记忆（小印度→甘榜格南→牛车水 步行环线）→ 在候选城市中搜索类似的空间聚集模式 |
| "旧金山谁懂吃？" | walker 沿 `FriendIn` 边进入 SF → 遍历朋友节点 → 过滤 `friend.懂吃 == true` |
| "步行距离内最佳日落拍照点？" | walker 从酒店节点出发 → 走 `Within` 边在附近2km范围内 → 收集 `最佳时间=="日落"且可步行==true` 的 Place |

---

## 5. Core Concepts — Data Model

**核心哲学：** 只有 1 种 Node + 1 种 Step。个体性在属性里，不在类型里。边陈述事实，LLM 沿边推理。每个人、每个城市、每个景点都是图里独立的一等公民——不属于任何人的属性。

### 5.1 Node — 唯一的个体

```
node Entry {
    kind: str,     // "person" | "city" | "attraction" | "restaurant"
                   // | "memory" | "plan" | "tip" | "chat" | "event"
    name: str,

    // ===== 以下没有任何字段是必须的 =====
    // 每个个体只带和自己相关的属性，自由发挥：

    // person:    (无 friends 字段！朋友是独立的 Entry 节点，通过 Knows 边关联)
    // city:      landmark, board_pos, match_score
    // attraction: walkable, best_time, crowd_level, fee
    // restaurant: cuisine, price, why_match
    // event:     date, theme, tags
    // memory:    tags[], emotional_anchors[], created_at
    // plan:      arrive, nights, budget
    // tip:       source, engagement
    // chat:      role, timestamp
}
```

> **Jac 自动持久化：** 所有 Entry 挂 per-user `root` 下。零 DB 代码，自动存储，per-user 天然隔离。

```
node Step {
    kind: str,     // "flight" | "hotel" | "rental" | "visit" | "meet"
    status: str,   // "proposed" → "chosen" → "needs_review"
    detail: str,   // "东航 MU589  8/11  ¥4,200"
    price: float,
}
```

> **Step 单独保留：** 它有状态机流转（PROPOSED → CHOSEN → NEEDS_REVIEW），行为跟 Entry 不同。

### 5.2 Edges — 关系就是图，图就是一切

边**只陈述事实**。不替 LLM 做推理。LLM 沿边遍历，自己发现交集。

```
// ===== 空间关系 =====
LocatedAt       Entry(person) → Entry(city)      "谁在哪"
HappeningAt     Entry(event) → Entry(city)       "活动在哪"
Within          Entry → Entry                    层级钻取（city→attraction→subspot）
Nearby          Entry → Entry                    步行关系 (带属性: minutes)

// ===== 交通关系 =====
Route           Entry(city) → Entry(city)        交通方式 (带属性: distance_km, modes: [PLANE|CAR])

// ===== 人与人的关系 =====
Knows           Entry(person) → Entry(person)    人际关系 (带属性: relationship, last_contact)

// ===== 行程关系 =====
Next            Entry(plan) → Entry(plan)        行程链
HasStep         Entry(plan) → Step               Plan 下的每个选择

// ===== 记忆关联 =====
Reference       Entry → Entry(memory)            "这个选择参考了那段记忆"
```

### 5.3 LLM 推理 — 边是路，LLM 走路

**LLM 不做查询。LLM 沿边遍历图网，发现你有交集。**

```
图上事实:
  (李薇)     ──LocatedAt──▶ (上海)
  (李薇)     ──Knows──────▶ (陈一鸣){relation:"大学同学", last:"2025-03"}
  (陈一鸣)    ──LocatedAt──▶ (旧金山)
  (李薇 SF计划) arrive="8/11" nights=5
  (Hackathon) ──HappeningAt──▶ (旧金山), date="8/12-14", tags=["hackathon"]
  (李薇 Tokyo记忆) tags=["hackathon","步行城市"]

LLM 沿边推理:
  "李薇 8/11-16 在旧金山。
   Hackathon 8/12-14 在旧金山。← 时间重叠
   李薇去过 3 次 hackathon。← 兴趣匹配
   陈一鸣在旧金山。← 空间重叠
   两人大学同学，上次联系 2025年3月。← 关系存在
   → 推荐: SF Hackathon 匹配你的参赛经历。顺便问: 陈一鸣在 SF，周末有空，要不要见？"
```

**这是 Judge WOW moment：** 推荐不是写死的 feature。LLM 沿边走过去，发现三个人、两个事件、一段记忆的交叉点。换一个人、换一段记忆、换一个活动——同样的 walker，不同的结果。

### 5.4 数据流：AI Obj → Graph → Render

```
Layer 1: AI Obj (by llm 临时返回，不持久化)
  CitySidebar, MemoryDraft, MatchResult, PlanDraft
  ↓  Walker 逐字段拷进 Node

Layer 2: Graph (Entry + Step + Edge，持久化)
  所有个体+关系挂 root 下，自动存储
  ↓  Walker 遍历收集渲染所需

Layer 3: Render Payload (返回客户端)
  BoardState, SidebarData, ChatStream
```

**关键规则：** `by llm` 永远返回 Obj，walker 拷进 Node。AI Schema ≠ Storage Schema。编译器强制类型——字段不匹配在编译期报错，不在运行时炸。

### 5.5 Status Migration Loop（保留）

"旅行结束" → walker 翻转 `kind: "memory"` → 同一节点变成记忆 → Reference 边的来源。**一个字段翻转，零数据迁移。**

---

## 6. Feature Requirements (Prioritized)

### P0 — Must Ship (runnable, WOW demo, non-negotiable)

| ID | Feature | Description |
|----|---------|-------------|
| **P0.1** | Chatbot → Walker Command | 左侧聊天面板（§2.4）。用户每一条消息触发一个 walker。支持的命令："把我移到SF"→`travel_walker`、"SF加一天"→`reschedule_walker`、"帮我找旧金山同学"→`social_graph_explorer`、"租Mustang"→`booking_agent`。聊天历史存储为对话节点挂在当前 Plan 下。 |
| **P0.2** | 3D World Board + City Cards | World board (Three.js, low-poly dusk palette): 上海 pawn + US/EUROPE zone plates + NY/SF/LA/Paris/Rome landmark pieces。每张城市卡片显示记忆匹配评分（§4b.4 技能2）。Route 边决定交通模式（太平洋→仅飞机，SF↔LA→飞机+汽车）。棋子移动动画。 |
| **P0.3** | 城市订票侧边栏（City Booking Sidebar） | 点击城市卡片 → **先选交通方式**（✈️/🚗/🚄，取决于 Route 边 modes）→ ✈️ 飞机/汽车动画飞到城市 → **进入城市内部**（3D 棋盘居中）。**右侧面板** 5 个可展开分类各 3 个 LLM 选项，每个选项有 **「+ Add to Trip」** 按钮（点击变 ✓ Added，再点取消）。底部 **「✅ Confirm Booking」** 创建 Step 节点。Chat 面板同步展示 LLM 思考过程：Pull 小红书 @VitaWei → Extract tags → Match preferences → Generate options。|
| **P0.4** | Recursive Drill-Down (N levels) | 进入城市 → 景点棋盘 → 子景点棋盘。一个通用 Board 组件 + 一个通用 `enter_place` walker 通吃所有层级。`by llm` 懒加载未访问层级，之后持久化。SF 景点预种子避免 LLM 等待。 |
| **P0.5** | Taste-Driven Recommendations | 进入城市时，推荐 walker 读取记忆图谱，添加个性化景点（SF 最佳寿司店，引用东京记忆）。侧边栏的餐厅推荐同样基于记忆图谱排序（"匹配你的首尔咖啡偏好"）。 |
| **P0.6** | Add to Trip + Step 节点 | 侧边栏或聊天中的每个选择（机票/酒店/餐厅/租车/朋友拜访）→ 创建 `Step` 节点挂在 Plan 下。费用预估实时更新。`[✓ Added]` 状态。可 `[✕ Remove]`。 |
| **P0.7** | TimeWeaving (Schedule Propagation) | Agent 从选择的景点自动编排天数。Plan 节点由 Next 边串联，带 arrive+nights。+1天拖拽触发 `reschedule_walker`：下游日期顺延、过期的交通/酒店 Step 翻转为 NEEDS_REVIEW、提示用户重新选择。 |
| **P0.8** | Plan → Memory Weave | "旅行结束" → walker 翻转 `kind: MEMORY` → 同一节点变成记忆，同样节点成为下次规划的 Reference 来源。一个字段翻转，零数据迁移。 |
| **P0.9** | Under-the-Hood Reveal | 一键展示真实图谱：region → Within → city → Route 边 → Next 链 + HasStep → walkers 在图上的遍历路径。内置图可视化作为"底层"展示的后备方案。 |

### P1 — Add If Time Allows (each independently droppable)

| ID | Feature | Description |
|----|---------|-------------|
| **P1.1** | Memory → Vlog Auto-Generation | 旅行完成后，`by llm` 用已有的3篇日记风格做 few-shot，自动生成新城市的小红书风格 vlog 日记（§4b.2 格式）。Plan → Memory 翻转时触发。 |
| **P1.2** | Typed Relations via Semantic Edges | `by llm` 分类节点关系；embeddings 自动链接相似节点 |
| **P1.3** | Goal-Driven Backward Planning | 用户给目标 → walker 反向规划中间 Plan 节点路径 |
| **P1.4** | Interactive Zoom View | "Under the hood"从静态图升级为可缩放交互 UI |
| **P1.5** | Cinematic Camera | 飞越动画、环境音效、棋盘昼夜切换 |

**Scope guard:** P0 alone is a complete, impressive demo. Every P1 is a bonus that lifts the sale. Do NOT start a P1 item until all P0 items pass `jac check` and run. The 3D board mockup produced during design doubles as the client shell. Hackathon hours go to wiring Jac walkers, not rebuilding UI.

---

## 7. Architecture (High-Level)

### 7.1 统一通信架构：SSE 单通道

所有用户操作（打字 + UI 点击）走同一条路。UI 点击自动翻译为自然语言消息输入聊天框，LLM 统一处理。

```
用户打字 OR UI点击 → 系统自动输入
        │
        ▼
聊天框收到消息 (唯一入口)
        │
        ▼
fetch("/walker/agent_loop", {message: "I choose 旧金山"})
        │  SSE (Server-Sent Events)
        ▼
agent_loop walker:
  ① by llm 理解意图 → 选 walker
  ② spawn walker → 更新 graph
  ③ walker yield SSE frames:
       event: "thinking"  →  chatbot 面板流式显示 🧠
       event: "sidebar"  →  侧边栏数据
       event: "board"    →  棋盘状态
       event: "done"     →  完成
```

**参考实现：** `this_is_jac/guestbook.jac` 的 SSE Generator 模式 + `jac-mcp-playground` 的 agent loop SSE dispatch 模式。

### 7.2 Walker 清单（4 个核心 Walker）

9 个 walker → 合并为 4 个。`graph_weaver` 负责「读图+推荐」，`graph_update` 负责「写图+传播」。

| Walker | 触发 | 做什么 |
|--------|------|--------|
| `agent_loop` | 每条聊天消息 | ①by llm 意图分类 ②spawn graph_weaver 或 graph_update ③yield SSE events（thinking/sidebar/board/done） |
| `graph_weaver` | 所有读图操作 | **LLM 沿边遍历 → 发现交集 → 返回推荐。** 合并了: memory_weaver（提取标签）、destination_matcher（城市评分）、city_sidebar（生成机票/酒店/餐厅/朋友）、social_explorer（发现好友交集）。一个 walker，不同的边，不同的问题。 |
| `graph_update` | 所有写图操作 | **创建/更新节点 → 传播变更。** 合并了: add_to_trip（创建Step）、reschedule（Next链传播+NEEDS_REVIEW）、plan_to_memory（kind翻转）。写完图后自动触发 graph_weaver 刷新推荐。 |
| `enter_place` | "enter {city}" | 沿 Within 边钻取到下一层 → by llm 懒加载未访问的子节点 → yield BoardState。递归自己——世界→城市→景点→子景点，同一个 walker 走 N 层。 |

### 7.3 Server (`server.jac`)

- Node/edge/walker 定义。Entry + Step + 9 种边（§5）
- `agent_loop` 是唯一 pub walker，内部 route 到其他 walker
- 持久化：Entry/Step 挂 per-user `root` 下，自动存储
- `by llm`：DeepSeek（OpenAI-compatible），通过 `jac.toml` 配置
- Mock data：全部由 `by llm` 根据世界知识生成，零外部 API

### 7.4 Client (`app.cl.jac`)

**布局：** 左 Chatbot（思考+对话） + 右 3D 棋盘/侧边栏（§2.4）

**3D 棋盘（Three.js via `.cl.jac`）：**
- 世界棋盘：海洋+圆形棋盘+区域板块+低多边形地标
- 城市间 Bezier 曲线（✈️实线/🚗虚线）+ 棋子移动动画
- 城市内部棋盘：居中放大，景点/餐厅/朋友棋子沿圆环排列
- 通用 Board 组件渲染所有层级，复用 `enter_place` walker

**状态同步：**
- 正常交互：`root spawn walker` → `result.reports[0]` → 赋值 `has` 字段 → React 自动重渲染
- 思考流：`fetch("/walker/agent_loop")` → `ReadableStream` reader → 逐 chunk 更新 chatbot
- UI 点击 → 自动输入聊天消息 → 统一走 agent_loop 通道

**棋盘交互：** 拖拽旋转/平移/缩放，键盘 1-5 选城市，B 返回世界

### 7.5 Auth

`jac signup` / `jac login` — 每个 demo 用户自动获得隔离的 graph。

### 7.6 预种子数据

| 数据 | 策略 |
|------|------|
| 5 城市基本信息（名/坐标/地标/board_pos） | 预种子 — demo 秒开 |
| 李薇 + 3 朋友 Entry | 预种子 |
| 东京/首尔/新加坡 Memory | 预种子（3篇日记的提取结果） |
| 上海→各城市 Route 边 | 预种子 |
| SF↔LA Route 边 | 预种子 |
| SF 景点 + 机票/酒店/餐厅 Mock | 预种子 — 旗舰路径不卡 |
| LA/Paris/Rome 景点 + 侧边栏 | 现场 `by llm` 生成 — 证明不是写死的 |
| 餐厅推荐（why_match 标注） | 现场 `by llm` 按记忆动态生成 |
| 城市评分 + 裁判理由 | 现场 `by llm` — DestinationMatcher 的核心演示 |

---

## 8. Success Criteria

| ID | Criterion | Description |
|----|-----------|-------------|
| **SC1** | Works Live | From a clean login, the full loop (capture → inspect → travel → 3 levels → book → weave → reveal) runs end-to-end in the browser without a crash |
| **SC2** | Jac Showcase | The demo visibly uses OSP graph + `by llm`: memory/plan as one node type, the status flip, recursive walker drill-down, AI-generated attributes & booking options, the ocean rule living in Route edges |
| **SC3** | Persistence | Refreshing the page (same user) shows the same board — proving auto-persistence with no DB code |
| **SC4** | WOW | The plane/car travel animation, the level drill transition, and the plan→memory brass ring weave are all visible on the 3D board during the demo |
| **SC5** | Validation Gate | Before done, the app passes `jac check`, `jac test`, and actually runs (per-project Jac validation gate) |

---

## 9. Risks & Mitigations

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| 3D board eats the 4h clock | High | Three.js primitives only, no external models, ONE generic Board component reused across all levels. Hackathon hours go to Jac, not 3D. Fallback ladder: 3D board → 2D top-down graph → built-in graph visualization |
| 侧边栏 P0.3 内容太多 | High | 机票/酒店/餐厅三个品类共享同一个 mock 生成逻辑。LLM 一次调用返回全部选项（而非每个品类一次调用）。侧边栏 UI 是单列滚动，不搞多 tab 切换。**Fallback:** 侧边栏缩水为纯文本 LLM 建议 +  手动 Add to Trip，砍掉花哨卡片 |
| `by llm` 生成速度影响 demo 节奏 | Medium | SF 城市级别预种子（3 个景点 + 机票酒店）。懒加载只在非关键路径上 demo 一次（如 LA parks）。考虑预生成 2-3 个层级的种子数据 |
| DeepSeek flakiness mid-demo | Medium | 全部 mock data 无外部 API 依赖。可准备一套预生成的静态 mock JSON 做离线 dry-run。`by llm` 返回 Obj，walkers 拷贝进 node — AI schema 变更不会污染存储 |
| Scope creep: P1 before P0 works | Medium | Hard gate: NO P1 until all P0 pass `jac check` → `jac test` → run |
| 聊天→Walker 自然语言解析失败 | Low | 用固定的 trigger phrase 映射（"把我移到{X}"→travel_walker），而非泛用的 NLU。fallback：侧边栏点击操作兜底 |

---

## 10. Out of Scope (Future)

- **Real external API integrations** — 所有数据（机票/酒店/门票/人脉/帖子）均由 `by llm` mock 生成。真实 API 对接留给 hackathon 之后。
- Real calendars / scheduling
- Multi-user shared worlds / collaborative planning
- Mobile native / WASM builds
- Embeddings at scale / vector search
- Fine-grained graph editing (delete/rename/reorder nodes)
- `Timeline` edge 可视化（边已定义但在 demo 中暂不使用，留给未来的时间线 slider 功能）

---

## Change Log

| Date | Author | Change |
|------|--------|--------|
| 2026-07-26 | Walter Chen + AI | Initial PRD from brainstorming session (TimeWeaver: memory/plan on one node, tool calling, P0 scope for ~4h Jac hackathon) |
| 2026-07-26 | Walter Chen + AI | P0 3D journey board: Monopoly-style Northern Hemisphere map (NYC/LA/SF/Paris/Rome); plane/car travel with graph-enforced ocean rule; recursive level drill-down (world → city → attraction) via one generic walker + `by llm` lazy generation; AI generated flight/hotel choosers; zoom demo tied to under-the-hood view; City → generalized to recursive Place with Within + Route edges |
| 2026-07-26 | Walter Chen + AI | Final persona & mechanics: Protagonist = Chinese tourist, home Shanghai; Tokyo memories (walkable, sushi); region choice USA (NY/SF/LA) vs Europe (Paris/Rome); memory match verdicts on city cards; taste-driven recommendations (best sushi per city, citing Tokyo); drive-leg (SF→Paris/Rome) opens rental car chooser; timeweave: trips chained by Next edges with arrive+nights; reschedule walker flips stale bookings to NEEDS_REVIEW and asks user to re-pick; StepKinds: FLIGHT / RENTAL / HOTEL / VISIT |
| 2026-07-26 | Walter Chen + AI | Added detailed user journey (§4b): Li Wei persona with 3 fictional 小红书 vlog diaries (Tokyo 38k-step day, Seoul jjimjilbang ritual, Singapore 3-cultures-1-day); 6 LLM skills (MemoryWeaver, DestinationMatcher, ItineraryBuilder, BookingAgent, RescheduleWeaver, SocialGraphExplorer); unique per-node attributes for people & places; graph construction via 小红书 + LinkedIn crawling; graph exploration queries for trip planning |
| 2026-07-26 | Walter Chen + AI | Updated from 3D mockup feedback: P0.3 changed from sidebar to full booking panel (5 categories: flights/hotels/restaurants/attractions/friends → book & depart → travel animation → enter city); §2.4 added keyboard shortcuts (1-5), pan controls (right/middle drag), and 2-step city entry flow; §7.2 updated with detailed 3D mockup specs (route transport icons, city board isolation with centered origin layout, glow rings for AI picks) |
| 2026-07-26 | Walter Chen + AI | Synced PRD with 3D mockup: entry flow now select transport → animate → enter city → right panel; left panel has Chat + Diary tabs linking to 3 小红书 diary HTML pages (diary-tokyo/seoul/singapore.html) on port 8098; each option has "+ Add to Trip" toggle button; persona changed to 李薇 with 小红书 memory pulling; welcome message shows LLM extraction process; §2.4 updated with transport selection step and left panel description |
| 2026-07-26 | Walter Chen + AI | Added multi-user graph search architecture (§4): primary user = developer/hacker with own diaries (Beijing, Tokyo, 3 Hackathons) at diary-me-*.html; LLM flow: pull my memories → extract preferences → update graph → search graph → find match 李薇 @VitaWei (82%) → load her SF diary (diary-liwei-sf.html) → cross-reference recommendations; booking data now shows 李薇 citations on each option; Diary panel split into 3 sections: my travels, my hackathons, graph match 李薇 |
