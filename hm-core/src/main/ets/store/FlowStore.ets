/**
 * FlowStore replicates the semantics of @xyflow/react's zustand store
 * (packages/react/src/store/index.ts) with ArkUI V2 state management.
 *
 * Design notes:
 * - @ObservedV2 class; @Trace gives property-level refresh so dragging one
 *   node only re-renders that node and the edges attached to it.
 * - nodeLookup / edgeLookup / connectionLookup are plain Maps (not @Trace,
 *   V2 cannot observe Map mutations) — lookupVersion is bumped manually to
 *   invalidate @Computed derivations.
 * - The store is NOT generic: generic params on @ObservedV2 classes are
 *   restricted. Elements use FlowNode<FlowNodeData>; type safety lives at
 *   the hm-flow component entry (compile-time only).
 */

import {
  Connection, ConnectionLookup, ConnectionMode, CoordinateExtent, defaultNodeOrigin,
  FitViewOptions,
  HandleConnection, OnConnect, Position, Rect, SelectionMode, SelectionRect,
  NodeOrigin, SnapGrid, Transform, Viewport, XYPosition, infiniteExtent,
} from '../types/general';
import {
  FitBoundsOptions, OnMove, OnMoveEnd, OnMoveStart, SetCenterOptions,
} from '../types/panzoom';
import {
  ConnectionLineType, DefaultEdgeOptions, EdgePathItem, EdgeStyle, FlowEdge, FlowEdgeData,
  OnReconnect, OnReconnectEnd, OnReconnectStart,
} from '../types/edge';
import {
  FlowNode, FlowNodeData, InternalNode, NodeDragSnapshot, NodeLookup,
} from '../types/node';
import {
  Handle, HandleBounds, HandleConnectionLike, HandleType, IsValidConnection,
  OnConnectStartParams,
} from '../types/handle';
import {
  NodeChange, NodeChangeType, NodeDimensionChange, NodePositionChange,
  NodeRemoveChange, NodeReplaceChange, NodeSelectionChange, OnEdgesChange, OnNodesChange,
  EdgeChange, EdgeChangeType, EdgeRemoveChange, EdgeReplaceChange, EdgeSelectionChange,
} from '../types/changes';
import {
  FlowDeleteResult, FlowSelection, OnBeforeDelete, OnConnectEnd, OnConnectStart,
  OnDelete, OnEdgeClick, OnEdgesDelete, OnNodeClick, OnNodeDrag, OnNodesDelete,
  OnPaneClick, OnSelectionChange, OnSelectionDrag, OnSelectionEnd, OnSelectionStart,
} from '../types/events';
import {
  DeleteElementsOptions, FlowEdgeUpdate, FlowNodeUpdate, FlowSnapshot,
} from '../types/instance';
import {
  clamp, constrainViewport, getRectsOverlappingArea, getViewportForBounds, internalNodeToRect,
  pointToRendererPoint, rendererPointToPoint, snapPosition,
} from '../utils/transform';
import {
  calculateNodePosition, calcFitViewport, ExpandParentResult, expandParentForNode,
  getInternalNodesBounds, getNodesInside, updateAbsolutePositions,
} from '../utils/graph';
import {
  calculateMultiDragSnapOffset, getDragSnapshotBounds, getMultiDragNodeExtent,
} from '../utils/drag';
import { getEdgePosition } from '../utils/edges/positions';
import { getBezierPath } from '../utils/edges/bezier';
import { getSimpleBezierPath } from '../utils/edges/simplebezier';
import { getSmoothStepPath } from '../utils/edges/smoothstep';
import { getStraightPath } from '../utils/edges/straight';
import {
  applyDefaultEdgeOptions, EdgePathResult, getElevatedEdgeZIndex,
  normalizeEdgeMarker, reconnectEdge,
} from '../utils/edges/edgeGeneral';
import { getClosestHandle, getHandle, isConnectionValid } from '../utils/connections';
import {
  applyEdgeChanges, copyEdge, copyNode, updateConnectionLookup,
} from '../utils/store';
import { HandleRegistry } from './HandleRegistry';
import {
  NodeInteractionBounds, NodeInteractionRegistry,
} from './NodeInteractionRegistry';

/** Viewport transform as an observable class (interface fields cannot be @Trace). */
@ObservedV2
export class ViewportState {
  @Trace x: number = 0;
  @Trace y: number = 0;
  @Trace zoom: number = 1;

  get transform(): Transform {
    return { x: this.x, y: this.y, zoom: this.zoom };
  }
}

/** State of an ongoing connection drag (replaces xyhandle's closure state). */
@ObservedV2
export class ConnectionState {
  @Trace inProgress: boolean = false;
  @Trace isValid?: boolean;
  fromNodeId: string = '';
  fromHandleId?: string;
  fromType: HandleType = HandleType.Source;
  fromPosition: Position = Position.Right;
  /** Anchor point of the start handle, absolute flow coordinates. */
  @Trace fromX: number = 0;
  @Trace fromY: number = 0;
  /** Current pointer position, absolute flow coordinates. */
  @Trace toX: number = 0;
  @Trace toY: number = 0;
  /** Handle currently hovered (absolute coordinates), undefined when free. */
  toHandle?: Handle;
  /** Present when the drag is replacing one endpoint of an existing edge. */
  reconnectEdgeId?: string;
  reconnectEndpoint?: HandleType;
  /** Per-handle validator captured from the handle where the gesture started. */
  fromIsValidConnection?: IsValidConnection;

  reset(): void {
    this.inProgress = false;
    this.isValid = undefined;
    this.fromNodeId = '';
    this.fromHandleId = undefined;
    this.toHandle = undefined;
    this.reconnectEdgeId = undefined;
    this.reconnectEndpoint = undefined;
    this.fromIsValidConnection = undefined;
  }
}

class EdgePathCacheEntry {
  key: string;
  path: EdgePathResult;

  constructor(key: string, path: EdgePathResult) {
    this.key = key;
    this.path = path;
  }
}

export interface FlowPerformanceStats {
  edgePathCacheHits: number;
  edgePathCacheMisses: number;
  nodeSorts: number;
}

@ObservedV2
export class FlowStore {
  /** Nodes for ForEach rendering; elements are @ObservedV2 InternalNodes. */
  @Trace nodeList: InternalNode[] = [];
  /** Lookup by id. NOT @Trace — invalidate via lookupVersion. */
  nodeLookup: NodeLookup = new Map<string, InternalNode>();

  @Trace edges: FlowEdge<FlowEdgeData>[] = [];
  @Trace edgeRevision: number = 0;
  edgeLookup: Map<string, FlowEdge<FlowEdgeData>> = new Map<string, FlowEdge<FlowEdgeData>>();
  connectionLookup: ConnectionLookup = new Map<string, Map<string, HandleConnection>>();

  @Trace viewport: ViewportState = new ViewportState();
  /** Atomically replaced projection consumed by ArkUI render components. */
  @Trace renderTransform: Transform = { x: 0, y: 0, zoom: 1 };
  @Trace connection: ConnectionState = new ConnectionState();

  /** Canvas size in vp, written by GraphView's onAreaChange. */
  @Trace width: number = 0;
  @Trace height: number = 0;
  /** Canvas origin in the application window coordinate system. */
  canvasGlobalX: number = 0;
  canvasGlobalY: number = 0;

  /** Manual invalidation counter for Map-based state. */
  @Trace lookupVersion: number = 0;

  /** Screen-space rect of an in-progress box selection (undefined = none). */
  @Trace userSelectionRect?: SelectionRect;

  minZoom: number = 0.5;
  maxZoom: number = 2;
  nodeExtent?: CoordinateExtent;
  nodeOrigin: NodeOrigin = defaultNodeOrigin();
  defaultEdgeOptions: DefaultEdgeOptions | undefined = undefined;
  translateExtent: CoordinateExtent = infiniteExtent();
  selectionMode: SelectionMode = SelectionMode.Partial;
  snapToGrid: boolean = false;
  snapGrid: SnapGrid = { x: 15, y: 15 };
  elevateNodesOnSelect: boolean = true;
  @Trace elevateEdgesOnSelect: boolean = true;
  autoPanOnNodeDrag: boolean = true;
  autoPanOnConnect: boolean = true;
  autoPanOnSelection: boolean = true;
  autoPanSpeed: number = 15;
  autoPanDistance: number = 40;
  /**
   * When false (React Flow's default), every non-hidden node stays mounted.
   * When true, nodes outside the viewport are not rendered.
   */
  @Trace onlyRenderVisibleElements: boolean = false;
  @Trace edgesReconnectable: boolean = true;
  @Trace interactive: boolean = true;
  @Trace keyboardAccessible: boolean = true;
  @Trace keyboardInputActive: boolean = false;
  @Trace multiSelectionActive: boolean = false;
  @Trace nodesDraggable: boolean = true;
  @Trace nodesConnectable: boolean = true;
  @Trace elementsSelectable: boolean = true;
  @Trace panOnDrag: boolean = true;
  connectionMode: ConnectionMode = ConnectionMode.Strict;
  /** Allow tap-source then tap-target connection creation. */
  connectOnClick: boolean = true;
  selectNodesOnDrag: boolean = true;
  nodeDragThreshold: number = 1;
  connectionDragThreshold: number = 1;
  connectionLineType: ConnectionLineType = ConnectionLineType.Bezier;
  connectionLineStyle: EdgeStyle | undefined = undefined;
  /** Hit radius for connection targets in flow units; React Flow default is 20. */
  connectionRadius: number = 20;
  reconnectRadius: number = 10;
  /** Run fitView once the canvas has been measured for the first time. */
  fitViewOnInit: boolean = false;
  fitViewOptions: FitViewOptions | undefined = undefined;
  private fitViewDone: boolean = false;
  private viewportChangeInProgress: boolean = false;
  private nodeOrderRevision: number = 0;
  private sortedNodeOrderRevision: number = -1;
  private sortedNodeCache: InternalNode[] = [];
  private edgePathCache: Map<string, EdgePathCacheEntry> =
    new Map<string, EdgePathCacheEntry>();
  private edgeRenderRevisions: Map<string, number> = new Map<string, number>();
  private edgePathCacheHits: number = 0;
  private edgePathCacheMisses: number = 0;
  private nodeSorts: number = 0;

