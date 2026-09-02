# HmFlow 迁移待办

> 最后更新：2026-09-02
>
> 验收口径：不逐字复制 React/Svelte/DOM API，而是在 HarmonyOS ArkUI 上提供同等业务能力；优先保证平板场景的触控、触控板、鼠标和键盘体验。

## 当前基线

- 对齐上游稳定版：`@xyflow/system 0.0.82`、`@xyflow/react 12.11.6`、`@xyflow/svelte 1.6.6`。
- 本轮起始提交：`a6692c3605516d187ccbaa8cfc82dcf2da8c93e8`（`feat: 补齐平板输入与交互验收`）。
- 自动化测试：251/251 通过，其中 `hm-core` 217、`hm-flow` 33、`entry` 1。
- 工程目标 API/模型版本保持 26；当前实现未依赖 API 26 专属能力，可用临时 API 24 兼容配置完成源码构建验证。
- 已生成 `@xyflow/system 0.0.82` 对照金标，并纳入差异检查。

## 已完成

- 图数据模型、节点/边增删改查、坐标与视口变换、连接查询、标记与基础工具函数。
- 节点拖拽、连接/重连、框选、多选、删除、撤销/重做、复制/粘贴、适配视图。
- Bezier、Straight、Step、SmoothStep 边及标签、标记、动画、交互边。
- Background、Controls、MiniMap、Panel、NodeToolbar、NodeResizer 等基础组件。
- 平板输入基础能力：触摸拖拽/双指缩放、触控板平移/缩放、鼠标滚轮缩放、双击缩放和常用键盘快捷键。
- 44/48vp 交互热区、首次框选清理旧选择、视口输入控制器单元测试。
- `getIncomers`、`getOutgoers`、`isNode`、`isEdge`、`getBezierEdgeCenter` 与 EdgeText 等公共图工具和边标签能力。

## 按顺序实现

### 1. 富交互节点的输入隔离（P0）

- [x] 提供 ArkUI 原生的节点拖拽句柄和交互保护区域，不依赖 DOM 的 `dragHandle`、`nodrag`、`nopan`、`nowheel` CSS 类。
- [x] TextInput、Slider、List、Button 等节点内控件操作时，不触发节点拖拽或画布平移/缩放。
- [x] 输入控件获得焦点时，画布删除、复制、粘贴、撤销等快捷键不抢占输入。
- [x] 增加组件、控制器和回归测试，并提供示例用法。

### 2. 框选完整语义（P0）

- [x] 拖动框选过程中实时更新节点高亮，而不是只在抬手后提交。
- [x] 自动选择连接已选节点的可选边，并正确发出节点、边和 selection change 事件。
- [x] 保持部分相交/完全包含、多选追加和首次移动清理旧选择的既有语义。
- [x] 增加节点与边联合框选测试。

### 3. 平板设备回归（P0）

- [x] 扩充设备脚本：连接/重连、缩放控件、双击缩放、框选、节点拖拽、NodeResizer 和自动平移。
- [x] 恢复 `autoPan + fitView` 的真实复现场景，移除旧的规避步骤。
- [x] 建立平板手动验收矩阵：触屏、触控板、鼠标、键盘及横竖屏切换。
- [ ] 有可用设备时执行脚本并记录机型、系统版本与结果；没有设备时只标记脚本静态验证完成。

### 4. 大图性能（P1）

- [x] 缓存未变化边的路径计算，仅在端点、句柄或边属性变化时重算。
- [x] 减少可见节点派生数据的重复排序和对象分配。
- [x] 增加 500/1000 节点规模基准或可重复的性能场景，记录优化前后结果。

### 5. 高价值公共配置（P1）

- [x] 全局交互开关：`nodesDraggable`、`nodesConnectable`、`elementsSelectable`、`panOnDrag`、`zoomOnPinch`。
- [x] 默认边配置与全局节点原点：`defaultEdgeOptions`、`nodeOrigin`。
- [x] 重连半径与按端点重连控制：`reconnectRadius`、source/target 级 `reconnectable`。
- [x] 组件常用配置：MiniMap 缩放、Controls 方向/fitViewOptions、Background 偏移与间距。
- [x] 为新增公共配置补测试、示例和导出检查。

## 后续增强

- `fitView`、`setCenter`、`zoomTo` 的 `duration`/`ease` 视口动画。
- 异步或可改写删除集合的 `onBeforeDelete`。
- NodeResizer 的 `shouldResize`、自定义控制点和独立 NodeResizeControl。
- 可配置无障碍文案、实时播报、更多错误码与诊断上下文。
- 更细粒度的 MiniMap/Toolbar/ConnectionLine 定制能力。

## 每项完成门槛

1. 对外类型、实现、测试和示例同步更新。
2. `hm-core`、`hm-flow`、`entry` 测试全部通过。
3. ArkTS 源码构建通过；若本机 SDK/API 限制造成例外，记录可复现命令和限制，不把环境问题写成实现完成。
4. 更新本文件的勾选状态和测试数量，不保留已失效的规避说明。
