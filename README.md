# HmFlow

React Flow (xyflow) 到鸿蒙原生 ArkTS 的移植。MVP 范围：核心图渲染 + 平移缩放 + 节点拖拽 + 连线交互。

## 工程结构

| 模块 | 类型 | 说明 |
|---|---|---|
| `hm-core` | HAR | 纯逻辑层，翻译自 `@xyflow/system`：types、坐标变换、边路径（bezier/smoothstep/straight）、图算法、changes 应用、`FlowStore` 状态容器 |
| `hm-flow` | HAR | ArkUI 组件层：图渲染、手势、MiniMap、NodeResizer、Toolbars、Controls |
| `entry` | HAP | demo：普通节点、嵌套子流程及主要交互组件 |

## 快速开始

```ets
import {
  ConnectionMode, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData, FlowStore,
} from 'hm-core';
import { HmFlow } from 'hm-flow';

@Entry
@ComponentV2
struct Index {
  private flowStore: FlowStore = new FlowStore();

  build() {
    HmFlow({
      store: this.flowStore,
      nodes: this.myNodes,   // FlowNode<FlowNodeData>[]
      edges: this.myEdges,   // FlowEdge<FlowEdgeData>[]
      fitViewOnInit: true,
      showMiniMap: true,
    })
  }
}
```

`nodes` / `edges` 是响应式受控参数：宿主替换数组或更新其可观察内容后，
HmFlow 会自动同步到 `FlowStore`，不再只在首次挂载时读取。若采用非受控方式
直接调用 `store.addNodeItems()` / `addEdgeItems()`，应保持传入参数引用稳定，
避免父组件重建时用初始数组覆盖 Store。

自定义节点数据必须显式声明接口（ArkTS 禁 any/unknown）：

```ets
interface MyNodeData extends FlowNodeData {
  label: string;
}
```

## 已实现的交互

- **平移缩放**：画布 `PanGesture` + `PinchGesture`，并支持平板触控板双指平移/捏合、鼠标滚轮缩放和空白画布双击缩放；缩放不动点公式与 d3-zoom 一致
- **节点拖拽**：屏幕位移 ÷ zoom 换算 flow 坐标；拖拽结束通过 `onNodesChange` 回调宿主
- **节点内控件**：`NodeInteractionRegion` 隔离 TextInput、Slider、List、Button 等控件的拖拽、滚轮和画布快捷键；也可声明专用节点拖拽句柄
- **嵌套子流程**：`parentId` 支持任意深度父子坐标；子节点 `position` 相对父节点，渲染、拖拽、边、fitView 与 MiniMap 统一使用绝对坐标
- **连线**：从 handle 拖出连线（蓝色=有效，红色=无效，灰色=未定），松手命中后触发 `onConnect`
- **框选/多选**：`selectMode` 开启后画布拖拽画框；`selectionMode` 支持 Partial/Full；点按节点切换选中；拖动已选中节点整组移动
- **网格吸附**：`snapToGrid` + `snapGrid` 控制节点拖拽位置吸附
- **删除**：`store.deleteSelected()` 删除选中节点及关联边（尊重 `deletable: false`）
- **边交互**：透明加宽触屏热区点选边，`store.deleteSelected()` 可删除选中边（尊重 `selectable: false` / `deletable: false`）
- **边装饰**：`markerStart` / `markerEnd` 支持空心、实心箭头；`label` 显示在路径中点
- **公共默认值**：`defaultEdgeOptions` 为边提供非覆盖式默认值；`nodeOrigin` 统一节点锚点
- **边样式**：`style` / `labelStyle` / `pathOptions` 控制线宽、颜色、标签和路径参数
- **动画边**：`animated: true` 使用 ArkUI 无限虚线流动动画
- **边重连**：选中边后拖动源/目标端点；支持 `reconnectable: false` 和 reconnect 生命周期事件
- **自动平移**：节点拖拽或框选靠近画布边缘时持续 autoPan
- **背景网格**：Canvas 支持 dots / lines / cross，随视口平移缩放
- **边类型**：`default`(bezier) / `simplebezier` / `smoothstep` / `step` / `straight`
- **内置节点类型**：`default` / `input` / `output` / `group`；自定义 `nodeTypes` 可覆盖同名类型
- **节点层级**：支持 `node.zIndex`，选中节点默认提升 1000 层级；后代始终位于父节点之上
- **子流边层级**：连接子节点的边继承端点层级，可显示在父容器之上；同层节点仍覆盖边
- **节点缩放**：八方向 NodeResizer，支持 min/max、等比例和 resize 生命周期事件
- **浮动工具栏**：NodeToolbar / EdgeToolbar 在屏幕空间渲染，不随视口缩放
- **Controls**：缩放、fitView、全局交互锁定控制面板
- **MiniMap**：右下角节点缩略图和主视口框；支持点按定位、拖动平移
- **Overlay**：FlowPanel 渲染屏幕空间内容，ViewportPortal 渲染随视口变换的内容
- **键盘与无障碍**：方向键移动、Shift+方向键快速移动、Delete/Backspace 删除、`+`/`-` 缩放、`0` 适应视图、Escape 取消，以及 Enter/空格选择和读屏标签
- **视口 API**：`getViewport()` / `setCenter()` / `fitBounds()` / `panBy()`
- **实例 API**：节点/边查询更新、交集/边界/连接查询、删除及 `toObject()`

