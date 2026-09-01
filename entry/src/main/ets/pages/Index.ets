import {
  Connection, EdgePathItem, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData,
  FlowStore, InternalNode, MarkerType,
} from 'hm-core';
import { BackgroundVariant, FlowPath, HmFlow, LabelNodeData } from 'hm-flow';

@Builder
function highlightEdge(item: EdgePathItem) {
  Stack() {
    FlowPath({
      commands: item.d,
      strokeColor: item.selected ? '#d81b60' : '#7e57c2',
      pathStrokeWidth: item.selected ? 4 : 3,
    })
    Column()
      .width(8)
      .height(8)
      .backgroundColor('#7e57c2')
      .borderRadius(4)
      .position({ x: item.labelX, y: item.labelY })
      .translate({ x: '-50%', y: '-50%' })
      .hitTestBehavior(HitTestMode.None)
  }
  .width('100%')
  .height('100%')
  .hitTestBehavior(HitTestMode.None)
}

@Builder
function demoNodeToolbar(node: InternalNode) {
  Text(`节点 ${node.id}`)
    .fontSize(12)
    .fontColor('#333333')
}

@Builder
function demoEdgeToolbar(edge: EdgePathItem) {
  Text(`边 ${edge.id}`)
    .fontSize(12)
    .fontColor('#333333')
}

function demoNodes(): FlowNode<FlowNodeData>[] {
  const nodes: FlowNode<FlowNodeData>[] = [];
  const specs: Array<[string, number, number, string]> = [
    ['1', 40, 40, 'Input'],
    ['2', 260, 20, 'Router'],
    ['3', 260, 140, 'Scheduler'],
    ['4', 480, 80, 'Worker'],
    ['5', 480, 220, 'Output'],
  ];
  specs.forEach((spec: [string, number, number, string]) => {
    const data: LabelNodeData = { label: spec[3] };
    nodes.push({
      id: spec[0],
      position: { x: spec[1], y: spec[2] },
      data,
      width: 140,
      height: 42,
    });
  });
  // Child positions are relative to the group. Children intentionally come
  // before their parent to exercise order-independent parent resolution.
  nodes.push({
    id: 'sub-a',
    parentId: 'subflow',
    position: { x: 30, y: 60 },
    data: { label: 'Nested A' } as LabelNodeData,
    width: 130,
    height: 42,
  });
  nodes.push({
    id: 'sub-b',
    parentId: 'subflow',
    position: { x: 230, y: 60 },
    data: { label: 'Nested B' } as LabelNodeData,
    width: 130,
    height: 42,
  });
  nodes.push({
    id: 'subflow',
    position: { x: 80, y: 330 },
    data: { label: 'Sub Flow (drag me)' } as LabelNodeData,
    width: 410,
    height: 150,
    connectable: false,
    zIndex: -1,
  });
  return nodes;
}

function demoEdges(): FlowEdge<FlowEdgeData>[] {
  return [
    {
      id: 'e1-2', source: '1', target: '2', label: 'default',
      animated: true,
      markerEnd: { type: MarkerType.ArrowClosed },
    },
    {
      id: 'e1-3', source: '1', target: '3', type: 'smoothstep',
      markerEnd: { type: MarkerType.Arrow },
    },
    {
      id: 'e2-4', source: '2', target: '4', type: 'straight',
      markerEnd: { type: MarkerType.ArrowClosed, color: '#1a73e8' },
    },
    { id: 'e3-4', source: '3', target: '4', type: 'highlight' },
    {
      id: 'e4-5', source: '4', target: '5', type: 'simplebezier',
      label: 'simple',
      markerEnd: { type: MarkerType.ArrowClosed },
    },
    {
      id: 'e3-sub-a', source: '3', target: 'sub-a', type: 'smoothstep',
      markerEnd: { type: MarkerType.ArrowClosed },
    },
    {
      id: 'e-sub-a-b', source: 'sub-a', target: 'sub-b',
      animated: true,
      markerEnd: { type: MarkerType.ArrowClosed },
    },
  ];
}

@Entry
@ComponentV2
struct Index {
  private flowStore: FlowStore = new FlowStore();
  private initialNodes: FlowNode<FlowNodeData>[] = demoNodes();
  private initialEdges: FlowEdge<FlowEdgeData>[] = demoEdges();
  @Local selectMode: boolean = false;
  @Local selectedCount: number = 0;

  private connect(connection: Connection): void {
    // uncontrolled demo: append the new edge straight into the store
    this.flowStore.addEdgeItems([{
      id: `e-${connection.source}-${connection.target}-${this.flowStore.edges.length}`,
      source: connection.source,
      target: connection.target,
      sourceHandle: connection.sourceHandle,
      targetHandle: connection.targetHandle,
    }]);
  }

  private refreshSelectedCount(): void {
    this.selectedCount =
      this.flowStore.selectedNodes.length + this.flowStore.selectedEdges.length;
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      HmFlow({
        store: this.flowStore,
        nodes: this.initialNodes,
        edges: this.initialEdges,
        edgeTypes: { 'highlight': wrapBuilder(highlightEdge) },
        nodeToolbar: wrapBuilder(demoNodeToolbar),
        edgeToolbar: wrapBuilder(demoEdgeToolbar),
        showNodeResizer: true,
        showControls: true,
        fitViewOnInit: true,
        snapToGrid: true,
        snapGrid: { x: 20, y: 20 },
        backgroundVariant: BackgroundVariant.Cross,
        showMiniMap: true,
        miniMapBottom: 56,
        selectMode: this.selectMode,
        onConnect: (connection: Connection) => {
          this.connect(connection);
        },
        onNodesChange: () => {
          this.refreshSelectedCount();
        },
        onEdgesChange: () => {
          this.refreshSelectedCount();
        },
      })
        .width('100%')
        .height('100%')

      // demo-specific selection/delete actions; zoom controls are in <Controls />.
      Row({ space: 8 }) {
        Button(this.selectMode ? `框选中(${this.selectedCount})` : '框选')
          .controlSize(ControlSize.SMALL)
          .backgroundColor(this.selectMode ? '#1a73e8' : '#f0f0f0')
          .fontColor(this.selectMode ? '#ffffff' : '#333333')
          .onClick(() => {
            this.selectMode = !this.selectMode;
          })
        Button('删除')
          .controlSize(ControlSize.SMALL)
          .enabled(this.selectedCount > 0)
          .onClick(() => {
            this.flowStore.deleteSelected();
            this.refreshSelectedCount();
          })
      }
      .padding(12)
    }
    .width('100%')
    .height('100%')
  }
}
