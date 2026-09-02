import {
  ConnectionLineType, DefaultEdgeOptions, defaultDeleteKeyCode,
  defaultMultiSelectionKeyCode, defaultNodeOrigin, EdgePathItem, EdgeStyle,
  FitViewOptions, FlowEdge, FlowEdgeData, FlowKeyCode,
  FlowNode, FlowNodeData, FlowStore,
  IsValidConnection, InternalNode, OnBeforeDelete, OnConnect, OnConnectEnd,
  OnConnectStart, OnDelete, OnEdgeClick, OnEdgesChange, OnEdgesDelete, OnError,
  OnMove, OnMoveEnd, OnMoveStart, OnNodeClick, OnNodeDrag, OnNodesChange,
  OnNodesDelete, OnPaneClick, OnReconnect, OnReconnectEnd, OnReconnectStart,
  OnSelectionChange, OnSelectionDrag, OnSelectionEnd,
  ConnectionMode, CoordinateExtent, OnSelectionStart, Position, Rect, SelectionMode, SnapGrid,
  NodeOrigin, PanOnScrollMode, Viewport, infiniteExtent,
} from 'hm-core';
import { GraphView } from './GraphView';
import { MiniMap } from './MiniMap';
import { BackgroundVariant } from './Background';
import { Controls, ControlsOrientation } from './Controls';
import { FlowPanel, PanelPosition } from './Panel';
import { ViewportPortal } from './ViewportPortal';
import {
  FlowController, FlowControllerEvents, FlowControllerOptions,
} from '../controllers/FlowController';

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
  @Param fitViewOptions: FitViewOptions | undefined = undefined;
  /** Initial viewport when fitViewOnInit is false. */
  @Param defaultViewport: Viewport = { x: 0, y: 0, zoom: 1 };
  /** Optional controlled viewport. Replace this object to synchronize it. */
  @Param viewport: Viewport | undefined = undefined;
  @Param translateExtent: CoordinateExtent = infiniteExtent();
  @Param minZoom: number = 0.5;
  @Param maxZoom: number = 2;
  /** Box selection mode: canvas drag draws a selection rect instead of panning. */
  @Param selectMode: boolean = false;
  /** Partial selects intersecting nodes; Full requires complete containment. */
  @Param selectionMode: SelectionMode = SelectionMode.Partial;
  @Param snapToGrid: boolean = false;
  @Param snapGrid: SnapGrid = { x: 15, y: 15 };
  @Param nodeExtent: CoordinateExtent | undefined = undefined;
  @Param nodeOrigin: NodeOrigin = defaultNodeOrigin();
  @Param defaultEdgeOptions: DefaultEdgeOptions | undefined = undefined;
  @Param connectionMode: ConnectionMode = ConnectionMode.Strict;
  @Param connectionRadius: number = 20;
  @Param reconnectRadius: number = 10;
  @Param elevateNodesOnSelect: boolean = true;
  @Param elevateEdgesOnSelect: boolean = false;
  @Param autoPanOnNodeDrag: boolean = true;
  @Param autoPanOnConnect: boolean = true;
  @Param autoPanOnSelection: boolean = true;
  @Param autoPanSpeed: number = 15;
  @Param autoPanDistance: number = 40;
  /** Only mount nodes intersecting the viewport. Defaults to React Flow's false. */
  @Param onlyRenderVisibleElements: boolean = false;
  @Param connectOnClick: boolean = true;
  @Param selectNodesOnDrag: boolean = true;
  @Param nodeDragThreshold: number = 1;
  @Param connectionDragThreshold: number = 1;
  @Param connectionLineType: ConnectionLineType = ConnectionLineType.Bezier;
  @Param connectionLineStyle: EdgeStyle | undefined = undefined;
  @Param isValidConnection: IsValidConnection | undefined = undefined;
  @Param onBeforeDelete: OnBeforeDelete | undefined = undefined;
  @Param edgesReconnectable: boolean = true;
  @Param interactive: boolean = true;
  @Param keyboardAccessible: boolean = true;
  @Param nodesDraggable: boolean = true;
  @Param nodesConnectable: boolean = true;
  @Param elementsSelectable: boolean = true;
  @Param panOnDrag: boolean = true;
  @Param keyboardMoveStep: number = 5;
  @Param keyboardFastMoveMultiplier: number = 4;
  @Param deleteKeyCode: FlowKeyCode | undefined = defaultDeleteKeyCode();
  @Param multiSelectionKeyCode: FlowKeyCode | undefined = defaultMultiSelectionKeyCode();
  /** Set while a custom node editor has focus to suppress graph shortcuts. */
  @Param keyboardInputActive: boolean = false;
  @Param panOnTrackpad: boolean = true;
  @Param zoomOnScroll: boolean = true;
  @Param zoomOnTrackpadPinch: boolean = true;
  @Param panOnScrollMode: PanOnScrollMode = PanOnScrollMode.Free;
  @Param panOnScrollSpeed: number = 0.5;
  @Param wheelZoomSpeed: number = 0.002;
  @Param zoomOnDoubleClick: boolean = true;
  @Param zoomOnPinch: boolean = true;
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
  @Param backgroundGapX: number | undefined = undefined;
  @Param backgroundGapY: number | undefined = undefined;
  @Param backgroundOffsetX: number = 0;
  @Param backgroundOffsetY: number = 0;
  @Param backgroundFillColor: string = 'transparent';
  @Param backgroundPatternColor: string = '#d4d4d4';
  /** Show a touch-pannable overview map in the bottom-right corner. */
  @Param showMiniMap: boolean = false;
  @Param miniMapWidth: number = 180;
  @Param miniMapHeight: number = 120;
  @Param miniMapBottom: number = 12;
  @Param miniMapPannable: boolean = true;
  @Param miniMapZoomable: boolean = false;
  @Param showControls: boolean = false;
  @Param controlsBottom: number = 12;
  @Param controlsOrientation: ControlsOrientation = ControlsOrientation.Vertical;
  @Param controlsFitViewOptions: FitViewOptions | undefined = undefined;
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
  @Event onNodeClick?: OnNodeClick;
  @Event onEdgeClick?: OnEdgeClick;
  @Event onPaneClick?: OnPaneClick;
  @Event onSelectionDragStart?: OnSelectionDrag;
  @Event onSelectionDrag?: OnSelectionDrag;
  @Event onSelectionDragStop?: OnSelectionDrag;
  @Event onSelectionChange?: OnSelectionChange;
  @Event onSelectionStart?: OnSelectionStart;
  @Event onSelectionEnd?: OnSelectionEnd;
  @Event onNodesDelete?: OnNodesDelete;
  @Event onEdgesDelete?: OnEdgesDelete;
  @Event onDelete?: OnDelete;
  @Event onMoveStart?: OnMoveStart;
  @Event onMove?: OnMove;
  @Event onMoveEnd?: OnMoveEnd;
  @Event onViewportChange?: OnMove;
  @Event onError?: OnError;

  private controller: FlowController = new FlowController();

  private controllerOptions(): FlowControllerOptions {
    const options = new FlowControllerOptions();
    options.minZoom = this.minZoom;
    options.maxZoom = this.maxZoom;
    options.fitViewOnInit = this.fitViewOnInit;
    options.fitViewOptions = this.fitViewOptions;
    options.defaultViewport = {
      x: this.defaultViewport.x,
      y: this.defaultViewport.y,
      zoom: this.defaultViewport.zoom,
    };
    options.viewport = this.viewport;
    options.translateExtent = {
      minX: this.translateExtent.minX,
      minY: this.translateExtent.minY,
      maxX: this.translateExtent.maxX,
      maxY: this.translateExtent.maxY,
    };
    options.selectionMode = this.selectionMode;
    options.snapToGrid = this.snapToGrid;
    options.snapGrid = { x: this.snapGrid.x, y: this.snapGrid.y };
    options.nodeExtent = this.nodeExtent;
    options.nodeOrigin = { x: this.nodeOrigin.x, y: this.nodeOrigin.y };
    options.defaultEdgeOptions = this.defaultEdgeOptions;
    options.connectionMode = this.connectionMode;
    options.connectionRadius = this.connectionRadius;
    options.reconnectRadius = this.reconnectRadius;
    options.elevateNodesOnSelect = this.elevateNodesOnSelect;
    options.elevateEdgesOnSelect = this.elevateEdgesOnSelect;
    options.autoPanOnNodeDrag = this.autoPanOnNodeDrag;
    options.autoPanOnConnect = this.autoPanOnConnect;
    options.autoPanOnSelection = this.autoPanOnSelection;
    options.autoPanSpeed = this.autoPanSpeed;
    options.autoPanDistance = this.autoPanDistance;
    options.onlyRenderVisibleElements = this.onlyRenderVisibleElements;
    options.connectOnClick = this.connectOnClick;
    options.selectNodesOnDrag = this.selectNodesOnDrag;
    options.nodeDragThreshold = this.nodeDragThreshold;
    options.connectionDragThreshold = this.connectionDragThreshold;
    options.connectionLineType = this.connectionLineType;
    options.connectionLineStyle = this.connectionLineStyle;
    options.isValidConnection = this.isValidConnection;
    options.onBeforeDelete = this.onBeforeDelete;
    options.edgesReconnectable = this.edgesReconnectable;
    options.interactive = this.interactive;
    options.keyboardAccessible = this.keyboardAccessible;
    options.keyboardInputActive = this.keyboardInputActive;
    options.nodesDraggable = this.nodesDraggable;
    options.nodesConnectable = this.nodesConnectable;
    options.elementsSelectable = this.elementsSelectable;
    options.panOnDrag = this.panOnDrag;
    return options;
  }

  private syncStoreOptions(): void {
    this.controller.syncOptions(this.controllerOptions());
  }

  @Monitor(
    'minZoom', 'maxZoom', 'fitViewOnInit', 'fitViewOptions',
    'defaultViewport', 'viewport', 'translateExtent', 'selectionMode',
    'snapToGrid', 'snapGrid', 'nodeExtent', 'nodeOrigin', 'defaultEdgeOptions',
    'connectionMode', 'connectionRadius', 'reconnectRadius',
    'elevateNodesOnSelect', 'elevateEdgesOnSelect',
    'autoPanOnNodeDrag', 'autoPanOnConnect',
    'autoPanOnSelection', 'autoPanSpeed', 'autoPanDistance', 'edgesReconnectable',
    'onlyRenderVisibleElements', 'connectOnClick', 'selectNodesOnDrag',
    'nodeDragThreshold', 'connectionDragThreshold', 'connectionLineType',
    'connectionLineStyle', 'isValidConnection',
    'onBeforeDelete', 'interactive', 'keyboardAccessible', 'nodesDraggable',
    'keyboardInputActive', 'nodesConnectable', 'elementsSelectable', 'panOnDrag',
  )
  onStoreOptionsChange(): void {
    this.syncStoreOptions();
  }

  private syncStoreCallbacks(): void {
    // @Event is not a reliable @Monitor dependency. Keep dispatchers in the
    // store that resolve the current event property when they are invoked.
    const events = new FlowControllerEvents();
    events.onNodesChange = (changes) => this.onNodesChange?.(changes);
    events.onEdgesChange = (changes) => this.onEdgesChange?.(changes);
    events.onConnect = (connection) => this.onConnect?.(connection);
    events.onConnectStart = (params) => this.onConnectStart?.(params);
    events.onConnectEnd = (connection) => this.onConnectEnd?.(connection);
    events.onReconnect = (oldEdge, newConnection) =>
      this.onReconnect?.(oldEdge, newConnection);
    events.onReconnectStart = (edge, endpoint) =>
      this.onReconnectStart?.(edge, endpoint);
    events.onReconnectEnd = (edge, endpoint, successful) =>
      this.onReconnectEnd?.(edge, endpoint, successful);
    events.onNodeResizeStart = (nodeId, rect) =>
      this.onNodeResizeStart?.(nodeId, rect);
    events.onNodeResize = (nodeId, rect) => this.onNodeResize?.(nodeId, rect);
    events.onNodeResizeEnd = (nodeId, rect) => this.onNodeResizeEnd?.(nodeId, rect);
    events.onNodeDragStart = (node, nodes) => this.onNodeDragStart?.(node, nodes);
    events.onNodeDrag = (node, nodes) => this.onNodeDrag?.(node, nodes);
    events.onNodeDragStop = (node, nodes) => this.onNodeDragStop?.(node, nodes);
    events.onNodeClick = (node) => this.onNodeClick?.(node);
    events.onEdgeClick = (edge) => this.onEdgeClick?.(edge);
    events.onPaneClick = (position) => this.onPaneClick?.(position);
    events.onSelectionDragStart = (nodes) => this.onSelectionDragStart?.(nodes);
    events.onSelectionDrag = (nodes) => this.onSelectionDrag?.(nodes);
    events.onSelectionDragStop = (nodes) => this.onSelectionDragStop?.(nodes);
    events.onSelectionChange = (selection) => this.onSelectionChange?.(selection);
    events.onSelectionStart = () => this.onSelectionStart?.();
    events.onSelectionEnd = (selection) => this.onSelectionEnd?.(selection);
    events.onNodesDelete = (deletedNodes) => this.onNodesDelete?.(deletedNodes);
    events.onEdgesDelete = (deletedEdges) => this.onEdgesDelete?.(deletedEdges);
    events.onDelete = (result) => this.onDelete?.(result);
    events.onMoveStart = (viewport) => this.onMoveStart?.(viewport);
    events.onMove = (viewport) => this.onMove?.(viewport);
    events.onMoveEnd = (viewport) => this.onMoveEnd?.(viewport);
    events.onViewportChange = (viewport) => this.onViewportChange?.(viewport);
    events.onError = (id, message) => this.onError?.(id, message);
    this.controller.bindEvents(events);
  }

  private syncStoreElements(): void {
    this.controller.syncElements(this.nodes, this.edges);
  }

  @Monitor('nodes', 'edges')
  onElementsParamChange(): void {
    this.syncStoreElements();
  }

  @Monitor('store')
  onStoreParamChange(): void {
    this.controller.setStore(this.store);
    this.syncStoreOptions();
    this.syncStoreCallbacks();
    this.syncStoreElements();
  }

  aboutToAppear(): void {
    this.controller.setStore(this.store);
    this.syncStoreOptions();
    this.syncStoreCallbacks();
    this.syncStoreElements();
  }

  aboutToDisappear(): void {
    this.controller.dispose();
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
        keyboardFastMoveMultiplier: this.keyboardFastMoveMultiplier,
        deleteKeyCode: this.deleteKeyCode,
        multiSelectionKeyCode: this.multiSelectionKeyCode,
        panOnTrackpad: this.panOnTrackpad,
        zoomOnScroll: this.zoomOnScroll,
        zoomOnTrackpadPinch: this.zoomOnTrackpadPinch,
        panOnScrollMode: this.panOnScrollMode,
        panOnScrollSpeed: this.panOnScrollSpeed,
        wheelZoomSpeed: this.wheelZoomSpeed,
        zoomOnDoubleClick: this.zoomOnDoubleClick,
        zoomOnPinch: this.zoomOnPinch,
        showBackground: this.showBackground,
        backgroundVariant: this.backgroundVariant,
        backgroundGap: this.backgroundGap,
        backgroundGapX: this.backgroundGapX,
        backgroundGapY: this.backgroundGapY,
        backgroundOffsetX: this.backgroundOffsetX,
        backgroundOffsetY: this.backgroundOffsetY,
        backgroundFillColor: this.backgroundFillColor,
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
          zoomable: this.miniMapZoomable,
        })
          .position({
            x: Math.max(this.store.width - this.miniMapWidth - 12, 0),
            y: Math.max(this.store.height - this.miniMapHeight - this.miniMapBottom, 0),
          })
      }

      if (this.showControls) {
        Controls({
          store: this.store,
          orientation: this.controlsOrientation,
          fitViewOptions: this.controlsFitViewOptions,
        })
          .position({
            x: 12,
            y: Math.max(
              this.store.height -
                (this.controlsOrientation === ControlsOrientation.Horizontal ? 44 : 182) -
                this.controlsBottom,
              0,
            ),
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