## 自定义节点类型

```ets
@Builder
function myNode(node: InternalNode) {
  // 自定义 UI；记得自行放置 HandleComponent 才能连线
}

// 在 HmFlow 上注册
HmFlow({ nodeTypes: { 'myType': wrapBuilder(myNode) }, ... })
```

`HandleComponent` 支持同一节点上的多个命名 Handle、任意节点相对坐标、
起点/终点能力以及 Handle 级连线校验。`nodeRelativeX/Y` 表示 Handle
中心相对节点左上角的位置；未设置的轴继续按照 `handlePosition` 自动居中。

```ets
HandleComponent({
  store: this.flowStore,
  nodeId: node.id,
  handleId: 'success',
  type: HandleType.Source,
  handlePosition: Position.Right,
  nodeWidth: node.dimensionWidth,
  nodeHeight: node.dimensionHeight,
  nodeRelativeY: 16,
  isConnectableStart: true,
  isConnectableEnd: false,
  isValidConnection: (connection: HandleConnectionLike) =>
    connection.target !== node.id,
})
```

默认支持点按起点 Handle、再点按终点 Handle 完成连线，可通过
`HmFlow({ connectOnClick: false })` 关闭并仅保留拖拽连线。

富交互节点使用 `NodeInteractionRegion` 包住输入区。它是 ArkUI 原生的
`dragHandle` / `nodrag` / `nowheel` 等效能力；`store` 必须与 `HmFlow` 使用同一实例，
`regionId` 在节点内保持唯一。受保护区域内的按键会在控件处理后停止向画布冒泡。

```ets
@Builder
function editorContent() {
  TextInput({ placeholder: '节点名称' })
}

@Builder
function editorNode(node: InternalNode) {
  Column() {
    NodeInteractionRegion({
      store: flowStore,
      nodeId: node.id,
      regionId: 'editor',
      content: wrapBuilder(editorContent),
    })
  }
}
```

如果节点只能从标题栏拖动，将标题栏区域设置为 `DragHandle`；该节点登记任意
DragHandle 后，其余区域默认不能启动节点拖拽。

```ets
NodeInteractionRegion({
  store: flowStore,
  nodeId: node.id,
  regionId: 'header',
  role: NodeInteractionRole.DragHandle,
  blockWheel: false,
  blockShortcuts: false,
  content: wrapBuilder(headerContent),
})
```

## 大图性能

`FlowStore` 缓存边的路径几何和节点 z 顺序。边仅在端点、Handle、类型或
`pathOptions` 变化时重算；选择、标签和样式变化仍生成新的渲染投影，但不会重复执行
Bezier/SmoothStep 路径算法。`onlyRenderVisibleElements` 开启后，视口变化复用 z 顺序，
只做一次有序可见性过滤。

