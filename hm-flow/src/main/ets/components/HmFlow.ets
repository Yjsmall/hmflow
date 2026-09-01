import {
  EdgePathItem, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData, FlowStore,
  IsValidConnection, InternalNode, OnBeforeDelete, OnConnect, OnConnectEnd,
  OnConnectStart, OnDelete, OnEdgesChange, OnEdgesDelete, OnMove, OnMoveEnd,
  OnMoveStart, OnNodeDrag, OnNodesChange, OnNodesDelete, OnReconnect,
  OnReconnectEnd, OnReconnectStart, OnSelectionChange, OnSelectionEnd,
  ConnectionMode, CoordinateExtent, OnSelectionStart, Position, Rect, SelectionMode, SnapGrid,
} from 'hm-core';
import { GraphView } from './GraphView';
import { MiniMap } from './MiniMap';
import { BackgroundVariant } from './Background';
import { Controls } from './Controls';
import { FlowPanel, PanelPosition } from './Panel';
import { ViewportPortal } from './ViewportPortal';

/**
 * HmFlow: the entry component, counterpart of <ReactFlow />.
 *
 * Minimal usage:
 * ```ets
 * HmFlow({
 *   nodes: this.nodes,
 *   edges: this.edges,
 *   fitViewOnInit: true,
 * })
 * ```
 *
 * The store can be created by the host and passed in to keep full control.
 * Later nodes/edges parameter updates are synchronized into that store.
 */
