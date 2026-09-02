import {
  ConnectionMode, CoordinateExtent, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData,
  FlowStore, IsValidConnection, OnBeforeDelete, OnConnect, OnConnectEnd, OnConnectStart,
  OnDelete, OnEdgesChange, OnEdgesDelete, OnMove, OnMoveEnd, OnMoveStart, OnNodeDrag,
  OnNodesChange, OnNodesDelete, OnReconnect, OnReconnectEnd, OnReconnectStart,
  OnSelectionChange, OnSelectionEnd, OnSelectionStart, Rect, SelectionMode, SnapGrid,
} from 'hm-core';

/** Effective public defaults and Store-facing options of the HmFlow component. */
export class FlowControllerOptions {
  minZoom: number = 0.5;
  maxZoom: number = 2;
  fitViewOnInit: boolean = true;
  selectionMode: SelectionMode = SelectionMode.Partial;
  snapToGrid: boolean = false;
  snapGrid: SnapGrid = { x: 15, y: 15 };
  nodeExtent: CoordinateExtent | undefined = undefined;
  connectionMode: ConnectionMode = ConnectionMode.Strict;
  connectionRadius: number = 20;
  elevateNodesOnSelect: boolean = true;
  elevateEdgesOnSelect: boolean = false;
  autoPanOnNodeDrag: boolean = true;
  autoPanOnSelection: boolean = true;
  autoPanSpeed: number = 15;
  autoPanDistance: number = 40;
  onlyRenderVisibleElements: boolean = false;
  connectOnClick: boolean = true;
  isValidConnection: IsValidConnection | undefined = undefined;
  onBeforeDelete: OnBeforeDelete | undefined = undefined;
  edgesReconnectable: boolean = true;
  interactive: boolean = true;
  keyboardAccessible: boolean = true;
}

/** Callback bridge kept separate from options so event replacement stays explicit. */
export class FlowControllerEvents {
  onNodesChange: OnNodesChange | undefined = undefined;
  onEdgesChange: OnEdgesChange | undefined = undefined;
  onConnect: OnConnect | undefined = undefined;
  onConnectStart: OnConnectStart | undefined = undefined;
  onConnectEnd: OnConnectEnd | undefined = undefined;
  onReconnect: OnReconnect | undefined = undefined;
  onReconnectStart: OnReconnectStart | undefined = undefined;
  onReconnectEnd: OnReconnectEnd | undefined = undefined;
  onNodeResizeStart: ((nodeId: string, rect: Rect) => void) | undefined = undefined;
  onNodeResize: ((nodeId: string, rect: Rect) => void) | undefined = undefined;
  onNodeResizeEnd: ((nodeId: string, rect: Rect) => void) | undefined = undefined;
  onNodeDragStart: OnNodeDrag | undefined = undefined;
  onNodeDrag: OnNodeDrag | undefined = undefined;
  onNodeDragStop: OnNodeDrag | undefined = undefined;
  onSelectionChange: OnSelectionChange | undefined = undefined;
  onSelectionStart: OnSelectionStart | undefined = undefined;
  onSelectionEnd: OnSelectionEnd | undefined = undefined;
  onNodesDelete: OnNodesDelete | undefined = undefined;
  onEdgesDelete: OnEdgesDelete | undefined = undefined;
  onDelete: OnDelete | undefined = undefined;
  onMoveStart: OnMoveStart | undefined = undefined;
  onMove: OnMove | undefined = undefined;
  onMoveEnd: OnMoveEnd | undefined = undefined;
}

/**
 * Public-component use case. It owns the binding lifetime between one HmFlow
 * instance and a replaceable FlowStore, without depending on ArkUI runtime.
 */
export class FlowController {
  private store: FlowStore;
  private options: FlowControllerOptions = new FlowControllerOptions();
  private nodes: FlowNode<FlowNodeData>[] = [];
  private edges: FlowEdge<FlowEdgeData>[] = [];
  private events: FlowControllerEvents | undefined = undefined;

  constructor(store: FlowStore = new FlowStore()) {
    this.store = store;
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.clearEvents(this.store);
    this.store = store;
    this.applyOptions();
    this.applyElements();
    this.applyEvents();
  }

  syncOptions(options: FlowControllerOptions): void {
    this.options = options;
    this.applyOptions();
  }

  syncElements(
    nodes: FlowNode<FlowNodeData>[],
    edges: FlowEdge<FlowEdgeData>[],
  ): void {
    this.nodes = nodes;
    this.edges = edges;
    this.applyElements();
  }