1000 节点/999 边的确定性回归结果：首次派生 999 次路径计算；边集合不变时再次派生
999 次全部命中缓存；只移动中间一个节点时仅 2 条相邻边重算，其余 997 条命中缓存。
500 节点连续三次视口派生只执行 1 次节点排序。可通过
`store.getPerformanceStats()` 读取这些诊断计数。

## 嵌套子流程

子节点通过 `parentId` 引用父节点，`position` 使用父节点左上角为原点。
节点数组不要求父节点排在子节点前面；拖动父节点会携带全部后代。

```ets
const nodes: FlowNode<FlowNodeData>[] = [
  {
    id: 'child',
    parentId: 'group',
    position: { x: 30, y: 50 },
    width: 120,
    height: 40,
    data: childData,
  },
  {
    id: 'group',
    position: { x: 100, y: 200 },
    width: 360,
    height: 160,
    data: groupData,
  },
];
```

设置 `extentType: NodeExtentType.Parent` 可把子节点限制在父节点范围内。
同时设置 `expandParent: true` 后，拖动到父节点边缘之外会扩展父节点；向左或
向上扩展时会同步调整父节点位置及兄弟节点相对坐标，使兄弟节点绝对位置保持不变。

```ets
{
  id: 'child',
  parentId: 'group',
  position: { x: 30, y: 50 },
  width: 120,
  height: 40,
  extentType: NodeExtentType.Parent,
  expandParent: true,
  data: childData,
}
```

`hidden` 与 xyflow 一致按节点独立控制：隐藏父节点不会隐式修改子节点状态；需要隐藏
整棵子树时由宿主同步设置各后代。边自身隐藏或任一端点隐藏时不会渲染。

## 自定义边类型

自定义 builder 接收已解析的 `EdgePathItem`，其中包含路径 `d`、两端坐标、
label 坐标、选中状态、marker 配置以及原始业务数据 `data`。框架仍会为自定义边提供
`interactionWidth` 点按热区及选中逻辑。

```ets
import { FlowPath } from 'hm-flow';

interface MyEdgeData extends FlowEdgeData {
  color: string;
}

@Builder
function myEdge(edge: EdgePathItem) {
  const data = edge.data as MyEdgeData | undefined;
  FlowPath({
    commands: edge.d,
    strokeColor: edge.selected ? '#d81b60' : (data?.color ?? '#7e57c2'),
    pathStrokeWidth: edge.selected ? 4 : 3,
  })
}

HmFlow({
  edgeTypes: { 'myEdge': wrapBuilder(myEdge) },
  // edges 中使用 { id: 'e1', type: 'myEdge', source: 'a', target: 'b' }
  ...
})
```

内置边也支持逐边路径和视觉参数：

```ets
{
  id: 'edge',
  source: 'a',
  target: 'b',
  type: 'smoothstep',
  pathOptions: { offset: 24, borderRadius: 8, stepPosition: 0.4 },
  style: {
    strokeColor: '#7e57c2',
    strokeWidth: 3,
    selectedStrokeColor: '#d81b60',
    selectedStrokeWidth: 4,
  },
  labelStyle: { fontSize: 12, backgroundColor: '#ffffff' },
  zIndex: 10,
}
```

Marker 可使用字符串快捷值，也可配置尺寸、坐标单位和方向。默认
`markerUnits: 'strokeWidth'`、`orient: 'auto-start-reverse'` 与 xyflow 一致：

```ets
HmFlow({
  nodeOrigin: { x: 0.5, y: 0.5 },
  defaultEdgeOptions: {
    animated: true,
    markerEnd: MarkerType.ArrowClosed,
  },
  ...
})

const edge: FlowEdge<FlowEdgeData> = {
  id: 'edge', source: 'a', target: 'b',
  markerStart: 'arrow',
  markerEnd: {
    type: MarkerType.ArrowClosed,
    markerUnits: 'userSpaceOnUse',
    orient: 'auto',
  },
};
```

边上显式设置的 `false`、空字符串或对象会覆盖 `defaultEdgeOptions`。节点自身的
`origin` 优先于全局 `nodeOrigin`；修改 `nodeOrigin` 或 `nodeExtent` 会重新计算已有
节点的绝对坐标。

