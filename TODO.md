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
