# HmFlow 迁移待办清单

> 对照 React Flow (xyflow) 原版功能面的差距分析。
> 最后更新：2026-09-02（内置节点与子流跨层渲染补齐后）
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
- 内置节点类型 default / input / output / group（同名自定义 nodeTypes 优先）
- Background 点阵背景、视口裁剪渲染（visibleNodes）
- 边 markerStart / markerEnd（字符串快捷值、Arrow / ArrowClosed、markerUnits / orient）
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
- 顶层 `nodeExtent`、`nodeOrigin`、`defaultEdgeOptions`、`connectionMode`、`connectionRadius` 公开配置
- 父节点递归删除子图（数组顺序无关，`deletable: false` 后代保留并阻断隐式子树删除）
- controlled 数据隔离：Store 不回写宿主节点，选择快照不泄漏内部可变对象
- 父子 z 层级继承（父节点选中提升时，后代仍保持在父节点之上）
- 子流边层级继承（连接后代的边可跨父容器渲染，同层节点覆盖边）
- hidden 等价语义（父子独立；边自身或任一端点隐藏时过滤）
- 真机修正：NodeWrapper 绝对布局、Controls 约束、Path px/vp 密度补偿
- 真机修正：节点/画布手势仲裁、全局 interactive 锁定、精确边路径点选、边重连锚点层级与边路径响应式刷新
- 组件生命周期：动态 Handle 注册迁移、最新 @Event 转发、拖拽结束/取消统一提交最终位置
- 动画边 label / marker 渲染、自定义边 data 刷新、重叠边按 zIndex 与渲染顺序命中
- 真机验证：节点与父子拖拽、框选、连线、边点选/重连、NodeResizer、Controls 锁定
- 键盘操作与 ArkUI 无障碍标签
- hm-core 204 个 Local Test 声明，覆盖原版 JS dist 数值对拍、嵌套坐标、
  controlled 隔离、递归删除、边路径命中和拖拽/缩放几何；当前环境均已通过测试源码编译

---

## 二、子流程补齐（已完成）

### 2.1 父子隐藏与跨层级渲染语义 ✅

- `hidden` 按 xyflow 语义由每个节点独立控制，不隐式级联；边自身或任一端点隐藏即过滤。
- EdgeItemRenderer 与 NodeWrapper 共享 Stack 层级，嵌套端点边继承节点 z，父容器不再遮边。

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
4. **测试缺口**：hm-flow 的 Store 同步、画布手势、节点拖动和 autoPan 已提取为
   Controller 并有本地单测；ArkUI 渲染与原版 playwright e2e 尚需迁移到
   ohosTest + 模拟器。
5. **MiniMap 真机交互**：点击/拖动已通过编译与纯坐标单测，仍需在真机确认其手势是否完全阻断底层画布 PanGesture。
6. **autoPan 真机验证**：reconnect 已完成真机回归；定时器驱动的持续平移仍需长时间拖动测试帧率。
7. **NodeResizer / Toolbar 边界验证**：基础触摸命中与浮层已完成真机回归；仍需覆盖极限 zoom 和系统字体缩放布局。

---

## 六、100% 等价路线图（2026-09-02 审查产出）

> 历史工程基线记录：git 仓库（签名口令隔离）、当时的三模块测试结果和真机部署
> 验证（.device-test/post-git-baseline）。当前宿主 runner 状态见 §7.3。
> 本节按优先级列出与 reactflow 原版（packages/system + packages/react）的剩余差距，
> 完成即达成"组件级 100% 等价"。对拍基准一律取自 `reactflow/packages/*/dist/esm` 黄金值。

### 6.1 默认值对齐（已完成）

| 项 | 现值 | 原版值 | 位置 |
|---|---|---|---|
| connectionRadius | 20 | 20 | HmFlow.ets / FlowStore.ets |
| elevateEdgesOnSelect（公共组件默认值） | false | false | HmFlow.ets |
| resize minWidth/minHeight | 10 | 10 | hm-core utils/resize.ets |
| setCenter 默认 zoom | maxZoom | maxZoom | hm-core FlowStore.ets |

- 同步把 constants.ts 的 16 条 errorMessages 补齐为常量表（现仅内联 3 条）。

### 6.2 高影响功能缺口（每项含单测；真机回归暂缓）

1. **translateExtent（视口边界约束）✅**：`panBy/setTransform/zoom/fitView`
   统一通过 d3-zoom 等价约束，`panBy` 返回是否发生实际位移；autoPan 使用约束后的
   真实位移补偿节点和连线。
2. **内置节点类型 input/output/group ✅**：input 仅 source、output 仅 target、group
   无 label/handle；default 使用 target top + source bottom，并支持节点级位置覆盖。
3. **多选拖动组内几何一致性 ✅**：以首个拖动节点计算统一 snap 偏移，以选区
   整体范围生成逐节点 extent；不可拖动节点和已选父节点的后代不进入 drag roots。