  readonly handleRegistry: HandleRegistry = new HandleRegistry();
  readonly nodeInteractionRegistry: NodeInteractionRegistry = new NodeInteractionRegistry();

  // ---- host callbacks (assigned by the HmFlow component) ----
  onNodesChange?: OnNodesChange;
  onEdgesChange?: OnEdgesChange;
  onConnect?: OnConnect;
  onConnectStart?: OnConnectStart;
  onConnectEnd?: OnConnectEnd;
  onReconnect?: OnReconnect;
  onReconnectStart?: OnReconnectStart;
  onReconnectEnd?: OnReconnectEnd;
  onNodeResizeStart?: (nodeId: string, rect: Rect) => void;
  onNodeResize?: (nodeId: string, rect: Rect) => void;
  onNodeResizeEnd?: (nodeId: string, rect: Rect) => void;
  onNodeDragStart?: OnNodeDrag;
  onNodeDrag?: OnNodeDrag;
  onNodeDragStop?: OnNodeDrag;
  onNodeClick?: OnNodeClick;
  onEdgeClick?: OnEdgeClick;
  onPaneClick?: OnPaneClick;
  onSelectionDragStart?: OnSelectionDrag;
  onSelectionDrag?: OnSelectionDrag;
  onSelectionDragStop?: OnSelectionDrag;
  onSelectionChange?: OnSelectionChange;
  onSelectionStart?: OnSelectionStart;
  onSelectionEnd?: OnSelectionEnd;
  onBeforeDelete?: OnBeforeDelete;
  onNodesDelete?: OnNodesDelete;
  onEdgesDelete?: OnEdgesDelete;
  onDelete?: OnDelete;
  onMoveStart?: OnMoveStart;
  onMove?: OnMove;
  onMoveEnd?: OnMoveEnd;
  onViewportChange?: OnMove;
  onError?: (id: string, message: string) => void;
  isValidConnection?: IsValidConnection;

  // ================= nodes / edges data =================

