# HmFlow 迁移待办清单

> 对照 React Flow (xyflow) 原版功能面的差距分析。
> 最后更新：2026-09-01（首轮真机交互回归与修复后）
>
> 图例：🟡 骨架已有、缺细节（小改动）｜🔴 完全未做（独立工作）｜⛔ 移动端不适用，明确放弃

---

## 一、已完成（无需再做，留档对照）

- 坐标系与 transform（screen = flow × zoom + t），`screenToFlowPosition`
- bezier / smoothstep / step / straight 边路径（与原版字符串逐字符对拍一致）
- 平移缩放（缩放不动点）、fitView、minZoom/maxZoom clamp
- 节点拖拽（单选 + 多选整组）、坐标型 extent clamp
- 连线交互（ConnectionLine、触屏热区命中、isValidConnection、Strict/Loose 模式）
- 框选 / 点选 / 多选 / 删除（连带关联边，尊重 `deletable: false`）
- `applyNodeChanges` / `applyEdgeChanges` / `addEdge`
- HandleRegistry（替代 document.querySelector）、onAreaChange（替代 ResizeObserver）
- 自定义节点类型（nodeTypes / WrappedBuilder 注册表）
- Background 点阵背景、视口裁剪渲染（visibleNodes）
- 边 markerStart / markerEnd（Arrow / ArrowClosed，颜色与尺寸配置）
- 边 label（路径中点文字）与 interactionWidth 触屏热区
- 边点选 / 取消选择 / 删除（尊重 `selectable: false`、`deletable: false`）
- 自定义边类型（edgeTypes / WrappedBuilder 注册表，接收 EdgePathItem）
- MiniMap（节点缩略图、视口框、点击定位、拖动平移）
- viewport API：`getViewport` / `setCenter` / `fitBounds` / `panBy`
- simplebezier 独立路径算法（与 React Flow 路径字符串对拍）
- selectionMode Partial / Full 与 snapToGrid / snapGrid
- node.zIndex、elevateNodesOnSelect 与可见节点层级排序
- Background dots / lines / cross 三种变体
- animated 虚线流动边（ArkUI 无限动画）
- 节点拖拽 / 框选靠近边缘时 autoPan
- 边 reconnect（选中端点锚点、校验、生命周期事件、reconnectEdge util）
- NodeResizer（八方向、min/max、keepAspectRatio、受控 changes）
- NodeToolbar / EdgeToolbar（屏幕空间浮层，不随 zoom 缩放）
- 完整 Controls（zoom、fitView、交互锁定）
- parentId 任意深度嵌套坐标（顺序无关）、父子拖拽、边锚点、fitView / MiniMap 绝对坐标统一
- extent: parent / expandParent（含向左、向上扩展时保持兄弟节点绝对位置）
- 顶层 `nodeExtent`、`connectionMode`、`connectionRadius` 公开配置
- 父节点递归删除子图（数组顺序无关，`deletable: false` 后代保留并阻断隐式子树删除）
- controlled 数据隔离：Store 不回写宿主节点，选择快照不泄漏内部可变对象
- 父子 z 层级继承（父节点选中提升时，后代仍保持在父节点之上）
- 真机修正：NodeWrapper 绝对布局、Controls 约束、Path px/vp 密度补偿
- 真机修正：节点/画布手势仲裁、全局 interactive 锁定、精确边路径点选、边重连锚点层级与边路径响应式刷新
- 组件生命周期：动态 Handle 注册迁移、最新 @Event 转发、拖拽结束/取消统一提交最终位置
- 动画边 label / marker 渲染、自定义边 data 刷新、重叠边按 zIndex 与渲染顺序命中
- 真机验证：节点与父子拖拽、框选、连线、边点选/重连、NodeResizer、Controls 锁定
- 键盘操作与 ArkUI 无障碍标签
- hm-core 单测 94 例，与原版 JS dist 数值对拍、嵌套坐标、controlled 隔离、递归删除及边路径命中用例全绿

---

## 二、建议下一批做（子流程）

