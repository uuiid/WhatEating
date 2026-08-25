# 今天吃什么 (WhatEating)

一款帮助你安排每日三餐与茶点的手机 App。记录每一餐吃什么、管理菜品的制作方法，并支持蓝牙分享到另一台手机。

## 功能特性

- **三餐 + 茶点安排**：每天安排早餐、午餐、晚餐，以及上午茶、下午茶，用户填入菜名。
- **列表 / 日历双视图**：以列表或月历形式查看三餐安排，可自由切换。
- **日历拖拽调整**：在日历视图中直接把某个餐次拖拽到其他日期或餐次。
- **智能菜名搜索**：填入菜名时，从历史填写过的菜名中模糊匹配、推荐相似菜名。
- **菜品实体去重**：同名（或近似）菜名复用同一实体，共享同一份制作方法。
- **制作方法页**：每个菜品有独立详情页，制作方法由用户填写并可随时查看/编辑。
- **蓝牙分享**：把某天的三餐计划（含关联菜品的制作方法）分享到另一台手机。

## 技术栈

| 类别 | 选型 | 说明 |
| --- | --- | --- |
| 框架 | Flutter (Dart) | 跨平台移动端 |
| 状态管理 | Riverpod | 响应式、可测试、无上下文依赖 |
| 本地存储 | Drift (SQLite) | 类型安全、关系型数据（菜品 + 餐次） |
| 日历 | table_calendar | 月历渲染与自定义 |
| 拖拽 | Draggable / DragTarget | 日历内拖拽调整 |
| 蓝牙 | flutter_blue_plus（BLE）/ nearby_connections | 手机间分享 |

## 架构设计

采用「分层 + 按功能划分」的轻量架构，数据流单向：UI → 领域层 → 数据层。

```mermaid
flowchart TB
    subgraph Presentation["表现层 presentation/"]
        Pages["pages/ 页面"]
        Widgets["widgets/ 组件"]
        Controllers["controllers/ (Riverpod)"]
    end
    subgraph Domain["领域层 domain/"]
        Entities["entities/ 实体"]
        Repo["repositories/ 仓库接口"]
        Services["services/ 服务接口"]
    end
    subgraph Data["数据层 data/"]
        Local["local/ Drift 数据库"]
        RepoImpl["repositories/ 仓库实现"]
        ShareImpl["services/ 蓝牙分享实现"]
    end

    Pages --> Controllers
    Widgets --> Controllers
    Controllers --> Repo
    Controllers --> Services
    RepoImpl -.-> Repo
    Local -.-> RepoImpl
    ShareImpl -.-> Services
```

### 目录结构

```
lib/
  main.dart                     # 入口
  app/
    app.dart                    # MaterialApp、主题、路由
  core/
    constants/                  # 常量（餐次、配色等）
    utils/                      # 通用工具（菜名相似度等）
  domain/
    entities/                   # Dish、MealEntry、MealType、DailyMealPlan
    repositories/               # 抽象仓库接口（菜品、餐次计划）
    services/                   # 抽象服务接口（蓝牙分享）
  data/
    local/                      # Drift 表、DAO、数据库
    repositories/               # 仓库接口实现
    services/                   # 蓝牙分享实现
  presentation/
    pages/                      # 首页、日历、菜品详情、制作方法、分享
    widgets/                    # 餐次卡片、日历格、拖拽目标等
    controllers/                # Riverpod Provider / Notifier
```

### 领域模型

```mermaid
erDiagram
    DISH ||--o{ MEAL_ENTRY : "被引用"
    DISH {
        string id PK
        string name "原始菜名"
        string normalized_name "归一化菜名(去重)"
        string recipe "制作方法"
        string tags
    }
    MEAL_ENTRY {
        string id PK
        date date "日期"
        enum meal_type "早餐/午餐/晚餐/上午茶/下午茶"
        string dish_id FK "引用 DISH.id"
        string note
    }
```

**核心设计：菜品去重**

- 所有填写过的菜名会按「归一化名称」（小写、去空白）做去重，同名菜指向**同一个 `Dish` 实体**。
- 修改某道菜的制作方法，所有引用它的餐次自动同步。
- `MealEntry` 通过 `dishId` 引用 `Dish`，而非直接存菜名字符串。

**餐次类型（`MealType`）**

| 枚举 | 名称 | 顺序 |
| --- | --- | --- |
| breakfast | 早餐 | 0 |
| lunch | 午餐 | 1 |
| dinner | 晚餐 | 2 |
| morningTea | 上午茶 | 3 |
| afternoonTea | 下午茶 | 4 |

### 智能搜索

填入菜名时，对历史 `Dish` 的归一化名称做相似度打分：

1. 归一化：去空白、转小写。
2. 相似度 = 编辑距离（Levenshtein）相似度 + 前缀/子串匹配加分。
3. 按分数降序返回 Top-N 候选，供用户点选，点选后直接复用已有 `Dish` 实体。

实现见 `lib/core/utils/text_similarity.dart`。

### 蓝牙分享

分享通过抽象接口 `ShareService` 隔离传输细节，蓝牙为首选实现。

```mermaid
sequenceDiagram
    participant A as 手机 A（发送方）
    participant B as 手机 B（接收方）
    A->>B: 蓝牙发现 / 配对
    A->>B: 发送 SharePayload（JSON：dishes + entries + version）
    B->>B: 校验版本、按 normalized_name 合并菜品（保留已有制作方法）
    B->>B: 写入本地三餐计划
    B-->>A: 确认接收
```

- **载荷 `SharePayload`**：包含 `version`、`dishes[]`（含制作方法）、`entries[]`（某天餐次）。
- **合并策略**：接收端按归一化菜名去重合并，不覆盖用户已填写的制作方法（可提示冲突让用户选择）。
- 可选实现：`flutter_blue_plus`（BLE，跨平台）或 `nearby_connections`（Android P2P 更简单）。

### 日历拖拽

- 月历由 `table_calendar` 渲染，每个日期格子是 `DragTarget`，餐次是 `Draggable`。
- 拖拽结束时调用 `MealPlanRepository.moveEntry(entryId, newDate, newType)` 更新日期/餐次。
- 日历与列表视图共享同一份状态（Riverpod），拖拽后两视图实时同步。

## 环境要求

- Flutter 3.47+（Dart 3.13+）
- Android Studio / Android SDK（Android 目标）
- Xcode（iOS 目标，需 macOS）

## 安装与运行

```bash
# 克隆 SDK（如未安装）
git clone --depth 1 -b stable https://github.com/flutter/flutter.git

# 安装依赖
flutter pub get

# 运行
flutter run

# 测试
flutter test
```

## 开发路线图

- [x] 项目骨架与领域模型（README、实体、仓库接口、相似度工具）
- [ ] 本地数据库（Drift）与仓库实现
- [ ] 首页列表视图 + 菜名智能搜索输入
- [ ] 菜品详情 / 制作方法页
- [ ] 日历视图 + 拖拽调整
- [ ] 蓝牙分享（发送 / 接收 / 合并）