## MiniMap

在 `HmFlow` 上设置 `showMiniMap: true` 即可启用。也可以单独导入
`MiniMap`，传入同一个 `FlowStore` 自行布局。

```ets
HmFlow({
  store: this.flowStore,
  showMiniMap: true,
  miniMapWidth: 180,
  miniMapHeight: 120,
  miniMapPannable: true,
  miniMapZoomable: true,
})
```

## 架构要点（移植决策）

- **坐标系**：`screen = flow * zoom + t`，由嵌套容器保证变换顺序（外层 offset、内层 scale 中心 (0,0)），不依赖 ArkUI 组件内变换顺序。
- **边渲染**：hm-core 输出与 React SVG 逐字符一致的 path `d`；`FlowPath` 负责补偿 ArkUI `Path.commands()` 使用 px、图坐标使用 vp 的设备密度差异。
- **Handle 查找**：原版用 `document.querySelector`，本版改为 `HandleRegistry` 显式注册（`HandleComponent` 挂载/尺寸变化时上报）。
- **尺寸测量**：`ResizeObserver` → `onAreaChange`；`fitView` 延迟到画布首次测量后执行。
- **状态管理**：`@ObservedV2` + `@Trace` 属性级刷新，拖单个节点不会整表重建；`nodeLookup` 等 Map 结构用 `lookupVersion` 计数手动失效 `@Computed`。

## 交互与背景配置

平板默认启用触控板和鼠标输入。轴事件使用 API 22 已提供的
`AxisType`，不依赖 API 26 专属接口：

```ets
import { PanOnScrollMode } from 'hm-core';

HmFlow({
  panOnTrackpad: true,
  zoomOnTrackpadPinch: true,
  zoomOnScroll: true,
  zoomOnDoubleClick: true,
  zoomOnPinch: true,
  panOnScrollMode: PanOnScrollMode.Free,
  panOnScrollSpeed: 0.5,
  wheelZoomSpeed: 0.002,
  keyboardMoveStep: 5,
  keyboardFastMoveMultiplier: 4,
})
```

```ets
HmFlow({
  fitViewOnInit: false,
  defaultViewport: { x: 20, y: 30, zoom: 1 },
  // 可选受控视口；宿主在 onViewportChange 中替换该对象
  viewport: this.viewport,
  onViewportChange: (viewport: Viewport) => {
    this.viewport = viewport;
  },
  // 限制可见 flow 坐标范围
  translateExtent: { minX: 0, minY: 0, maxX: 1600, maxY: 1200 },
  selectionMode: SelectionMode.Full,
  snapToGrid: true,
  snapGrid: { x: 20, y: 20 },
  // 所有顶层节点都限制在该图坐标范围内
  nodeExtent: { minX: 0, minY: 0, maxX: 1200, maxY: 800 },
  // Loose 允许同类型 Handle 互连；连接命中半径单位为 vp
  connectionMode: ConnectionMode.Loose,
  connectionRadius: 32,
  reconnectRadius: 10,
  nodesDraggable: true,
  nodesConnectable: true,
  elementsSelectable: true,
  panOnDrag: true,
  nodeOrigin: { x: 0, y: 0 },
  defaultEdgeOptions: {
    type: 'smoothstep',
    interactionWidth: 24,
    reconnectable: HandleType.Target,
  },
  // React Flow 默认值也是 false；开启时只挂载视口内节点
  onlyRenderVisibleElements: false,
  elevateNodesOnSelect: true,
  backgroundVariant: BackgroundVariant.Cross,
  backgroundGap: 24,
  backgroundGapX: 24,
  backgroundGapY: 32,
  backgroundOffsetX: 0,
  backgroundOffsetY: 0,
  backgroundFillColor: '#ffffff',
  autoPanOnNodeDrag: true,
  autoPanOnConnect: true,
  autoPanOnSelection: true,
  autoPanSpeed: 15,
  nodeDragThreshold: 1,
  connectionDragThreshold: 1,
  selectNodesOnDrag: true,
  edgesReconnectable: true,
})
```

## 边重连