4. **resize 子节点补偿 + extent:parent 约束 ✅**：ResizeController 负责缩放事务、
   受控变更协议和 Store 替换清理；top/left 缩放保持子节点绝对位置，受约束子节点
   同时构成父节点最小缩放范围。
5. **拖拽过程实时受控变更 ✅**：NodeDragController 已对齐原版
   updateNodePositions，逐帧发送 `dragging=true`，结束前发送 `dragging=false`。
6. **autoPanOnConnect ✅**：ConnectionDragController 以屏幕指针为事实源，滚屏后重新
   投影 flow 坐标，并统一清理 connection/reconnect timer。
7. **connectionDragThreshold / nodeDragThreshold ✅**：公开参数直接驱动 ArkUI
   PanGesture distance，并在 Controller 中归一化非负值。
8. **onPaneClick / onNodeClick / onEdgeClick ✅**：Store 先提交选择迁移，再回调
   不可变节点/边快照或画布 flow 坐标。
9. **EdgeMarker 字符串形式 ✅**：`markerEnd: 'arrow'` 快捷写法已规范化到统一类型；
   markerUnits 的 strokeWidth/userSpaceOnUse 缩放和 orient 方向由纯几何函数处理。
10. **isInputDOMNode ArkUI 等价实现 ✅**：`keyboardInputActive` 由输入组件的
    onFocus/onBlur 驱动，统一屏蔽 Delete、方向移动和元素激活键。
11. **selectNodesOnDrag=false 分支 ✅**：拖动未选中节点前清空原选择；默认 true 时
    拖拽起点选中该节点。
12. **onSelectionDragStart/Drag/Stop 回调 ✅**：多节点拖动由 NodeDragController
    发送选择组快照。

### 6.3 API 面补齐（目标：宿主当组件用，不改源码即可定制）

1. **回调/配置 props（部分完成）**：已补 connectionLineType/LineStyle、
   fitViewOptions、defaultViewport、受控 viewport/onViewportChange、translateExtent、
   defaultEdgeOptions、nodeOrigin、deleteKeyCode/multiSelectionKeyCode；剩余
   Background gap [x,y] 元组与 bgColor。
2. **MiniMap 可配**：nodeColor/strokeColor 回调、maskColor、zoomable、位置 prop
   （现写死右下角，对照 HmFlow.ets:257-260）。
3. **Controls/Panel 位置与自定义**：orientation/position prop、多 Panel 并存。
4. **工具函数导出 ✅**：getIncomers/getOutgoers（返回节点对象，非仅 id）、
   isNode/isEdge 运行时判别、getBezierEdgeCenter、EdgeText 组件均已导出。
5. **A11y**：AriaLabelConfig 可配置 + 状态变化 liveBroadcast（对照
   A11yDescriptions），替换硬编码中文标签。

### 6.4 架构对齐（配合"当组件用"的目标）

1. **FlowStore 行为域拆分（进行中）**：已新增 FlowController、
   CanvasGestureController、NodeDragController、ConnectionDragController、
   AutoPanController、ResizeController 和可注入 FrameScheduler；FlowStore 保持门面。
2. **主题常量集中**：#1a73e8×11、24×11、键码 23/62/66 等抽到
   `hm-flow/src/main/ets/theme.ets`，与 constants.ts 对齐命名。
3. **错误回调透出 ✅**：FlowStore.onError 已通过 FlowController 生命周期以 @Event
   暴露到 HmFlow props。

### 6.5 测试补齐（对齐"黄金值对拍 + 分层"策略）

1. hm-core：edgeGeneral（覆盖 47%）/ connections（72%）/ transform parsePaddings
   分支补用例；默认值修正后同步更新断言。
2. 黄金值对拍沉淀：`tools/golden/` 存放 reactflow dist 生成的 JSON 向量 +
   读取用例（审查会话已验证 310 项全过的方案，脚本在 /tmp/compare_arkts.py，
   待整理入库为 `tools/parity-check/`）。
3. ohosTest 真机 UI 用例：把手势仲裁、框选、重连等 parity 场景固化为
   `tools/device-test/parity_*.py`（断言 bounds 与截图 diff，替代人眼看图）。

---

## 七、测试补齐实施记录（2026-09-02）

### 7.1 已完成 ✅

- **黄金值对拍入库**：`tools/parity-check/`（gen_vectors.mjs 从原版 dist 采集
  32 边路径 + 24 坐标变换向量 → golden.json 入库 → gen_golden_test.py 生成
  `hm-core/src/test/GoldenParity.test.ets`，在真实 ArkTS 代码上逐字符断言
  `d` 字符串、1e-9 断言数值）。跟踪新上游版本时重新生成即可。