### 2.1 父子隐藏与跨层级渲染语义 🔴

- 隐藏传播仍需单独定义；父节点删除已经实现递归子图处理。
- 父容器背景与子图边的跨层级渲染仍需定义；当前不透明父节点会遮住其内部边路径。

---

## 三、可以缓（🔴 按需启动）

### 3.1 惯性 / 动画 duration 🔴

- d3-transition 的 zoom/pan 插值动画。ArkUI animator 可补，`setViewport(viewport, { duration })` 语义。

---

## 四、移动端不适用（⛔ 明确放弃）

| 原版能力 | 放弃理由 |
|---|---|
| wheel / trackpad 滚动缩放（panOnScroll） | 桌面输入设备 |
| 双击缩放（zoomOnDoubleClick） | 可后续用双击手势单独补，非必需 |
| 右键 / 上下文菜单 | 移动端交互范式不同 |

---

## 五、已知技术债与待验证项

1. **其余手势组合实测**：核心节点/画布/Handle/reconnect 仲裁已在真机修正；仍需覆盖双指缩放过程中叠加节点触摸、系统返回手势等边界组合。
2. **大图性能**：>500 节点时 `visibleNodes` 的 ForEach 需升级 LazyForEach；`edgePaths` @Computed 在拖拽时是 O(边数) 全量重算，可再优化为增量。
3. **controlled 模式完整 demo**：数据隔离、回调更新和拖拽取消回路已有单测/编译验证，但当前 demo 仍以非受控模式为主，缺少宿主数据作为唯一事实源的完整交互样例。
4. **测试缺口**：hm-flow 组件层无自动化 UI 测试；原版 playwright e2e 未迁移（鸿蒙侧可用 ohosTest + 模拟器替代）。
5. **MiniMap 真机交互**：点击/拖动已通过编译与纯坐标单测，仍需在真机确认其手势是否完全阻断底层画布 PanGesture。
6. **autoPan 真机验证**：reconnect 已完成真机回归；定时器驱动的持续平移仍需长时间拖动测试帧率。
7. **NodeResizer / Toolbar 边界验证**：基础触摸命中与浮层已完成真机回归；仍需覆盖极限 zoom 和系统字体缩放布局。

---

## 六、100% 等价路线图（2026-09-02 审查产出）

> 三项工程基线已完成：git 仓库（签名口令隔离）、hm-flow 测试链路修复
> （`hvigorw test` 三模块 96 用例全绿）、真机部署验证（.device-test/post-git-baseline）。
> 本节按优先级列出与 reactflow 原版（packages/system + packages/react）的剩余差距，
> 完成即达成"组件级 100% 等价"。对拍基准一律取自 `reactflow/packages/*/dist/esm` 黄金值。

### 6.1 默认值对齐（半天，等价性 bug）

| 项 | 现值 | 原版值 | 位置 |
|---|---|---|---|
| connectionRadius | 24 | 20 | hm-core FlowStore.ets:164 |
| elevateEdgesOnSelect | false | true | hm-core FlowStore.ets:147 |
| resize minWidth/minHeight | 10 | 0 | hm-core utils/resize.ets:63-66 |
| setCenter 默认 zoom | 当前 zoom | maxZoom | hm-core FlowStore.ets:751 |

- 同步把 constants.ts 的 16 条 errorMessages 补齐为常量表（现仅内联 3 条）。

### 6.2 高影响功能缺口（每项含单测 + 真机回归）

1. **translateExtent（视口边界约束）🔴**：panBy/setTransform 无边界检查
   （对照 XYPanZoom.ts:233-246 setViewportConstrained）。补 `translateExtent`
   参数 + panBy 返回 `boolean`（被约束拒绝时 false），autoPan 依赖该返回值。
2. **内置节点类型 input/output/group 🔴**：DefaultNode.ets 仅 default 单把手双侧；
   对照 react/src/components/Nodes/{InputNode,OutputNode,GroupNode}.tsx。