@ComponentV2
export struct HmFlow {
  /** The flow state container. Pass your own instance to control it. */
  @Param store: FlowStore = new FlowStore();
  /** Controlled nodes. Later parameter updates are synchronized into the store. */
  @Param nodes: FlowNode<FlowNodeData>[] = [];
  /** Controlled edges. Later parameter updates are synchronized into the store. */
  @Param edges: FlowEdge<FlowEdgeData>[] = [];
  /** Custom node type builders, keyed by node.type. */
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};
  /** Custom edge type builders, keyed by edge.type. */
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};
  /** Fit all nodes into view once the canvas is measured. */
  @Param fitViewOnInit: boolean = true;
  @Param minZoom: number = 0.5;
  @Param maxZoom: number = 2;
  /** Box selection mode: canvas drag draws a selection rect instead of panning. */
  @Param selectMode: boolean = false;
  /** Partial selects intersecting nodes; Full requires complete containment. */
  @Param selectionMode: SelectionMode = SelectionMode.Partial;
  @Param snapToGrid: boolean = false;
  @Param snapGrid: SnapGrid = { x: 15, y: 15 };
  @Param nodeExtent: CoordinateExtent | undefined = undefined;
  @Param connectionMode: ConnectionMode = ConnectionMode.Strict;
  @Param connectionRadius: number = 24;
  @Param elevateNodesOnSelect: boolean = true;
  @Param elevateEdgesOnSelect: boolean = false;
  @Param autoPanOnNodeDrag: boolean = true;
  @Param autoPanOnSelection: boolean = true;
  @Param autoPanSpeed: number = 15;
  @Param autoPanDistance: number = 40;
  /** Only mount nodes intersecting the viewport. Defaults to React Flow's false. */
  @Param onlyRenderVisibleElements: boolean = false;
  @Param connectOnClick: boolean = true;
  @Param isValidConnection: IsValidConnection | undefined = undefined;
  @Param onBeforeDelete: OnBeforeDelete | undefined = undefined;
  @Param edgesReconnectable: boolean = true;
  @Param interactive: boolean = true;
  @Param keyboardAccessible: boolean = true;
  @Param keyboardMoveStep: number = 5;
  @Param showNodeResizer: boolean = false;
  @Param nodeResizeMinWidth: number = 40;
  @Param nodeResizeMinHeight: number = 24;
  @Param nodeResizeMaxWidth: number = Number.MAX_VALUE;
  @Param nodeResizeMaxHeight: number = Number.MAX_VALUE;
  @Param nodeResizeKeepAspectRatio: boolean = false;
  @Param nodeToolbar: WrappedBuilder<[InternalNode]> | undefined = undefined;
  @Param edgeToolbar: WrappedBuilder<[EdgePathItem]> | undefined = undefined;
  @Param nodeToolbarPosition: Position = Position.Top;
  @Param nodeToolbarOffset: number = 10;
  /** Dot-grid background. */
  @Param showBackground: boolean = true;
  @Param backgroundVariant: BackgroundVariant = BackgroundVariant.Dots;
  @Param backgroundGap: number = 24;
  @Param backgroundPatternColor: string = '#d4d4d4';
  /** Show a touch-pannable overview map in the bottom-right corner. */
  @Param showMiniMap: boolean = false;
  @Param miniMapWidth: number = 180;
  @Param miniMapHeight: number = 120;
  @Param miniMapBottom: number = 12;
  @Param miniMapPannable: boolean = true;
  @Param showControls: boolean = false;
  @Param controlsBottom: number = 12;
  /** Optional custom content rendered in flow coordinates. */
  @Param viewportPortal: WrappedBuilder<[]> | undefined = undefined;
  /** Optional custom content rendered in screen coordinates. */
  @Param panel: WrappedBuilder<[]> | undefined = undefined;
  @Param panelPosition: PanelPosition = PanelPosition.TopLeft;
  @Param panelPadding: number = 12;

  @Event onNodesChange?: OnNodesChange;
  @Event onEdgesChange?: OnEdgesChange;
  @Event onConnect?: OnConnect;
  @Event onConnectStart?: OnConnectStart;
  @Event onConnectEnd?: OnConnectEnd;
  @Event onReconnect?: OnReconnect;
  @Event onReconnectStart?: OnReconnectStart;
  @Event onReconnectEnd?: OnReconnectEnd;
  @Event onNodeResizeStart?: (nodeId: string, rect: Rect) => void;
  @Event onNodeResize?: (nodeId: string, rect: Rect) => void;
  @Event onNodeResizeEnd?: (nodeId: string, rect: Rect) => void;
  @Event onNodeDragStart?: OnNodeDrag;
  @Event onNodeDrag?: OnNodeDrag;
  @Event onNodeDragStop?: OnNodeDrag;
  @Event onSelectionChange?: OnSelectionChange;
  @Event onSelectionStart?: OnSelectionStart;
  @Event onSelectionEnd?: OnSelectionEnd;
  @Event onNodesDelete?: OnNodesDelete;
  @Event onEdgesDelete?: OnEdgesDelete;
  @Event onDelete?: OnDelete;
  @Event onMoveStart?: OnMoveStart;
  @Event onMove?: OnMove;
  @Event onMoveEnd?: OnMoveEnd;

  private syncStoreOptions(): void {
    this.store.minZoom = this.minZoom;
    this.store.maxZoom = this.maxZoom;
    this.store.fitViewOnInit = this.fitViewOnInit;
    this.store.selectionMode = this.selectionMode;
    this.store.snapToGrid = this.snapToGrid;
    this.store.snapGrid = { x: this.snapGrid.x, y: this.snapGrid.y };
    this.store.nodeExtent = this.nodeExtent;
    this.store.connectionMode = this.connectionMode;
    this.store.connectionRadius = this.connectionRadius;
    this.store.setElevateNodesOnSelect(this.elevateNodesOnSelect);
    this.store.elevateEdgesOnSelect = this.elevateEdgesOnSelect;
    this.store.autoPanOnNodeDrag = this.autoPanOnNodeDrag;
    this.store.autoPanOnSelection = this.autoPanOnSelection;
    this.store.autoPanSpeed = this.autoPanSpeed;
    this.store.autoPanDistance = this.autoPanDistance;
    this.store.onlyRenderVisibleElements = this.onlyRenderVisibleElements;
    this.store.connectOnClick = this.connectOnClick;
    this.store.isValidConnection = this.isValidConnection;
    this.store.onBeforeDelete = this.onBeforeDelete;
    this.store.edgesReconnectable = this.edgesReconnectable;
    this.store.interactive = this.interactive;
    this.store.keyboardAccessible = this.keyboardAccessible;
  }

  @Monitor(
    'minZoom', 'maxZoom', 'fitViewOnInit', 'selectionMode',
    'snapToGrid', 'snapGrid', 'nodeExtent', 'connectionMode', 'connectionRadius',
    'elevateNodesOnSelect', 'elevateEdgesOnSelect',
    'autoPanOnNodeDrag',
    'autoPanOnSelection', 'autoPanSpeed', 'autoPanDistance', 'edgesReconnectable',
    'onlyRenderVisibleElements', 'connectOnClick', 'isValidConnection',
    'onBeforeDelete', 'interactive', 'keyboardAccessible',
  )
  onStoreOptionsChange(): void {
    this.syncStoreOptions();
  }

  private syncStoreCallbacks(): void {
    // @Event is not a reliable @Monitor dependency. Keep dispatchers in the
    // store that resolve the current event property when they are invoked.
    this.store.onNodesChange = (changes) => this.onNodesChange?.(changes);
    this.store.onEdgesChange = (changes) => this.onEdgesChange?.(changes);
    this.store.onConnect = (connection) => this.onConnect?.(connection);
    this.store.onConnectStart = (params) => this.onConnectStart?.(params);
    this.store.onConnectEnd = (connection) => this.onConnectEnd?.(connection);
    this.store.onReconnect = (oldEdge, newConnection) =>
      this.onReconnect?.(oldEdge, newConnection);
    this.store.onReconnectStart = (edge, endpoint) =>
      this.onReconnectStart?.(edge, endpoint);
    this.store.onReconnectEnd = (edge, endpoint, successful) =>
      this.onReconnectEnd?.(edge, endpoint, successful);
    this.store.onNodeResizeStart = (nodeId, rect) =>
      this.onNodeResizeStart?.(nodeId, rect);
    this.store.onNodeResize = (nodeId, rect) => this.onNodeResize?.(nodeId, rect);
    this.store.onNodeResizeEnd = (nodeId, rect) => this.onNodeResizeEnd?.(nodeId, rect);
    this.store.onNodeDragStart = (node, nodes) => this.onNodeDragStart?.(node, nodes);
    this.store.onNodeDrag = (node, nodes) => this.onNodeDrag?.(node, nodes);
    this.store.onNodeDragStop = (node, nodes) => this.onNodeDragStop?.(node, nodes);
    this.store.onSelectionChange = (selection) => this.onSelectionChange?.(selection);
    this.store.onSelectionStart = () => this.onSelectionStart?.();
    this.store.onSelectionEnd = (selection) => this.onSelectionEnd?.(selection);
    this.store.onNodesDelete = (deletedNodes) => this.onNodesDelete?.(deletedNodes);
    this.store.onEdgesDelete = (deletedEdges) => this.onEdgesDelete?.(deletedEdges);
    this.store.onDelete = (result) => this.onDelete?.(result);
    this.store.onMoveStart = (viewport) => this.onMoveStart?.(viewport);
    this.store.onMove = (viewport) => this.onMove?.(viewport);
    this.store.onMoveEnd = (viewport) => this.onMoveEnd?.(viewport);
  }

  private syncStoreElements(): void {
    this.store.setNodes(this.nodes);
    this.store.setEdges(this.edges);
  }

  @Monitor('nodes', 'edges')
  onElementsParamChange(): void {
    this.syncStoreElements();
  }

  @Monitor('store')
  onStoreParamChange(): void {
    this.syncStoreOptions();
    this.syncStoreCallbacks();
    this.syncStoreElements();
  }

  aboutToAppear(): void {
    this.syncStoreOptions();
    this.syncStoreCallbacks();
    this.syncStoreElements();
  }

  build() {
    Stack() {
      GraphView({
        store: this.store,
        nodeTypes: this.nodeTypes,
        edgeTypes: this.edgeTypes,
        selectMode: this.selectMode,
        selectionMode: this.selectionMode,
        keyboardMoveStep: this.keyboardMoveStep,
        showBackground: this.showBackground,
        backgroundVariant: this.backgroundVariant,
        backgroundGap: this.backgroundGap,
        backgroundPatternColor: this.backgroundPatternColor,
        showNodeResizer: this.showNodeResizer,
        nodeResizeMinWidth: this.nodeResizeMinWidth,
        nodeResizeMinHeight: this.nodeResizeMinHeight,
        nodeResizeMaxWidth: this.nodeResizeMaxWidth,
        nodeResizeMaxHeight: this.nodeResizeMaxHeight,
        nodeResizeKeepAspectRatio: this.nodeResizeKeepAspectRatio,
        nodeToolbar: this.nodeToolbar,
        edgeToolbar: this.edgeToolbar,
        nodeToolbarPosition: this.nodeToolbarPosition,
        nodeToolbarOffset: this.nodeToolbarOffset,
      })

      if (this.viewportPortal !== undefined) {
        ViewportPortal({
          store: this.store,
          content: this.viewportPortal,
        })
      }

      if (this.showMiniMap) {
        MiniMap({
          store: this.store,
          miniMapWidth: this.miniMapWidth,
          miniMapHeight: this.miniMapHeight,
          pannable: this.miniMapPannable,
        })
          .position({
            x: Math.max(this.store.width - this.miniMapWidth - 12, 0),
            y: Math.max(this.store.height - this.miniMapHeight - this.miniMapBottom, 0),
          })
      }

      if (this.showControls) {
        Controls({ store: this.store })
          .position({
            x: 12,
            y: Math.max(this.store.height - 158 - this.controlsBottom, 0),
          })
      }

      if (this.panel !== undefined) {
        FlowPanel({
          content: this.panel,
          panelPosition: this.panelPosition,
          panelPadding: this.panelPadding,
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#fafafa')
  }
}