- **覆盖缺口用例**：新增 EdgeGeneral.test.ets（addEdge 去重/错误 006、
  reconnectEdge 007/自定义 id、getEdgePosition 锚点与 008、isEdgeVisible、
  内部节点几何）+ Connections.test.ets（getClosestHandle 最近/越界/跳过起点/
  同距优先对侧/跳过不可连、getHandle Strict/Loose/绝对坐标、isConnectionValid
  三态、connection map 比对与 diff、getConnectionStatus）+ Transform.test.ets
  追加（per-side padding、clampPosition、重叠面积、areSetsEqual、
  nodeHasDimensions）。edgeGeneral 47%→94%+，connections 72%→88%+。
- **真机 parity 断言脚本**（tools/device-test/parity_*.py，uitest 布局树
  bounds 断言 + 截图留档，全自动）：
  - parity_node_drag.py：拖节点只动该节点 ✅
  - parity_box_selection.py：框选带出选中计数 ✅
  - parity_zoom_controls.py：Controls 缩放与复原 ✅
  - parity_fitview.py：画布平移后 fitView 找回全部节点 ✅
- **默认值对齐（§6.1 提前完成）**：connectionRadius 24→20、
  elevateEdgesOnSelect 公共默认值确认为 false、setCenter 默认 zoom→maxZoom
  （minWidth/minHeight 10 经核实与原版 NodeResizeControl 一致，不改）。
- **历史指标**：单测 94→175（hm-core），当时记录三模块 177 全绿；行覆盖 84.6%→89.5%，
  函数 73.4%→79.0%，分支 61.0%→71.0%（剩余 0% 文件均为纯类型声明）。
- **真机 bug 修复**：`updateNodeMeasured` + `NodeWrapper.onAreaChange` 增加
  0 尺寸防护——ArkUI 对被裁剪出视口的组件上报 0 面积，原实现会把 measured
  清零导致 fitView/MiniMap/边路由丢节点（原版 DOM ResizeObserver 无此问题，
  属平台差异适配），附回归单测。

### 7.2 autoPan 拖拽后 fitView 渲染不更新（代码修复，待真机复验）

- **现象**：把节点向屏幕边缘拖动触发 autoPan 后点「适」，store 视口已更新为
  正确的 fitView 结果，但画布渲染仍停留在拖拽时的旧变换，被拖节点不回屏
  （MiniMap 读 store 正常显示其位置）。
- **已排除**：fitView 计算（日志确认输入输出正确）、节点 hidden、
  measured 损坏（0 尺寸防护后日志无 0x0）、虚拟化（onlyRenderVisibleElements
  = false 时 visibleNodes 恒返回全量）、手势双重平移（画布 pan 对节点起点
  REJECT）。
- **复现**：fresh_start → drag_text('Input', -320, -220, velocity=300) →
  tap '适'。日志证据：.device-test/diag-log3/（fitView 输出视口
  (311.7,220.3,1.035) 可容纳节点，截图渲染仍是拖拽时旧变换）。
- **修复**：FlowStore 新增顶层 `@Trace renderTransform`，每次 viewport 提交时
  原子替换；ViewportComponent、Background、MiniMap、Toolbar、Resizer 等渲染
  消费者统一订阅该投影，避免嵌套字段与 16ms 定时器合帧竞争。
- **测试**：可控 FrameScheduler 已覆盖 autoPan 位移补偿、viewport 生命周期、
  timer 清理，以及 autoPan 后 fitView 的 renderTransform 一致性。
- **待办**：移除 parity_fitview.py 的普通平移规避，恢复原 autoPan 复现步骤后真机复验。

### 7.3 Controller 与契约测试（2026-09-02）

- HmFlow 公共参数、元素、事件桥接和 Store 替换由 FlowController 管理；旧 Store
  在切换和销毁时解绑组件回调。
- GraphView/NodeWrapper 只负责 ArkUI 事件适配，手势状态机和 timer 生命周期可在
  本地 Hypium 测试中确定性驱动。
- 当前共有 hm-core 204、hm-flow 23、entry 1 个 Local Test 声明（合计 228）；
  三模块测试源码均通过 UnitTestArkTS。官方 Local Test 命令应使用
  `-p module=hm_flow`，不能带
  `@default`。当前 HarmonyOS 26.0.0 Linux Previewer 明确报告
  `JsApp::Run ability start failed.Linux is not supported.`；Hvigor 未处理其提前退出，
  因而只打印 `Linux` 后持续等待。这些用例需在 Windows/macOS DevEco 环境执行并以
  `.test/default/intermediates/test/coverage_data/test_result.txt` 为准，不能把仅编译
  通过记录为运行全绿。ArkUI/系统 API/真实手势继续由 ohosTest 与真机 parity 覆盖。

### 7.4 关键公共接口补齐（2026-09-02）

- 视口新增 default/controlled viewport、onViewportChange、fitViewOptions 和
  translateExtent；有限边界小于画布时按 d3-zoom 语义居中。
- 新增节点/边/画布点击协议、selectNodesOnDrag、选择组拖动生命周期和可配置拖拽阈值。
- ConnectionDragController 统一普通连线与 reconnect 的坐标更新、autoPan 和清理；
  connectionLineType/LineStyle、autoPanOnConnect、onError 已从 HmFlow 公开。