  /**
   * Replaces the node set (controlled mode entry point).
   * Existing InternalNodes are reused by id so measured sizes and
   * handle bounds survive re-renders.
   */
  setNodes(userNodes: FlowNode<FlowNodeData>[]): void {
    const nextLookup: NodeLookup = new Map<string, InternalNode>();
    const nextList: InternalNode[] = [];

    userNodes.forEach((userNode: FlowNode<FlowNodeData>) => {
      let internal = this.nodeLookup.get(userNode.id);
      if (internal === undefined) {
        internal = new InternalNode(userNode);
      } else {
        internal.syncFromUser(userNode);
      }
      nextLookup.set(userNode.id, internal);
      nextList.push(internal);
    });

    // drop registry entries of removed nodes
    this.nodeLookup.forEach((_node: InternalNode, id: string) => {
      if (!nextLookup.has(id)) {
        this.handleRegistry.removeAllOfNode(id);
        this.nodeInteractionRegistry.removeAllOfNode(id);
      }
    });

    this.nodeLookup = nextLookup;
    this.nodeList = nextList;
    this.nodeOrderRevision++;
    updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);
    this.updateNodeHierarchyZ();
    this.lookupVersion++;
  }

  private baseNodeZ(node: InternalNode): number {
    return node.zIndex + (this.elevateNodesOnSelect && node.selected ? 1000 : 0);
  }

  private resolveNodeZ(
    node: InternalNode,
    resolved: Set<string>,
    resolving: Set<string>,
  ): boolean {
    if (resolved.has(node.id)) {
      return true;
    }
    if (resolving.has(node.id)) {
      return false;
    }

    resolving.add(node.id);
    const parent = node.parentId === undefined ? undefined : this.nodeLookup.get(node.parentId);
    const parentResolved = parent !== undefined && parent.id !== node.id
      ? this.resolveNodeZ(parent, resolved, resolving)
      : false;
    const baseZ = this.baseNodeZ(node);
    const nextZ = parent !== undefined && parentResolved
      ? Math.max(baseZ, parent.z + 1)
      : baseZ;
    if (node.z !== nextZ) {
      node.z = nextZ;
    }

    resolving.delete(node.id);
    resolved.add(node.id);
    return parent === undefined || parentResolved;
  }

  /** Keeps every descendant above its parent, including elevated parents. */
  private updateNodeHierarchyZ(): void {
    let orderChanged = false;
    const resolved = new Set<string>();
    const resolving = new Set<string>();
    this.nodeLookup.forEach((node: InternalNode) => {
      const previousZ = node.z;
      this.resolveNodeZ(node, resolved, resolving);
      if (node.z !== previousZ) {
        orderChanged = true;
      }
    });
    if (orderChanged) {
      this.nodeOrderRevision++;
    }
  }

  setElevateNodesOnSelect(enabled: boolean): void {
    if (this.elevateNodesOnSelect === enabled) {
      return;
    }
    this.elevateNodesOnSelect = enabled;
    this.updateNodeHierarchyZ();
  }

  setEdges(edges: FlowEdge<FlowEdgeData>[]): void {
    const resolvedEdges = edges.map((edge: FlowEdge<FlowEdgeData>) =>
      this.applyDefaultEdgeOptions(edge));
    const nextRenderRevisions = new Map<string, number>();
    const activeIds = new Set<string>();
    resolvedEdges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      activeIds.add(edge.id);
      const previousEdge = this.edgeLookup.get(edge.id);
      const previousRevision = this.edgeRenderRevisions.get(edge.id) ?? 0;
      nextRenderRevisions.set(
        edge.id,
        previousEdge === edge ? previousRevision : previousRevision + 1,
      );
    });
    const stalePathIds: string[] = [];
    this.edgePathCache.forEach((_entry: EdgePathCacheEntry, id: string) => {
      if (!activeIds.has(id)) {
        stalePathIds.push(id);
      }
    });
    stalePathIds.forEach((id: string) => this.edgePathCache.delete(id));
    this.edgeRenderRevisions = nextRenderRevisions;
    this.edges = resolvedEdges;
    this.edgeRevision++;
    updateConnectionLookup(this.connectionLookup, this.edgeLookup, resolvedEdges);
  }

  private applyDefaultEdgeOptions(edge: FlowEdge<FlowEdgeData>): FlowEdge<FlowEdgeData> {
    const defaults = this.defaultEdgeOptions;
    if (defaults === undefined) {
      return edge;
    }
    const needsDefaults =
      (edge.type === undefined && defaults.type !== undefined) ||
      (edge.animated === undefined && defaults.animated !== undefined) ||
      (edge.hidden === undefined && defaults.hidden !== undefined) ||
      (edge.deletable === undefined && defaults.deletable !== undefined) ||
      (edge.selectable === undefined && defaults.selectable !== undefined) ||
      (edge.reconnectable === undefined && defaults.reconnectable !== undefined) ||
      (edge.label === undefined && defaults.label !== undefined) ||
      (edge.labelStyle === undefined && defaults.labelStyle !== undefined) ||
      (edge.style === undefined && defaults.style !== undefined) ||
      (edge.pathOptions === undefined && defaults.pathOptions !== undefined) ||
      (edge.data === undefined && defaults.data !== undefined) ||
      (edge.markerStart === undefined && defaults.markerStart !== undefined) ||
      (edge.markerEnd === undefined && defaults.markerEnd !== undefined) ||
      (edge.zIndex === undefined && defaults.zIndex !== undefined) ||
      (edge.interactionWidth === undefined && defaults.interactionWidth !== undefined) ||
      (edge.ariaLabel === undefined && defaults.ariaLabel !== undefined) ||
      (edge.focusable === undefined && defaults.focusable !== undefined);
    if (!needsDefaults) {
      return edge;
    }
    const resolved = copyEdge(edge);
    resolved.type = edge.type ?? defaults.type;
    resolved.animated = edge.animated ?? defaults.animated;
    resolved.hidden = edge.hidden ?? defaults.hidden;
    resolved.deletable = edge.deletable ?? defaults.deletable;
    resolved.selectable = edge.selectable ?? defaults.selectable;
    resolved.reconnectable = edge.reconnectable ?? defaults.reconnectable;
    resolved.label = edge.label ?? defaults.label;
    resolved.labelStyle = edge.labelStyle ?? defaults.labelStyle;
    resolved.style = edge.style ?? defaults.style;
    resolved.pathOptions = edge.pathOptions ?? defaults.pathOptions;
    resolved.data = edge.data ?? defaults.data;
    resolved.markerStart = edge.markerStart ?? defaults.markerStart;
    resolved.markerEnd = edge.markerEnd ?? defaults.markerEnd;
    resolved.zIndex = edge.zIndex ?? defaults.zIndex;
    resolved.interactionWidth = edge.interactionWidth ?? defaults.interactionWidth;
    resolved.ariaLabel = edge.ariaLabel ?? defaults.ariaLabel;
    resolved.focusable = edge.focusable ?? defaults.focusable;
    return resolved;
  }

  setNodeOrigin(origin: NodeOrigin): void {
    if (this.nodeOrigin.x === origin.x && this.nodeOrigin.y === origin.y) {
      return;
    }
    this.nodeOrigin = { x: origin.x, y: origin.y };
    updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);
    this.lookupVersion++;
  }

  setNodeExtent(extent: CoordinateExtent | undefined): void {
    const same = this.nodeExtent === undefined && extent === undefined ||
      this.nodeExtent !== undefined && extent !== undefined &&
      this.nodeExtent.minX === extent.minX && this.nodeExtent.minY === extent.minY &&
      this.nodeExtent.maxX === extent.maxX && this.nodeExtent.maxY === extent.maxY;
    if (same) {
      return;
    }
    this.nodeExtent = extent === undefined ? undefined : {
      minX: extent.minX,
      minY: extent.minY,
      maxX: extent.maxX,
      maxY: extent.maxY,
    };
    updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);
    this.lookupVersion++;
  }

  setDefaultEdgeOptions(options: DefaultEdgeOptions | undefined): void {
    this.defaultEdgeOptions = options;
    this.edgeRevision++;
  }

  private resolveEdgeOptions(edge: FlowEdge<FlowEdgeData>): FlowEdge<FlowEdgeData> {
    return applyDefaultEdgeOptions(edge, this.defaultEdgeOptions);
  }

  addNodeItems(items: FlowNode<FlowNodeData>[]): void {
    this.setNodes(this.getNodes().concat(items));
  }

  addEdgeItems(items: FlowEdge<FlowEdgeData>[]): void {
    this.setEdges(this.edges.concat(items));
  }

  private nodeSnapshot(node: InternalNode): FlowNode<FlowNodeData> {
    const snapshot = copyNode(node.userNode);
    snapshot.position = { x: node.position.x, y: node.position.y };
    snapshot.hidden = node.hidden;
    snapshot.selected = node.selected;
    snapshot.dragging = node.dragging;
    snapshot.width = node.width;
    snapshot.height = node.height;
    snapshot.measured = {
      width: node.measured.width,
      height: node.measured.height,
    };
    return snapshot;
  }

  getNodes(): FlowNode<FlowNodeData>[] {
    const nodes: FlowNode<FlowNodeData>[] = [];
    this.nodeList.forEach((node: InternalNode) => nodes.push(this.nodeSnapshot(node)));
    return nodes;
  }

  getNode(id: string): FlowNode<FlowNodeData> | undefined {
    const node = this.nodeLookup.get(id);
    return node === undefined ? undefined : this.nodeSnapshot(node);
  }

  getInternalNode(id: string): InternalNode | undefined {
    return this.nodeLookup.get(id);
  }

  getEdges(): FlowEdge<FlowEdgeData>[] {
    return this.edges.map((edge: FlowEdge<FlowEdgeData>) => copyEdge(edge));
  }

  getEdge(id: string): FlowEdge<FlowEdgeData> | undefined {
    const edge = this.edgeLookup.get(id);
    return edge === undefined ? undefined : copyEdge(edge);
  }

  toObject(): FlowSnapshot {
    return {
      nodes: this.getNodes(),
      edges: this.getEdges(),
      viewport: this.getViewport(),
    };
  }

  updateNode(id: string, update: FlowNodeUpdate): boolean {
    const current = this.nodeLookup.get(id);
    if (current === undefined) {
      return false;
    }
    const node = this.nodeSnapshot(current);
    if (update.position !== undefined) node.position = update.position;
    if (update.data !== undefined) node.data = update.data;
    if (update.type !== undefined) node.type = update.type;
    if (update.sourcePosition !== undefined) node.sourcePosition = update.sourcePosition;
    if (update.targetPosition !== undefined) node.targetPosition = update.targetPosition;
    if (update.hidden !== undefined) node.hidden = update.hidden;
    if (update.selected !== undefined) node.selected = update.selected;
    if (update.dragging !== undefined) node.dragging = update.dragging;
    if (update.draggable !== undefined) node.draggable = update.draggable;
    if (update.selectable !== undefined) node.selectable = update.selectable;
    if (update.connectable !== undefined) node.connectable = update.connectable;
    if (update.resizable !== undefined) node.resizable = update.resizable;
    if (update.deletable !== undefined) node.deletable = update.deletable;
    if (update.width !== undefined) node.width = update.width;
    if (update.height !== undefined) node.height = update.height;
    if (update.clearParent) {
      node.parentId = undefined;
    } else if (update.parentId !== undefined) {
      node.parentId = update.parentId;
    }
    if (update.zIndex !== undefined) node.zIndex = update.zIndex;
    if (update.extentType !== undefined) node.extentType = update.extentType;
    if (update.extent !== undefined) node.extent = update.extent;
    if (update.expandParent !== undefined) node.expandParent = update.expandParent;
    if (update.origin !== undefined) node.origin = update.origin;
    if (update.handles !== undefined) node.handles = update.handles;
    if (update.measured !== undefined) node.measured = update.measured;
    if (update.ariaLabel !== undefined) node.ariaLabel = update.ariaLabel;
    if (update.focusable !== undefined) node.focusable = update.focusable;

    const nodes = this.getNodes();
    const index = nodes.findIndex((item: FlowNode<FlowNodeData>) => item.id === id);
    if (index >= 0) {
      nodes[index] = node;
      this.setNodes(nodes);
      const change: NodeReplaceChange<FlowNodeData> = {
        id,
        type: NodeChangeType.Replace,
        item: node,
      };
      this.onNodesChange?.([change]);
      return true;
    }
    return false;
  }

  updateNodeData(id: string, data: FlowNodeData): boolean {
    const update: FlowNodeUpdate = { data };
    return this.updateNode(id, update);
  }

  updateEdge(id: string, update: FlowEdgeUpdate): boolean {
    const current = this.edgeLookup.get(id);
    if (current === undefined) {
      return false;
    }
    const edge = copyEdge(current);
    if (update.type !== undefined) edge.type = update.type;
    if (update.source !== undefined) edge.source = update.source;
    if (update.target !== undefined) edge.target = update.target;
    if (update.clearSourceHandle) {
      edge.sourceHandle = undefined;
    } else if (update.sourceHandle !== undefined) {
      edge.sourceHandle = update.sourceHandle;
    }
    if (update.clearTargetHandle) {
      edge.targetHandle = undefined;
    } else if (update.targetHandle !== undefined) {
      edge.targetHandle = update.targetHandle;
    }
    if (update.animated !== undefined) edge.animated = update.animated;
    if (update.hidden !== undefined) edge.hidden = update.hidden;
    if (update.deletable !== undefined) edge.deletable = update.deletable;
    if (update.selectable !== undefined) edge.selectable = update.selectable;
    if (update.reconnectable !== undefined) edge.reconnectable = update.reconnectable;
    if (update.label !== undefined) edge.label = update.label;
    if (update.data !== undefined) edge.data = update.data;
    if (update.selected !== undefined) edge.selected = update.selected;
    if (update.markerStart !== undefined) edge.markerStart = update.markerStart;
    if (update.markerEnd !== undefined) edge.markerEnd = update.markerEnd;
    if (update.style !== undefined) edge.style = update.style;
    if (update.labelStyle !== undefined) edge.labelStyle = update.labelStyle;
    if (update.pathOptions !== undefined) edge.pathOptions = update.pathOptions;
    if (update.zIndex !== undefined) edge.zIndex = update.zIndex;
    if (update.interactionWidth !== undefined) edge.interactionWidth = update.interactionWidth;
    if (update.ariaLabel !== undefined) edge.ariaLabel = update.ariaLabel;
    if (update.focusable !== undefined) edge.focusable = update.focusable;

    const edges = this.getEdges();
    const index = edges.findIndex((item: FlowEdge<FlowEdgeData>) => item.id === id);
    if (index >= 0) {
      edges[index] = edge;
      this.setEdges(edges);
      const change: EdgeReplaceChange<FlowEdgeData> = {
        id,
        type: EdgeChangeType.Replace,
        item: edge,
      };
      this.onEdgesChange?.([change]);
      return true;
    }
    return false;
  }

  updateEdgeData(id: string, data: FlowEdgeData): boolean {
    const update: FlowEdgeUpdate = { data };
    return this.updateEdge(id, update);
  }

  /**
   * Applies node changes to the internal nodes (uncontrolled path) and
   * forwards them to the host's onNodesChange (controlled path).
   */
  applyNodeChangesToStore(changes: NodeChange<FlowNodeData>[]): void {
    let selectionChanged = false;
    changes.forEach((change: NodeChange<FlowNodeData>) => {
      const node = this.nodeLookup.get((change as NodeDimensionChange).id);
      if (node === undefined) {
        return;
      }

      switch (change.type) {
        case NodeChangeType.Position: {
          const positionChange = change as NodePositionChange;
          if (positionChange.position !== undefined) {
            this.updateNodePosition(node.id, positionChange.position);
          }
          if (positionChange.dragging !== undefined) {
            node.dragging = positionChange.dragging;
          }
          break;
        }
        case NodeChangeType.Select:
          node.selected = (change as NodeSelectionChange).selected;
          selectionChanged = true;
          break;
        case NodeChangeType.Dimensions: {
          const dimensionChange = change as NodeDimensionChange;
          if (dimensionChange.dimensions !== undefined) {
            node.measured = {
              width: dimensionChange.dimensions.width,
              height: dimensionChange.dimensions.height,
            };
            if (dimensionChange.setAttributes) {
              node.width = dimensionChange.dimensions.width;
              node.height = dimensionChange.dimensions.height;
            }
            updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);
          }
          break;
        }
        default:
          break;
      }
    });

    if (selectionChanged) {
      this.updateNodeHierarchyZ();
      this.emitSelectionChange();
    }
    this.onNodesChange?.(changes);
  }

  applyEdgeChangesToStore(changes: EdgeChange<FlowEdgeData>[]): void {
    this.setEdges(applyEdgeChanges(changes, this.edges));
    this.onEdgesChange?.(changes);
    if (changes.some((change: EdgeChange<FlowEdgeData>) =>
      change.type === EdgeChangeType.Select)) {
      this.emitSelectionChange();
    }
  }

  /** Moves a node with extent clamping; keeps positionAbsolute in sync. */
  updateNodePosition(
    nodeId: string,
    nextPosition: XYPosition,
    effectiveNodeExtent: CoordinateExtent | undefined = this.nodeExtent,
  ): void {
    const expansion: ExpandParentResult = expandParentForNode(
      nodeId, nextPosition, this.nodeLookup, effectiveNodeExtent, this.nodeOrigin,
    );
    const result = calculateNodePosition(
      nodeId, expansion.position, this.nodeLookup, effectiveNodeExtent, this.nodeOrigin,
    );
    if (result === undefined) {
      return;
    }
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined) {
      return;
    }
    node.position = result.position;
    node.positionAbsolute = result.positionAbsolute;
    // Moving a parent changes every descendant's rendered position.
    updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);

    if (expansion.changedNodeIds.length > 0) {
      const changes: NodeChange<FlowNodeData>[] = [];
      expansion.changedNodeIds.forEach((id: string) => {
        const changedNode = this.nodeLookup.get(id);
        if (changedNode !== undefined) {
          const positionChange: NodePositionChange = {
            id,
            type: NodeChangeType.Position,
            position: {
              x: changedNode.position.x,
              y: changedNode.position.y,
            },
            positionAbsolute: {
              x: changedNode.positionAbsolute.x,
              y: changedNode.positionAbsolute.y,
            },
          };
          const dimensionChange: NodeDimensionChange = {
            id,
            type: NodeChangeType.Dimensions,
            dimensions: {
              width: changedNode.dimensionWidth,
              height: changedNode.dimensionHeight,
            },
            setAttributes: true,
          };
          changes.push(positionChange);
          changes.push(dimensionChange);
        }
      });
      this.onNodesChange?.(changes);
    }
  }

  // ================= measurement =================

  /** Called by NodeWrapper's onAreaChange (flow coordinates). */
  updateNodeMeasured(nodeId: string, width: number, height: number): void {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined) {
      return;
    }
    // ArkUI reports a 0x0 area for components clipped out of the viewport
    // (the DOM ResizeObserver of the original keeps reporting layout size).
    // Never regress to a degenerate measurement: fitView, MiniMap bounds and
    // edge routing would all drop the node.
    if (width <= 0 || height <= 0) {
      return;
    }
    if (node.measured.width === width && node.measured.height === height) {
      return;
    }
    node.measured = { width, height };
    // A non-zero origin can move this node and its whole descendant subtree
    // when its measured dimensions become available.
    updateAbsolutePositions(this.nodeLookup, this.nodeExtent, this.nodeOrigin);
  }

  /** Applies one live resize frame to the internal node. */
  updateNodeRect(nodeId: string, rect: Rect): void {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined) {
      return;
    }
    node.width = rect.width;
    node.height = rect.height;
    node.measured = { width: rect.width, height: rect.height };
    this.updateNodePosition(nodeId, { x: rect.x, y: rect.y });
  }

  /** Emits controlled-mode resize changes for the node and compensated children. */
  publishNodeResizeChanges(
    nodeId: string,
    childNodeIds: string[],
    resizing: boolean,
  ): void {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined) {
      return;
    }
    const positionChange: NodePositionChange = {
      id: nodeId,
      type: NodeChangeType.Position,
      position: { x: node.position.x, y: node.position.y },
      positionAbsolute: {
        x: node.positionAbsolute.x,
        y: node.positionAbsolute.y,
      },
    };
    if (!resizing) {
      positionChange.dragging = false;
    }
    const dimensionChange: NodeDimensionChange = {
      id: nodeId,
      type: NodeChangeType.Dimensions,
      dimensions: { width: node.dimensionWidth, height: node.dimensionHeight },
      resizing,
      setAttributes: true,
    };
    const changes: NodeChange<FlowNodeData>[] = [positionChange, dimensionChange];
    const emittedChildren = new Set<string>();
    childNodeIds.forEach((childId: string) => {
      if (emittedChildren.has(childId)) {
        return;
      }
      emittedChildren.add(childId);
      const child = this.nodeLookup.get(childId);
      if (child !== undefined) {
        const childChange: NodePositionChange = {
          id: childId,
          type: NodeChangeType.Position,
          position: { x: child.position.x, y: child.position.y },
          positionAbsolute: {
            x: child.positionAbsolute.x,
            y: child.positionAbsolute.y,
          },
        };
        changes.push(childChange);
      }
    });
    this.onNodesChange?.(changes);
  }

  /** Emits the final controlled-mode position and dimension changes. */
  commitNodeResize(
    nodeId: string,
    rect: Rect,
    childNodeIds: string[] = [],
  ): void {
    this.updateNodeRect(nodeId, rect);
    const node = this.nodeLookup.get(nodeId);
    if (node !== undefined) {
      node.resizing = false;
    }
    this.publishNodeResizeChanges(nodeId, childNodeIds, false);
  }

  /** Called by GraphView's onAreaChange (canvas size in vp). */
  updateDimensions(
    width: number,
    height: number,
    globalX: number = this.canvasGlobalX,
    globalY: number = this.canvasGlobalY,
  ): void {
    this.canvasGlobalX = globalX;
    this.canvasGlobalY = globalY;
    if (this.width === width && this.height === height) {
      return;
    }
    this.width = width;
    this.height = height;

    // first valid measurement: run the deferred initial fitView
    if (this.fitViewOnInit && !this.fitViewDone && width > 0 && height > 0) {
      this.fitViewDone = true;
      this.fitView(this.fitViewOptions);
    } else if (width > 0 && height > 0) {
      this.syncViewport({
        x: this.viewport.x,
        y: this.viewport.y,
        zoom: this.viewport.zoom,
      });
    }
  }

  // ================= handle registry =================

  /** Called by HandleComponent's onAreaChange (node-relative flow coords). */
  registerHandle(bounds: HandleBounds): void {
    this.handleRegistry.upsert(bounds);

    const node = this.nodeLookup.get(bounds.nodeId);
    if (node !== undefined) {
      const nodeBounds = this.handleRegistry.boundsOfNode(bounds.nodeId);
      node.handleBounds = { source: nodeBounds.source, target: nodeBounds.target };
    }
    this.lookupVersion++;
  }

  unregisterHandle(nodeId: string, handleId: string | undefined, type: HandleType): void {
    this.handleRegistry.remove(nodeId, handleId, type);

    const node = this.nodeLookup.get(nodeId);
    if (node !== undefined) {
      // A viewport-culled NodeWrapper temporarily unmounts its handles. Keep
      // the last measured bounds for edge routing while removing the handle
      // from the active hit-test registry. Dynamic handles removed from a
      // visible node still disappear from both places immediately.
      const culledByViewport = this.onlyRenderVisibleElements && !node.hidden &&
        !this.visibleNodes.some((visibleNode: InternalNode) => visibleNode.id === nodeId);
      if (!culledByViewport) {
        const nodeBounds = this.handleRegistry.boundsOfNode(nodeId);
        node.handleBounds = { source: nodeBounds.source, target: nodeBounds.target };
      }
    }
    this.lookupVersion++;
  }

  registerNodeInteraction(bounds: NodeInteractionBounds): void {
    this.nodeInteractionRegistry.upsert(bounds);
  }

  unregisterNodeInteraction(nodeId: string, regionId: string): void {
    this.nodeInteractionRegistry.remove(nodeId, regionId);
  }

  // ================= viewport =================

  beginViewportChange(): void {
    if (this.viewportChangeInProgress) {
      return;
    }
    this.viewportChangeInProgress = true;
    this.onMoveStart?.(this.getViewport());
  }

  endViewportChange(): void {
    if (!this.viewportChangeInProgress) {
      return;
    }
    this.viewportChangeInProgress = false;
    this.onMoveEnd?.(this.getViewport());
  }

  private emitViewportChange(): void {
    const viewport = this.getViewport();
    this.onMove?.(viewport);
    this.onViewportChange?.({ x: viewport.x, y: viewport.y, zoom: viewport.zoom });
  }

  private syncRenderTransform(): void {
    this.renderTransform = this.viewport.transform;
  }

  private resolveTransform(transform: Transform): Transform {
    const zoom = clamp(transform.zoom, this.minZoom, this.maxZoom);
    return constrainViewport(
      { x: transform.x, y: transform.y, zoom },
      this.width,
      this.height,
      this.translateExtent,
    );
  }

  private applyTransform(transform: Transform): boolean {
    const next = this.resolveTransform(transform);
    if (next.x === this.viewport.x && next.y === this.viewport.y &&
      next.zoom === this.viewport.zoom) {
      return false;
    }
    this.viewport.x = next.x;
    this.viewport.y = next.y;
    this.viewport.zoom = next.zoom;
    this.syncRenderTransform();
    return true;
  }

  /** Synchronizes a host-controlled viewport without emitting gesture callbacks. */
  syncViewport(viewport: Viewport): boolean {
    return this.applyTransform({ x: viewport.x, y: viewport.y, zoom: viewport.zoom });
  }

  canPanBy(delta: XYPosition): boolean {
    const next = this.resolveTransform({
      x: this.viewport.x + delta.x,
      y: this.viewport.y + delta.y,
      zoom: this.viewport.zoom,
    });
    return next.x !== this.viewport.x || next.y !== this.viewport.y;
  }

  panBy(delta: XYPosition): boolean {
    const next = this.resolveTransform({
      x: this.viewport.x + delta.x,
      y: this.viewport.y + delta.y,
      zoom: this.viewport.zoom,
    });
    if (next.x === this.viewport.x && next.y === this.viewport.y &&
      next.zoom === this.viewport.zoom) {
      return false;
    }
    const startedHere = !this.viewportChangeInProgress;
    this.beginViewportChange();
    this.applyTransform(next);
    this.emitViewportChange();
    if (startedHere) {
      this.endViewportChange();
    }
    return true;
  }

  getViewport(): Viewport {
    return {
      x: this.viewport.x,
      y: this.viewport.y,
      zoom: this.viewport.zoom,
    };
  }

  getZoom(): number {
    return this.viewport.zoom;
  }

  zoomTo(zoom: number): void {
    const currentZoom = this.viewport.zoom;
    this.zoomBy(zoom / currentZoom, {
      x: this.width / 2,
      y: this.height / 2,
    });
  }

  setTransform(transform: Transform): boolean {
    const next = this.resolveTransform(transform);
    if (next.x === this.viewport.x && next.y === this.viewport.y &&
      next.zoom === this.viewport.zoom) {
      return false;
    }
    const startedHere = !this.viewportChangeInProgress;
    this.beginViewportChange();
    this.applyTransform(next);
    this.emitViewportChange();
    if (startedHere) {
      this.endViewportChange();
    }
    return true;
  }

  /** Centers a flow-space point in the canvas; zoom defaults to maxZoom like React Flow. */
  setCenter(x: number, y: number, options?: SetCenterOptions): boolean {
    if (this.width <= 0 || this.height <= 0) {
      return false;
    }
    const zoom = clamp(options?.zoom ?? this.maxZoom, this.minZoom, this.maxZoom);
    this.setTransform({
      x: this.width / 2 - x * zoom,
      y: this.height / 2 - y * zoom,
      zoom,
    });
    return true;
  }

  /** Fits an arbitrary flow-space rectangle into the current canvas. */
  fitBounds(bounds: Rect, options?: FitBoundsOptions): boolean {
    if (this.width <= 0 || this.height <= 0 || bounds.width <= 0 || bounds.height <= 0) {
      return false;
    }
    const viewport = getViewportForBounds(
      bounds,
      this.width,
      this.height,
      this.minZoom,
      this.maxZoom,
      { ratio: options?.padding ?? 0.1 },
    );
    this.setTransform({ x: viewport.x, y: viewport.y, zoom: viewport.zoom });
    return true;
  }

  /**
   * Zooms to `nextZoom` keeping `center` (screen coords, vp) stationary:
   * k' = clamp(k * scale); x' = c.x - (c.x - x) * (k'/k)  (same as d3-zoom).
   */
  zoomBy(scaleFactor: number, center: XYPosition): void {
    this.pinchTo(scaleFactor, center, this.viewport.transform);
  }

  /**
   * PinchGesture handler: applies an absolute cumulative `scaleFactor`
   * relative to `startTransform` (captured on pinch start).
   */
  pinchTo(scaleFactor: number, center: XYPosition, startTransform: Transform): void {
    const k = startTransform.zoom;
    const nextZoom = clamp(k * scaleFactor, this.minZoom, this.maxZoom);
    const ratio = nextZoom / k;
    this.setTransform({
      x: center.x - (center.x - startTransform.x) * ratio,
      y: center.y - (center.y - startTransform.y) * ratio,
      zoom: nextZoom,
    });
  }

  zoomIn(step: number = 1.2): void {
    this.zoomBy(step, { x: this.width / 2, y: this.height / 2 });
  }

  zoomOut(step: number = 1.2): void {
    this.zoomBy(1 / step, { x: this.width / 2, y: this.height / 2 });
  }

  fitView(options?: FitViewOptions): boolean {
    const viewport = calcFitViewport(
      this.nodeLookup, this.width, this.height, this.minZoom, this.maxZoom, options,
    );
    if (viewport === undefined) {
      return false;
    }
    this.setTransform({ x: viewport.x, y: viewport.y, zoom: viewport.zoom });
    return true;
  }

  // ================= selection =================

  /** Starts a box selection at a screen-space point (vp). */
  startSelection(start: XYPosition): void {
    if (!this.elementsSelectable || !this.interactive) {
      return;
    }
    const flowStart = this.screenToFlowPosition(start);
    this.userSelectionRect = {
      x: start.x,
      y: start.y,
      width: 0,
      height: 0,
      startX: flowStart.x,
      startY: flowStart.y,
    };
    this.onSelectionStart?.();
  }

  /** Updates and commits the box selection while the pointer moves. */
  updateSelection(current: XYPosition, partially?: boolean): void {
    const rect = this.userSelectionRect;
    if (rect === undefined) {
      return;
    }
    const screenStart = this.flowToScreenPosition({ x: rect.startX, y: rect.startY });
    this.userSelectionRect = {
      x: Math.min(screenStart.x, current.x),
      y: Math.min(screenStart.y, current.y),
      width: Math.abs(current.x - screenStart.x),
      height: Math.abs(current.y - screenStart.y),
      startX: rect.startX,
      startY: rect.startY,
    };
    const currentRect = this.userSelectionRect;
    const selectedNodeIds = new Set<string>();
    if (currentRect.width > 2 && currentRect.height > 2) {
      const screenRect: Rect = {
        x: currentRect.x,
        y: currentRect.y,
        width: currentRect.width,
        height: currentRect.height,
      };
      const allowPartial = partially ?? this.selectionMode === SelectionMode.Partial;
      getNodesInside(
        this.nodeLookup, screenRect, this.viewport.transform, allowPartial, true, false,
      ).forEach((node: InternalNode) => selectedNodeIds.add(node.id));
    }

    const selectedEdgeIds = new Set<string>();
    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      if (edge.selectable !== false &&
        (selectedNodeIds.has(edge.source) || selectedNodeIds.has(edge.target))) {
        selectedEdgeIds.add(edge.id);
      }
    });
    this.setElementSelection(selectedNodeIds, selectedEdgeIds);
  }

  /**
   * Finishes the box selection. Selection was already committed on each move;
   * `partially` is retained for source compatibility.
   */
  endSelection(_partially?: boolean): void {
    this.userSelectionRect = undefined;
    this.onSelectionEnd?.(this.getSelection());
  }

  cancelSelection(): void {
    this.userSelectionRect = undefined;
  }

  /** Sets the selection to exactly `ids`, emitting select changes. */
  setSelection(ids: Set<string>): void {
    this.applyElementSelection(ids, undefined);
  }

  /** Atomically selects nodes and edges, emitting one selection-change event. */
  private setElementSelection(nodeIds: Set<string>, edgeIds: Set<string>): void {
    this.applyElementSelection(nodeIds, edgeIds);
  }

  private applyElementSelection(
    nodeIds: Set<string>,
    edgeIds: Set<string> | undefined,
  ): void {
    const nodeChanges: NodeChange<FlowNodeData>[] = [];

    this.nodeLookup.forEach((node: InternalNode) => {
      const shouldBeSelected = nodeIds.has(node.id);
      if (node.selected !== shouldBeSelected) {
        node.selected = shouldBeSelected;
        const change: NodeSelectionChange = {
          id: node.id,
          type: NodeChangeType.Select,
          selected: shouldBeSelected,
        };
        nodeChanges.push(change);
      }
    });

    const edgeChanges: EdgeChange<FlowEdgeData>[] = [];
    if (edgeIds !== undefined) {
      this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
        const shouldBeSelected = edgeIds.has(edge.id);
        if ((edge.selected ?? false) !== shouldBeSelected) {
          const change: EdgeSelectionChange = {
            id: edge.id,
            type: EdgeChangeType.Select,
            selected: shouldBeSelected,
          };
          edgeChanges.push(change);
        }
      });
    }

    if (nodeChanges.length === 0 && edgeChanges.length === 0) {
      return;
    }
    if (nodeChanges.length > 0) {
      this.updateNodeHierarchyZ();
      this.onNodesChange?.(nodeChanges);
    }
    if (edgeChanges.length > 0) {
      this.setEdges(applyEdgeChanges(edgeChanges, this.edges));
      this.onEdgesChange?.(edgeChanges);
    }
    this.emitSelectionChange();
  }

  /** Toggles one node's selection (tap to select/deselect). */
  toggleNodeSelected(nodeId: string): void {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined || !node.selectable || !this.elementsSelectable || !this.interactive) {
      return;
    }
    const change: NodeSelectionChange = {
      id: nodeId,
      type: NodeChangeType.Select,
      selected: !node.selected,
    };
    this.applyElementSelectionChanges([change], []);
  }

  /** Toggles one edge's selection and emits an EdgeSelectionChange. */
  toggleEdgeSelected(edgeId: string): void {
    const edge = this.edgeLookup.get(edgeId);
    if (edge === undefined ||
      this.resolveEdgeOptions(edge).selectable === false ||
      !this.elementsSelectable || !this.interactive) {
      return;
    }
    const change: EdgeSelectionChange = {
      id: edgeId,
      type: EdgeChangeType.Select,
      selected: !(edge.selected ?? false),
    };
    this.applyElementSelectionChanges([], [change]);
  }

  /** Applies React Flow click selection semantics for one node. */
  selectNode(nodeId: string): void {
    const target = this.nodeLookup.get(nodeId);
    if (target === undefined || !target.selectable || !this.interactive) {
      return;
    }
    const nodeChanges: NodeChange<FlowNodeData>[] = [];
    this.nodeLookup.forEach((node: InternalNode) => {
      let selected = node.selected;
      if (node.id === nodeId) {
        selected = target.selected && this.multiSelectionActive ? false : true;
      } else if (!this.multiSelectionActive) {
        selected = false;
      }
      if (node.selected !== selected) {
        nodeChanges.push({ id: node.id, type: NodeChangeType.Select, selected });
      }
    });
    const edgeChanges: EdgeChange<FlowEdgeData>[] = [];
    if (!this.multiSelectionActive) {
      this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
        if (edge.selected === true) {
          edgeChanges.push({ id: edge.id, type: EdgeChangeType.Select, selected: false });
        }
      });
    }
    this.applyElementSelectionChanges(nodeChanges, edgeChanges);
  }

  /** Applies React Flow click selection semantics for one edge. */
  selectEdge(edgeId: string): void {
    const target = this.edgeLookup.get(edgeId);
    if (target === undefined || this.resolveEdgeOptions(target).selectable === false ||
      !this.interactive) {
      return;
    }
    const edgeChanges: EdgeChange<FlowEdgeData>[] = [];
    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      let selected = edge.selected === true;
      if (edge.id === edgeId) {
        selected = edge.selected === true && this.multiSelectionActive ? false : true;
      } else if (!this.multiSelectionActive) {
        selected = false;
      }
      if ((edge.selected === true) !== selected) {
        edgeChanges.push({ id: edge.id, type: EdgeChangeType.Select, selected });
      }
    });
    const nodeChanges: NodeChange<FlowNodeData>[] = [];
    if (!this.multiSelectionActive) {
      this.nodeLookup.forEach((node: InternalNode) => {
        if (node.selected) {
          nodeChanges.push({ id: node.id, type: NodeChangeType.Select, selected: false });
        }
      });
    }
    this.applyElementSelectionChanges(nodeChanges, edgeChanges);
  }

  private applyElementSelectionChanges(
    nodeChanges: NodeChange<FlowNodeData>[],
    edgeChanges: EdgeChange<FlowEdgeData>[],
  ): boolean {
    if (nodeChanges.length === 0 && edgeChanges.length === 0) {
      return false;
    }
    nodeChanges.forEach((change: NodeChange<FlowNodeData>) => {
      const node = this.nodeLookup.get((change as NodeSelectionChange).id);
      if (node !== undefined) {
        node.selected = (change as NodeSelectionChange).selected;
      }
    });
    if (nodeChanges.length > 0) {
      this.updateNodeHierarchyZ();
      this.onNodesChange?.(nodeChanges);
    }
    if (edgeChanges.length > 0) {
      this.setEdges(applyEdgeChanges(edgeChanges, this.edges));
      this.onEdgesChange?.(edgeChanges);
    }
    this.emitSelectionChange();
    return true;
  }

  clearSelection(): boolean {
    const nodeChanges: NodeChange<FlowNodeData>[] = [];
    this.nodeLookup.forEach((node: InternalNode) => {
      if (node.selected) {
        node.selected = false;
        const change: NodeSelectionChange = {
          id: node.id,
          type: NodeChangeType.Select,
          selected: false,
        };
        nodeChanges.push(change);
      }
    });
    const edgeChanges: EdgeChange<FlowEdgeData>[] = [];
    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      if (edge.selected === true) {
        const change: EdgeSelectionChange = {
          id: edge.id,
          type: EdgeChangeType.Select,
          selected: false,
        };
        edgeChanges.push(change);
      }
    });
    return this.applyElementSelectionChanges(nodeChanges, edgeChanges);
  }

  clickNode(nodeId: string): boolean {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined || !this.interactive) {
      return false;
    }
    if (node.selectable && this.elementsSelectable) {
      this.selectNode(nodeId);
    }
    this.onNodeClick?.(this.nodeSnapshot(node));
    return true;
  }

  clickEdge(edgeId: string): boolean {
    const edge = this.edgeLookup.get(edgeId);
    if (edge === undefined || !this.interactive) {
      return false;
    }
    if (this.resolveEdgeOptions(edge).selectable !== false && this.elementsSelectable) {
      this.selectEdge(edgeId);
    }
    const current = this.edgeLookup.get(edgeId);
    this.onEdgeClick?.(this.resolveEdgeOptions(current ?? edge));
    return true;
  }

  clickPane(screenPosition: XYPosition): boolean {
    if (!this.interactive) {
      return false;
    }
    this.clearSelection();
    this.onPaneClick?.(this.screenToFlowPosition(screenPosition));
    return true;
  }

  /** Currently selected nodes. */
  get selectedNodes(): InternalNode[] {
    const result: InternalNode[] = [];
    this.nodeLookup.forEach((node: InternalNode) => {
      if (node.selected) {
        result.push(node);
      }
    });
    return result;
  }

  /** Currently selected edges. */
  get selectedEdges(): FlowEdge<FlowEdgeData>[] {
    return this.edges.filter((edge: FlowEdge<FlowEdgeData>) => edge.selected === true);
  }

  getSelection(): FlowSelection {
    const nodes: FlowNode<FlowNodeData>[] = [];
    this.selectedNodes.forEach((node: InternalNode) => {
      nodes.push(this.nodeSnapshot(node));
    });
    const edges = this.selectedEdges.map((edge: FlowEdge<FlowEdgeData>) =>
      this.resolveEdgeOptions(edge));
    return { nodes, edges };
  }

  private emitSelectionChange(): void {
    this.onSelectionChange?.(this.getSelection());
  }

  getNodesBounds(nodeIds: string[]): Rect {
    const nodes = new Map<string, InternalNode>();
    nodeIds.forEach((id: string) => {
      const node = this.nodeLookup.get(id);
      if (node !== undefined) {
        nodes.set(id, node);
      }
    });
    return getInternalNodesBounds(nodes);
  }

  getIntersectingNodes(area: Rect, partially: boolean = true): FlowNode<FlowNodeData>[] {
    const result: FlowNode<FlowNodeData>[] = [];
    this.nodeLookup.forEach((node: InternalNode) => {
      if (node.hidden) {
        return;
      }
      const nodeRect = internalNodeToRect(node);
      const overlap = getRectsOverlappingArea(
        nodeRect.x, nodeRect.y, nodeRect.width, nodeRect.height,
        area.x, area.y, area.width, area.height,
      );
      const nodeArea = nodeRect.width * nodeRect.height;
      if ((partially && overlap > 0) || (!partially && overlap >= nodeArea)) {
        result.push(this.nodeSnapshot(node));
      }
    });
    return result;
  }

  isNodeIntersecting(nodeId: string, area: Rect, partially: boolean = true): boolean {
    const node = this.nodeLookup.get(nodeId);
    if (node === undefined || node.hidden) {
      return false;
    }
    const nodeRect = internalNodeToRect(node);
    const overlap = getRectsOverlappingArea(
      nodeRect.x, nodeRect.y, nodeRect.width, nodeRect.height,
      area.x, area.y, area.width, area.height,
    );
    return partially ? overlap > 0 : overlap >= nodeRect.width * nodeRect.height;
  }

  getNodeConnections(nodeId: string): HandleConnection[] {
    const result: HandleConnection[] = [];
    const seenEdgeIds = new Set<string>();
    const byHandle = this.connectionLookup.get(nodeId);
    byHandle?.forEach((connection: HandleConnection) => {
      if (!seenEdgeIds.has(connection.edgeId)) {
        seenEdgeIds.add(connection.edgeId);
        result.push(connection);
      }
    });
    return result;
  }

  /** Snapshot of every selected node's position (multi-drag start). */
  snapshotSelectedPositions(): Map<string, XYPosition> {
    const snapshot = new Map<string, XYPosition>();
    this.snapshotDragItems().forEach((item: NodeDragSnapshot) => {
      snapshot.set(item.id, { x: item.position.x, y: item.position.y });
    });
    return snapshot;
  }

  /** Captures draggable roots for a stable drag transaction. */
  snapshotDragItems(primaryNodeId?: string): Map<string, NodeDragSnapshot> {
    const snapshots = new Map<string, NodeDragSnapshot>();
    this.nodeLookup.forEach((node: InternalNode) => {
      // A selected parent already carries its descendants. Moving a selected
      // child separately as well would apply the drag delta twice.
      if ((node.selected || node.id === primaryNodeId) && node.draggable &&
        !this.hasSelectedAncestor(node)) {
        snapshots.set(node.id, {
          id: node.id,
          position: { x: node.position.x, y: node.position.y },
          positionAbsolute: {
            x: node.positionAbsolute.x,
            y: node.positionAbsolute.y,
          },
          width: node.dimensionWidth,
          height: node.dimensionHeight,
          extentType: node.extentType,
          extent: node.extent,
        });
      }
    });
    return snapshots;
  }

  private hasSelectedAncestor(node: InternalNode): boolean {
    const visited = new Set<string>();
    let parentId = node.parentId;
    while (parentId !== undefined && !visited.has(parentId)) {
      visited.add(parentId);
      const parent = this.nodeLookup.get(parentId);
      if (parent === undefined) {
        return false;
      }
      if (parent.selected) {
        return true;
      }
      parentId = parent.parentId;
    }
    return false;
  }

  /** Moves every node in `startPositions` by the same flow-space delta. */
  moveNodesBy(startPositions: Map<string, XYPosition>, delta: XYPosition): void {
    const snapshots = new Map<string, NodeDragSnapshot>();
    startPositions.forEach((position: XYPosition, id: string) => {
      const node = this.nodeLookup.get(id);
      if (node !== undefined) {
        snapshots.set(id, {
          id,
          position: { x: position.x, y: position.y },
          positionAbsolute: {
            x: node.positionAbsolute.x + position.x - node.position.x,
            y: node.positionAbsolute.y + position.y - node.position.y,
          },
          width: node.dimensionWidth,
          height: node.dimensionHeight,
          extentType: node.extentType,
          extent: node.extent,
        });
      }
    });
    this.moveDragItemsBy(snapshots, delta);
  }

  /** Moves immutable drag snapshots using group-level snap and extent rules. */
  moveDragItemsBy(
    snapshots: Map<string, NodeDragSnapshot>,
    delta: XYPosition,
  ): void {
    const isMultiDrag = snapshots.size > 1;
    const snapOffset: XYPosition = isMultiDrag && this.snapToGrid
      ? calculateMultiDragSnapOffset(snapshots, delta, this.snapGrid)
      : { x: 0, y: 0 };
    const bounds: Rect | undefined = isMultiDrag && this.nodeExtent !== undefined
      ? getDragSnapshotBounds(snapshots)
      : undefined;

    snapshots.forEach((snapshot: NodeDragSnapshot) => {
      let nextPosition: XYPosition = {
        x: snapshot.position.x + delta.x,
        y: snapshot.position.y + delta.y,
      };
      if (this.snapToGrid) {
        nextPosition = isMultiDrag
          ? {
            x: Math.round(nextPosition.x + snapOffset.x),
            y: Math.round(nextPosition.y + snapOffset.y),
          }
          : snapPosition(nextPosition, this.snapGrid);
      }

      const adjustedExtent = bounds !== undefined && this.nodeExtent !== undefined
        ? getMultiDragNodeExtent(snapshot, bounds, this.nodeExtent)
        : undefined;
      if (adjustedExtent !== undefined) {
        this.updateNodePosition(snapshot.id, nextPosition, adjustedExtent);
      } else {
        this.updateNodePosition(snapshot.id, nextPosition);
      }
    });
  }

  /** Moves the current selection from keyboard or other non-pointer input. */
  moveSelectedBy(delta: XYPosition): number {
    const starts = this.snapshotSelectedPositions();
    if (starts.size === 0) {
      return 0;
    }
    this.moveNodesBy(starts, delta);
    const changes: NodeChange<FlowNodeData>[] = [];
    starts.forEach((_start: XYPosition, id: string) => {
      const node = this.nodeLookup.get(id);
      if (node !== undefined) {
        const change: NodePositionChange = {
          id,
          type: NodeChangeType.Position,
          position: { x: node.position.x, y: node.position.y },
          positionAbsolute: {
            x: node.positionAbsolute.x,
            y: node.positionAbsolute.y,
          },
          dragging: false,
        };
        changes.push(change);
      }
    });
    this.onNodesChange?.(changes);
    return starts.size;
  }

  /**
   * Deletes all selected nodes (respecting deletable=false) plus their
   * connected edges, and all selected edges. Emits remove changes.
   * Returns how many nodes/edges were removed.
   */
  deleteSelected(): number[] {
    const requestedNodeIds = new Set<string>();
    this.nodeLookup.forEach((node: InternalNode) => {
      if (node.selected) {
        requestedNodeIds.add(node.id);
      }
    });
    const nodeIds = this.collectDeletableNodeIds(requestedNodeIds);

    const edgeIds = new Set<string>();
    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      if (this.resolveEdgeOptions(edge).deletable === false) {
        return;
      }
      if (edge.selected || nodeIds.has(edge.source) || nodeIds.has(edge.target)) {
        edgeIds.add(edge.id);
      }
    });

    const result = this.deleteByIds(nodeIds, edgeIds);
    return [result.nodes.length, result.edges.length];
  }

  deleteElements(options: DeleteElementsOptions): FlowDeleteResult {
    const requestedNodeIds = new Set<string>();
    options.nodeIds?.forEach((id: string) => {
      requestedNodeIds.add(id);
    });
    const nodeIds = this.collectDeletableNodeIds(requestedNodeIds);

    const edgeIds = new Set<string>();
    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      if (this.resolveEdgeOptions(edge).deletable === false) {
        return;
      }
      if (nodeIds.has(edge.source) || nodeIds.has(edge.target) ||
        (options.edgeIds?.includes(edge.id) ?? false)) {
        edgeIds.add(edge.id);
      }
    });
    return this.deleteByIds(nodeIds, edgeIds);
  }

  /**
   * Expands explicitly requested nodes to their deletable descendants.
   * A non-deletable node is retained and blocks implicit deletion of its subtree.
   */
  private collectDeletableNodeIds(requestedIds: Set<string>): Set<string> {
    const nodeIds = new Set<string>();
    this.nodeList.forEach((node: InternalNode) => {
      if (requestedIds.has(node.id) && node.deletable) {
        nodeIds.add(node.id);
      }
    });

    let changed = true;
    while (changed) {
      changed = false;
      this.nodeList.forEach((node: InternalNode) => {
        if (!nodeIds.has(node.id) && node.deletable &&
          node.parentId !== undefined && nodeIds.has(node.parentId)) {
          nodeIds.add(node.id);
          changed = true;
        }
      });
    }
    return nodeIds;
  }

  private deleteByIds(
    nodeIds: Set<string>,
    edgeIds: Set<string>,
  ): FlowDeleteResult {
    const emptyResult: FlowDeleteResult = { nodes: [], edges: [] };
    if (nodeIds.size === 0 && edgeIds.size === 0) {
      return emptyResult;
    }

    const deletedNodes: FlowNode<FlowNodeData>[] = [];
    this.nodeList.forEach((node: InternalNode) => {
      if (nodeIds.has(node.id)) {
        deletedNodes.push(this.nodeSnapshot(node));
      }
    });
    const deletedEdges: FlowEdge<FlowEdgeData>[] = this.edges
      .filter((edge: FlowEdge<FlowEdgeData>) => edgeIds.has(edge.id))
      .map((edge: FlowEdge<FlowEdgeData>) => copyEdge(edge));
    const deleteResult: FlowDeleteResult = {
      nodes: deletedNodes,
      edges: deletedEdges,
    };
    if (this.onBeforeDelete?.(deleteResult) === false) {
      return emptyResult;
    }

    const remainingNodes: FlowNode<FlowNodeData>[] = [];
    this.nodeList.forEach((node: InternalNode) => {
      if (!nodeIds.has(node.id)) {
        remainingNodes.push(this.nodeSnapshot(node));
      }
    });
    this.setNodes(remainingNodes);
    if (edgeIds.size > 0) {
      this.setEdges(this.edges.filter((edge: FlowEdge<FlowEdgeData>) => !edgeIds.has(edge.id)));
    }

    const nodeChanges: NodeChange<FlowNodeData>[] = [];
    deletedNodes.forEach((node: FlowNode<FlowNodeData>) => {
      const change: NodeRemoveChange = { id: node.id, type: NodeChangeType.Remove };
      nodeChanges.push(change);
    });
    if (nodeChanges.length > 0) {
      this.onNodesChange?.(nodeChanges);
      this.onNodesDelete?.(deletedNodes);
    }

    const edgeChanges: EdgeChange<FlowEdgeData>[] = [];
    edgeIds.forEach((id: string) => {
      const change: EdgeRemoveChange = { id, type: EdgeChangeType.Remove };
      edgeChanges.push(change);
    });
    if (edgeChanges.length > 0) {
      this.onEdgesChange?.(edgeChanges);
      this.onEdgesDelete?.(deletedEdges);
    }

    this.onDelete?.(deleteResult);
    this.emitSelectionChange();
    return deleteResult;
  }

  // ================= derived state =================

  getPerformanceStats(): FlowPerformanceStats {
    return {
      edgePathCacheHits: this.edgePathCacheHits,
      edgePathCacheMisses: this.edgePathCacheMisses,
      nodeSorts: this.nodeSorts,
    };
  }

  resetPerformanceStats(): void {
    this.edgePathCacheHits = 0;
    this.edgePathCacheMisses = 0;
    this.nodeSorts = 0;
  }

  private sortedNodesByZ(): InternalNode[] {
    if (this.sortedNodeOrderRevision !== this.nodeOrderRevision) {
      this.sortedNodeCache = this.nodeList.slice()
        .sort((a: InternalNode, b: InternalNode) => a.z - b.z);
      this.sortedNodeOrderRevision = this.nodeOrderRevision;
      this.nodeSorts++;
    }
    return this.sortedNodeCache;
  }

  /**
   * Nodes inside the current viewport (for ForEach rendering).
   * Depends on lookupVersion (lookup swaps), transform and each node's
   * @Trace fields (positionAbsolute, measured, hidden, dragging).
   */
  @Computed
  get visibleNodes(): InternalNode[] {
    // register manual dependency on nodeLookup swaps
    const version = this.lookupVersion;
    if (version < 0) {
      return [];
    }

    if (!this.onlyRenderVisibleElements || this.width <= 0 || this.height <= 0) {
      // before the canvas is measured, render everything once so nodes
      // can report their measured size (same as the source's forceInitialRender).
      // Keeping all nodes mounted is also React Flow's default behavior.
      const all: InternalNode[] = [];
      this.sortedNodesByZ().forEach((node: InternalNode) => {
        if (!node.hidden) {
          all.push(node);
        }
      });
      return all;
    }

    const transform = this.renderTransform;
    const paneX = -transform.x / transform.zoom;
    const paneY = -transform.y / transform.zoom;
    const paneWidth = this.width / transform.zoom;
    const paneHeight = this.height / transform.zoom;
    const visible: InternalNode[] = [];
    this.sortedNodesByZ().forEach((node: InternalNode) => {
      if (node.hidden) {
        return;
      }
      const overlap = getRectsOverlappingArea(
        paneX, paneY, paneWidth, paneHeight,
        node.positionAbsolute.x, node.positionAbsolute.y,
        node.dimensionWidth, node.dimensionHeight,
      );
      if (node.handleBounds === undefined || overlap > 0 || node.dragging) {
        visible.push(node);
      }
    });
    return visible;
  }

  /**
   * Fully resolved edge paths for EdgeRenderer.
   * Recomputes when nodes move, handles re-register or edges change.
   */
  @Computed
  get edgePaths(): EdgePathItem[] {
    const version = this.lookupVersion;
    const edgeVersion = this.edgeRevision;
    if (version < 0 || edgeVersion < 0) {
      return [];
    }

    const items: EdgePathItem[] = [];

    this.edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
      const resolvedEdge = this.resolveEdgeOptions(edge);
      if (resolvedEdge.hidden) {
        return;
      }
      const sourceNode = this.nodeLookup.get(resolvedEdge.source);
      const targetNode = this.nodeLookup.get(resolvedEdge.target);
      if (sourceNode === undefined || targetNode === undefined ||
        sourceNode.hidden || targetNode.hidden) {
        return;
      }

      const position = getEdgePosition({
        id: resolvedEdge.id,
        sourceNode,
        sourceHandle: resolvedEdge.sourceHandle,
        targetNode,
        targetHandle: resolvedEdge.targetHandle,
        connectionMode: this.connectionMode,
        onError: this.onError,
      });
      if (position === undefined) {
        return;
      }

      const path = this.computeEdgePathCached(resolvedEdge, position.sourceX, position.sourceY,
        position.targetX, position.targetY, position.sourcePosition, position.targetPosition);

      items.push(new EdgePathItem(
        resolvedEdge.id, path.d, path.labelX, path.labelY,
        resolvedEdge.selected ?? false, resolvedEdge.animated ?? false,
        resolvedEdge.selectable !== false,
        this.edgesReconnectable && resolvedEdge.reconnectable !== false,
        resolvedEdge.interactionWidth ?? 20,
        resolvedEdge.source, resolvedEdge.target,
        resolvedEdge.sourceHandle, resolvedEdge.targetHandle,
        position.sourceX, position.sourceY, position.targetX, position.targetY,
        position.sourcePosition, position.targetPosition, resolvedEdge.type,
        resolvedEdge.label,
        normalizeEdgeMarker(resolvedEdge.markerStart, this.onError),
        normalizeEdgeMarker(resolvedEdge.markerEnd, this.onError),
        resolvedEdge.style, resolvedEdge.labelStyle,
        getElevatedEdgeZIndex(
          sourceNode, targetNode, resolvedEdge.selected ?? false,
          resolvedEdge.zIndex ?? 0, this.elevateEdgesOnSelect,
        ),
        resolvedEdge.ariaLabel,
        resolvedEdge.focusable ?? true,
        resolvedEdge.data,
        this.edgeRenderRevisions.get(edge.id) ?? 0,
        this.edgesReconnectable && resolvedEdge.reconnectable !== false &&
          resolvedEdge.reconnectable !== HandleType.Target,
        this.edgesReconnectable && resolvedEdge.reconnectable !== false &&
          resolvedEdge.reconnectable !== HandleType.Source,
      ));
    });

    for (let index = 1; index < items.length; index++) {
      if (items[index - 1].zIndex > items[index].zIndex) {
        return items.sort((a: EdgePathItem, b: EdgePathItem) => a.zIndex - b.zIndex);
      }
    }
    return items;
  }

  private computeEdgePathCached(
    edge: FlowEdge<FlowEdgeData>,
    sourceX: number, sourceY: number, targetX: number, targetY: number,
    sourcePosition: Position, targetPosition: Position,
  ): EdgePathResult {
    const key = `${edge.type ?? 'default'}|${sourceX}|${sourceY}|${targetX}|${targetY}|` +
      `${sourcePosition}|${targetPosition}|${edge.pathOptions?.curvature ?? ''}|` +
      `${edge.pathOptions?.offset ?? ''}|${edge.pathOptions?.borderRadius ?? ''}|` +
      `${edge.pathOptions?.stepPosition ?? ''}`;
    const cached = this.edgePathCache.get(edge.id);
    if (cached !== undefined && cached.key === key) {
      this.edgePathCacheHits++;
      return cached.path;
    }
    const path = this.computeEdgePath(
      edge, sourceX, sourceY, targetX, targetY, sourcePosition, targetPosition,
    );
    this.edgePathCache.set(edge.id, new EdgePathCacheEntry(key, path));
    this.edgePathCacheMisses++;
    return path;
  }

  private computeEdgePath(
    edge: FlowEdge<FlowEdgeData>,
    sourceX: number, sourceY: number, targetX: number, targetY: number,
    sourcePosition: Position, targetPosition: Position,
  ): EdgePathResult {
    switch (edge.type) {
      case 'straight':
        return getStraightPath({ sourceX, sourceY, targetX, targetY });
      case 'step':
        return getSmoothStepPath({
          sourceX, sourceY, targetX, targetY, sourcePosition, targetPosition,
          borderRadius: 0,
          offset: edge.pathOptions?.offset,
          stepPosition: edge.pathOptions?.stepPosition,
        });
      case 'smoothstep':
        return getSmoothStepPath({
          sourceX, sourceY, targetX, targetY, sourcePosition, targetPosition,
          borderRadius: edge.pathOptions?.borderRadius,
          offset: edge.pathOptions?.offset,
          stepPosition: edge.pathOptions?.stepPosition,
        });
      case 'simplebezier':
        return getSimpleBezierPath({
          sourceX, sourceY, targetX, targetY, sourcePosition, targetPosition,
        });
      default:
        // 'default' | 'bezier' | custom
        return getBezierPath({
          sourceX, sourceY, targetX, targetY, sourcePosition, targetPosition,
          curvature: edge.pathOptions?.curvature,
        });
    }
  }

  // ================= connection interaction =================

  /** Starts a connection drag from a handle. Anchor in absolute flow coords. */
  startConnection(
    nodeId: string,
    handleId: string | undefined,
    type: HandleType,
    position: Position,
    anchor: XYPosition,
    isValidConnection?: IsValidConnection,
    notifyStart: boolean = true,
  ): void {
    this.connection.reconnectEdgeId = undefined;
    this.connection.reconnectEndpoint = undefined;
    this.connection.inProgress = true;
    this.connection.isValid = undefined;
    this.connection.fromNodeId = nodeId;
    this.connection.fromHandleId = handleId;
    this.connection.fromType = type;
    this.connection.fromPosition = position;
    this.connection.fromX = anchor.x;
    this.connection.fromY = anchor.y;
    this.connection.toX = anchor.x;
    this.connection.toY = anchor.y;
    this.connection.toHandle = undefined;
    this.connection.fromIsValidConnection = isValidConnection;
    if (notifyStart) {
      const params: OnConnectStartParams = {
        nodeId,
        handleId,
        handleType: type,
      };
      this.onConnectStart?.(params);
    }
  }

  /**
   * Starts dragging one endpoint of an existing edge. The opposite endpoint
   * becomes the fixed connection origin, matching XYHandle's reconnect flow.
   */
  startReconnect(edgeId: string, endpoint: HandleType): boolean {
    const edge = this.edgeLookup.get(edgeId);
    const reconnectable = edge === undefined ? false : this.resolveEdgeOptions(edge).reconnectable;
    if (edge === undefined ||
      !this.interactive ||
      !this.edgesReconnectable ||
      reconnectable === false ||
      (reconnectable === HandleType.Source && endpoint !== HandleType.Source) ||
      (reconnectable === HandleType.Target && endpoint !== HandleType.Target)) {
      return false;
    }

    const movingSource = endpoint === HandleType.Source;
    const fixedNodeId = movingSource ? edge.target : edge.source;
    const fixedHandleId = movingSource ? edge.targetHandle : edge.sourceHandle;
    const fixedType = movingSource ? HandleType.Target : HandleType.Source;
    const fixedHandle = getHandle(
      fixedNodeId,
      fixedType,
      fixedHandleId,
      this.nodeLookup,
      this.connectionMode,
      true,
    );
    if (fixedHandle === undefined) {
      return false;
    }

    this.startConnection(
      fixedNodeId,
      fixedHandle.id,
      fixedType,
      fixedHandle.position,
      { x: fixedHandle.x, y: fixedHandle.y },
      fixedHandle.isValidConnection,
      false,
    );
    this.connection.reconnectEdgeId = edgeId;
    this.connection.reconnectEndpoint = endpoint;
    this.onReconnectStart?.(edge, endpoint);
    return true;
  }

  /** Updates the connection while the pointer moves (absolute flow coords). */
  updateConnection(pointer: XYPosition): void {
    if (!this.connection.inProgress) {
      return;
    }

    this.connection.toX = pointer.x;
    this.connection.toY = pointer.y;

    const closest = getClosestHandle(pointer, this.connectionRadius, this.nodeLookup, {
      nodeId: this.connection.fromNodeId,
      type: this.connection.fromType,
      id: this.connection.fromHandleId,
    });

    this.connection.toHandle = closest;

    if (closest === undefined) {
      this.connection.isValid = undefined;
      return;
    }

    this.connection.isValid = isConnectionValid(true, this.isHandleConnectionValid(closest));
  }

  private isHandleConnectionValid(toHandle: Handle): boolean {
    if (toHandle.isConnectable === false || toHandle.isConnectableEnd === false) {
      return false;
    }
    if (this.connectionMode === ConnectionMode.Strict &&
      toHandle.type === this.connection.fromType) {
      return false;
    }
    const candidate: Connection = this.buildConnection(toHandle);
    const connectionLike: HandleConnectionLike = {
      source: candidate.source,
      target: candidate.target,
      sourceHandle: candidate.sourceHandle,
      targetHandle: candidate.targetHandle,
    };
    if (this.connection.fromIsValidConnection?.(connectionLike) === false) {
      return false;
    }
    if (toHandle.isValidConnection?.(connectionLike) === false) {
      return false;
    }
    return this.isValidConnection?.(connectionLike) ?? true;
  }

  /**
   * Completes an active click-connection on a concrete handle. Unlike pointer
   * hit-testing this is deterministic when several handles are close together.
   */
  endConnectionAtHandle(
    nodeId: string,
    handleId: string | undefined,
    type: HandleType,
  ): Connection | undefined {
    if (!this.connection.inProgress) {
      return undefined;
    }
    const handle = getHandle(
      nodeId, type, handleId, this.nodeLookup, this.connectionMode, true,
    );
    if (handle === undefined) {
      return undefined;
    }
    this.connection.toHandle = handle;
    this.connection.toX = handle.x;
    this.connection.toY = handle.y;
    this.connection.isValid = isConnectionValid(true, this.isHandleConnectionValid(handle));
    return this.endConnection();
  }

  private buildConnection(toHandle: Handle): Connection {
    if (this.connection.fromType === HandleType.Source) {
      return {
        source: this.connection.fromNodeId,
        target: toHandle.nodeId,
        sourceHandle: this.connection.fromHandleId,
        targetHandle: toHandle.id,
      };
    }
    // dragged from a target handle: the connection ends on a source handle
    return {
      source: toHandle.nodeId,
      target: this.connection.fromNodeId,
      sourceHandle: toHandle.id,
      targetHandle: this.connection.fromHandleId,
    };
  }

  /**
   * Ends the connection drag. Returns the Connection to add when valid,
   * and notifies the host via onConnect. Returns undefined when cancelled
   * or invalid.
   */
  endConnection(): Connection | undefined {
    if (!this.connection.inProgress) {
      return undefined;
    }

    const reconnectEdgeId = this.connection.reconnectEdgeId;
    const reconnectEndpoint = this.connection.reconnectEndpoint;
    const oldEdge = reconnectEdgeId === undefined ? undefined : this.edgeLookup.get(reconnectEdgeId);
    let result: Connection | undefined = undefined;

    if (this.connection.isValid === true && this.connection.toHandle !== undefined) {
      const connection = this.buildConnection(this.connection.toHandle);
      if (connection.source && connection.target) {
        result = connection;
        if (oldEdge !== undefined && reconnectEndpoint !== undefined) {
          // Preserve the existing id internally so keyed ArkUI edge components
          // and their animation state remain stable.
          this.setEdges(reconnectEdge(oldEdge, connection, this.edges, {
            shouldReplaceId: false,
            onError: this.onError,
          }));
          this.onReconnect?.(oldEdge, connection);
        } else {
          this.onConnect?.(connection);
        }
      }
    }

    this.connection.reset();
    if (oldEdge !== undefined && reconnectEndpoint !== undefined) {
      this.onReconnectEnd?.(oldEdge, reconnectEndpoint, result !== undefined);
    } else {
      this.onConnectEnd?.(result);
    }
    return result;
  }

  cancelConnection(): void {
    if (!this.connection.inProgress) {
      return;
    }
    const reconnectEdgeId = this.connection.reconnectEdgeId;
    const reconnectEndpoint = this.connection.reconnectEndpoint;
    const oldEdge = reconnectEdgeId === undefined ? undefined : this.edgeLookup.get(reconnectEdgeId);
    this.connection.reset();
    if (oldEdge !== undefined && reconnectEndpoint !== undefined) {
      this.onReconnectEnd?.(oldEdge, reconnectEndpoint, false);
    } else {
      this.onConnectEnd?.(undefined);
    }
  }

  /** Screen point (vp) -> flow point using the current viewport. */
  screenToFlowPosition(point: XYPosition): XYPosition {
    return pointToRendererPoint(point, this.viewport.transform);
  }

  /** Flow point -> screen point relative to the HmFlow canvas. */
  flowToScreenPosition(point: XYPosition): XYPosition {
    return rendererPointToPoint(point, this.viewport.transform);
  }
}