点按边使其选中后，两端会显示触屏锚点。拖动任一锚点到兼容 Handle
即可替换对应端点。框架的非受控模式会直接更新 Store；受控宿主可以监听：

```ets
HmFlow({
  onReconnect: (oldEdge: FlowEdge<FlowEdgeData>, connection: Connection) => {
    this.edges = reconnectEdge(oldEdge, connection, this.edges);
  },
  onReconnectStart: (edge: FlowEdge<FlowEdgeData>, endpoint: HandleType) => {},
  onReconnectEnd: (
    edge: FlowEdge<FlowEdgeData>,
    endpoint: HandleType,
    successful: boolean,
  ) => {},
})
```

独立工具函数 `reconnectEdge` 默认按新连接重新生成边 ID；Store 内部重连会保留
原 ID，以保持 ArkUI keyed 组件和动画状态稳定。

逐边设置 `reconnectable: HandleType.Source` 或 `HandleType.Target` 可只开放一个端点；
布尔值仍用于同时启用/禁用两端。`reconnectRadius` 控制平板上的端点控制点半径，
实际触摸响应区仍保证至少 48vp。

## 生命周期事件

HmFlow 提供视口、节点拖拽、连线、选择和删除生命周期事件：

```ets
HmFlow({
  onMoveStart: (viewport: Viewport) => {},
  onMove: (viewport: Viewport) => {},
  onMoveEnd: (viewport: Viewport) => {},
  onViewportChange: (viewport: Viewport) => {},
  onPaneClick: (position) => {},
  onNodeClick: (node) => {},
  onEdgeClick: (edge) => {},
  onNodeDragStart: (node, draggedNodes) => {},
  onNodeDrag: (node, draggedNodes) => {},
  onNodeDragStop: (node, draggedNodes) => {},
  onSelectionDragStart: (nodes) => {},
  onSelectionDrag: (nodes) => {},
  onSelectionDragStop: (nodes) => {},
  onConnectStart: (params: OnConnectStartParams) => {},
  onConnectEnd: (connection: Connection | undefined) => {},
  onSelectionChange: (selection: FlowSelection) => {},
  onBeforeDelete: (result: FlowDeleteResult): boolean => result.nodes.length < 10,
  onNodesDelete: (nodes) => {},
  onEdgesDelete: (edges) => {},
  onDelete: (result) => {},
})
```

节点拖拽正常结束或手势取消时，都会提交屏幕上最后可见的位置并触发
`onNodeDragStop` / `onNodesChange`，因此受控宿主不会回跳到拖拽前的位置。

## FlowStore 实例 API

`FlowStore` 可作为 ReactFlowInstance 的原生替代使用：

```ets
const node = store.getNode('node-1');
store.updateNode('node-1', {
  position: { x: 120, y: 80 },
  hidden: false,
});
store.updateEdge('edge-1', {
  label: 'updated',
  animated: true,
});

const bounds = store.getNodesBounds(['node-1', 'node-2']);
const hits = store.getIntersectingNodes(bounds);
const connections = store.getNodeConnections('node-1');
const snapshot = store.toObject();
const deleted = store.deleteElements({ nodeIds: ['node-1'] });
```

还提供 `getNodes/getEdges/getNode/getEdge/getInternalNode`、
`updateNodeData/updateEdgeData`、`getZoom/zoomTo`、
`screenToFlowPosition/flowToScreenPosition` 等接口。

`hm-core` 同时导出 `getIncomers/getOutgoers`、`isNode/isEdge`、
`getBezierEdgeCenter` 等纯函数；`hm-flow` 导出可独立复用的 `EdgeText` 边标签组件。

## FlowPanel 与 ViewportPortal

ArkUI 自带组件占用了 `Panel` 名称，因此 React Flow 的 Panel 对应组件命名为
`FlowPanel`。可以单独使用，也可以通过 HmFlow 的 builder 参数挂载：

```ets
@Builder
function screenOverlay() {
  Text('固定在右上角')
}

@Builder
function flowOverlay() {
  Text('位于图坐标 (100, 80)')
    .position({ x: 100, y: 80 })
}

HmFlow({
  panel: wrapBuilder(screenOverlay),
  panelPosition: PanelPosition.TopRight,
  viewportPortal: wrapBuilder(flowOverlay),
})
```