3. **多选拖动组内几何一致性 🟡**：以首个选中节点计算统一 snap 偏移与整体
   extent 修正（对照 XYDrag.ts:176-190、xydrag/utils.ts:130 calculateSnapOffset），
   现逐节点独立 clamp 会破坏组内相对位置。
4. **resize 子节点补偿 + extent:parent 约束 🔴**：top/left 缩放时补偿子节点
   绝对位置（对照 XYResizer.ts:194-215），父容器缩放子节点不漂移。
5. **拖拽过程实时受控变更 🔴**：对齐原版 updateNodePositions 逐帧
   triggerNodeChanges 语义（现仅 dragStop 提交一次），受控宿主可做拖拽联动。
6. **autoPanOnConnect 🟡**：连线拖至边缘自动滚屏（对照 XYHandle.ts:81-89）。
7. **connectionDragThreshold / nodeDragThreshold 🟡**：现为 PanGesture distance:1
   写死（NodeWrapper.ets:215），补阈值参数区分 tap 与 drag。
8. **onPaneClick / onNodeClick / onEdgeClick 🟡**：per-element 点击回调整体缺失。
9. **EdgeMarker 字符串形式 🟡**：`markerEnd: 'arrow'` 快捷写法 + markerUnits/orient。
10. **isInputDOMNode 🟡**：蓝牙键盘在输入框聚焦时屏蔽 Delete 删除与方向键移动。
11. **selectNodesOnDrag=false 分支 🟡**：拖拽前清空选中（XYDrag.ts:275-280）。
12. **onSelectionDragStart/Stop 回调 🟡**（对照 NodesSelection 语义）。

### 6.3 API 面补齐（目标：宿主当组件用，不改源码即可定制）

1. **回调/配置 props**：defaultEdgeOptions、connectionLineType/LineStyle、
   fitViewOptions（含 padding/nodes）、nodeOrigin、defaultViewport、
   deleteKeyCode/multiSelectionKeyCode 键位配置、Background gap [x,y] 元组与 bgColor。
2. **MiniMap 可配**：nodeColor/strokeColor 回调、maskColor、zoomable、位置 prop
   （现写死右下角，对照 HmFlow.ets:257-260）。
3. **Controls/Panel 位置与自定义**：orientation/position prop、多 Panel 并存。
4. **工具函数导出**：getIncomers/getOutgoers（返回节点对象，非仅 id）、
   isNode/isEdge 类型守卫、getBezierEdgeCenter、EdgeText 组件导出。
5. **A11y**：AriaLabelConfig 可配置 + 状态变化 liveBroadcast（对照
   A11yDescriptions），替换硬编码中文标签。

### 6.4 架构对齐（配合"当组件用"的目标）

1. **FlowStore 拆分（1594 行 → 按原版职责域）**：connection / viewport /
   selection / drag 四个行为域拆为协作类，FlowStore 保持为门面（对外 API 不变，
   宿主无感）。对齐原版 store + XYDrag/XYHandle/XYPanZoom/XYResizer 的分界。
2. **主题常量集中**：#1a73e8×11、24×11、键码 23/62/66 等抽到
   `hm-flow/src/main/ets/theme.ets`，与 constants.ts 对齐命名。
3. **错误回调透出**：FlowStore.onError 以 @Event 暴露到 HmFlow props。

### 6.5 测试补齐（对齐"黄金值对拍 + 分层"策略）

1. hm-core：edgeGeneral（覆盖 47%）/ connections（72%）/ transform parsePaddings
   分支补用例；默认值修正后同步更新断言。
2. 黄金值对拍沉淀：`tools/golden/` 存放 reactflow dist 生成的 JSON 向量 +
   读取用例（审查会话已验证 310 项全过的方案，脚本在 /tmp/compare_arkts.py，
   待整理入库为 `tools/parity-check/`）。
3. ohosTest 真机 UI 用例：把手势仲裁、框选、重连等 parity 场景固化为
   `tools/device-test/parity_*.py`（断言 bounds 与截图 diff，替代人眼看图）。