  bindEvents(events: FlowControllerEvents): void {
    this.events = events;
    this.applyEvents();
  }

  dispose(): void {
    this.clearEvents(this.store);
    this.events = undefined;
  }

  get currentStore(): FlowStore {
    return this.store;
  }

  private applyOptions(): void {
    const options = this.options;
    this.store.minZoom = options.minZoom;
    this.store.maxZoom = options.maxZoom;
    this.store.fitViewOnInit = options.fitViewOnInit;
    this.store.selectionMode = options.selectionMode;
    this.store.snapToGrid = options.snapToGrid;
    this.store.snapGrid = { x: options.snapGrid.x, y: options.snapGrid.y };
    this.store.nodeExtent = options.nodeExtent;
    this.store.connectionMode = options.connectionMode;
    this.store.connectionRadius = options.connectionRadius;
    this.store.setElevateNodesOnSelect(options.elevateNodesOnSelect);
    this.store.elevateEdgesOnSelect = options.elevateEdgesOnSelect;
    this.store.autoPanOnNodeDrag = options.autoPanOnNodeDrag;
    this.store.autoPanOnSelection = options.autoPanOnSelection;
    this.store.autoPanSpeed = options.autoPanSpeed;
    this.store.autoPanDistance = options.autoPanDistance;
    this.store.onlyRenderVisibleElements = options.onlyRenderVisibleElements;
    this.store.connectOnClick = options.connectOnClick;
    this.store.isValidConnection = options.isValidConnection;
    this.store.onBeforeDelete = options.onBeforeDelete;
    this.store.edgesReconnectable = options.edgesReconnectable;
    this.store.interactive = options.interactive;
    this.store.keyboardAccessible = options.keyboardAccessible;
  }

  private applyElements(): void {
    this.store.setNodes(this.nodes);
    this.store.setEdges(this.edges);
  }

  private applyEvents(): void {
    const events = this.events;
    if (events === undefined) {
      return;
    }
    this.store.onNodesChange = events.onNodesChange;
    this.store.onEdgesChange = events.onEdgesChange;
    this.store.onConnect = events.onConnect;
    this.store.onConnectStart = events.onConnectStart;
    this.store.onConnectEnd = events.onConnectEnd;
    this.store.onReconnect = events.onReconnect;
    this.store.onReconnectStart = events.onReconnectStart;
    this.store.onReconnectEnd = events.onReconnectEnd;
    this.store.onNodeResizeStart = events.onNodeResizeStart;
    this.store.onNodeResize = events.onNodeResize;
    this.store.onNodeResizeEnd = events.onNodeResizeEnd;
    this.store.onNodeDragStart = events.onNodeDragStart;
    this.store.onNodeDrag = events.onNodeDrag;
    this.store.onNodeDragStop = events.onNodeDragStop;
    this.store.onSelectionChange = events.onSelectionChange;
    this.store.onSelectionStart = events.onSelectionStart;
    this.store.onSelectionEnd = events.onSelectionEnd;
    this.store.onNodesDelete = events.onNodesDelete;
    this.store.onEdgesDelete = events.onEdgesDelete;
    this.store.onDelete = events.onDelete;
    this.store.onMoveStart = events.onMoveStart;
    this.store.onMove = events.onMove;
    this.store.onMoveEnd = events.onMoveEnd;
  }

  private clearEvents(store: FlowStore): void {
    store.isValidConnection = undefined;
    store.onBeforeDelete = undefined;
    store.onNodesChange = undefined;
    store.onEdgesChange = undefined;
    store.onConnect = undefined;
    store.onConnectStart = undefined;
    store.onConnectEnd = undefined;
    store.onReconnect = undefined;
    store.onReconnectStart = undefined;
    store.onReconnectEnd = undefined;
    store.onNodeResizeStart = undefined;
    store.onNodeResize = undefined;
    store.onNodeResizeEnd = undefined;
    store.onNodeDragStart = undefined;
    store.onNodeDrag = undefined;
    store.onNodeDragStop = undefined;
    store.onSelectionChange = undefined;
    store.onSelectionStart = undefined;
    store.onSelectionEnd = undefined;
    store.onNodesDelete = undefined;
    store.onEdgesDelete = undefined;
    store.onDelete = undefined;
    store.onMoveStart = undefined;
    store.onMove = undefined;
    store.onMoveEnd = undefined;
  }
}