`FlowPanel` 不随 zoom 缩放；`ViewportPortal` 使用与节点、边相同的
`screen = flow * zoom + translation` 变换。

## 键盘与可访问性

- 聚焦节点或边后，Enter/空格选择；按住多选键时可增量选择或反选
- 方向键按 `keyboardMoveStep` 移动全部选中节点
- `deleteKeyCode` 配置删除键，`multiSelectionKeyCode` 配置多选修饰键；均支持
  ArkUI 数字 keyCode、keyText 字符串或候选数组，传 `undefined` 可关闭
- 默认兼容 Delete/Backspace，以及 HarmonyOS 当前和旧版键码
- `keyboardAccessible: false` 可整体关闭键盘交互
- 自定义节点内的 TextInput/TextArea 聚焦时，将 `keyboardInputActive` 设为 `true`，
  可阻止冒泡事件误删或移动画布元素；失焦时恢复为 `false`
- 节点和边可通过 `ariaLabel` 设置读屏文案，并通过 `focusable: false` 跳过焦点
- Handle、Controls、MiniMap 带有默认可访问性文案

## NodeResizer 与 Toolbars

```ets
@Builder
function nodeTools(node: InternalNode) {
  Text(`节点 ${node.id}`)
}

@Builder
function edgeTools(edge: EdgePathItem) {
  Text(`边 ${edge.id}`)
}

HmFlow({
  showNodeResizer: true,
  nodeResizeMinWidth: 60,
  nodeResizeMinHeight: 30,
  nodeResizeKeepAspectRatio: false,
  nodeToolbar: wrapBuilder(nodeTools),
  edgeToolbar: wrapBuilder(edgeTools),
  showControls: true,
  controlsOrientation: ControlsOrientation.Horizontal,
  controlsFitViewOptions: { padding: { ratio: 0.15 } },
})
```

节点可以通过 `resizable: false` 单独禁用缩放。Resize 完成时会发出
`NodePositionChange` 和 `NodeDimensionChange`；也可以监听
`onNodeResizeStart`、`onNodeResize`、`onNodeResizeEnd`。

缩放事务由 `ResizeController` 管理。带 `extentType: NodeExtentType.Parent` 的子节点
不会缩放到父节点之外；父节点从 top/left 方向缩放时会补偿直接子节点的相对坐标，
使其绝对位置保持不变。多选拖拽同样使用一个公共网格偏移和选区整体 extent，节点间
相对距离不会因逐节点吸附或边界裁剪而变化。

`NodeToolbar` 和 `EdgeToolbar` 也可以单独导入自行布局。默认 Overlay 仅在
恰好选中一个对应元素时显示，工具栏使用屏幕坐标，因此不会随 viewport zoom 缩放。

## 验证

```bash
# 编译
hvigorw assembleApp --no-daemon
# Local Test（在 Windows/macOS DevEco 环境执行）
hvigorw test -p module=hm_core -p coverage=false --no-daemon
hvigorw test -p module=hm_flow -p coverage=false --no-daemon
```

当前 Linux/WSL Previewer 不能执行 Local Test；分层边界、结果路径和诊断说明见
[`tools/test/README.md`](tools/test/README.md)。

真机连接后可以使用项目内的 UV 工具采集截图、布局树和应用日志：

```bash
cd tools/device-test
uv sync
uv run python hmflow_device.py status
uv run python hmflow_device.py deploy
uv run python hmflow_device.py capture --name baseline
```

产物保存在项目根目录的 `.device-test/`；更多点击、拖动命令见
[`tools/device-test/README.md`](tools/device-test/README.md)。

## 暂未实现（扩展位）

- zoom/pan 惯性及 duration 动画

## 许可证

本项目以 [MIT 许可证](LICENSE) 发布，Copyright (c) 2026 fisher。

移植自 [xyflow](https://github.com/xyflow/xyflow)（MIT，Copyright (c) 2019-2025 webkid GmbH），上游许可文本见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
