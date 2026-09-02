/**
 * Ported from @xyflow/system: types/nodes.ts
 *
 * ArkTS adaptations:
 * - NodeBase<NodeData extends Record<string, unknown>> -> FlowNode<T extends FlowNodeData>
 *   (ArkTS forbids any/unknown; users declare an explicit data interface)
 * - NodeBase is an interface (not class) so users can create nodes with object literals
 * - extent?: 'parent' | CoordinateExtent | null -> extentType enum + extent field
 * - measured inline literal -> NodeMeasured interface
 * - InternalNodeBase (Omit + internals) -> @ObservedV2 class InternalNode wrapping the user node
 */

import { CoordinateExtent, NodeOrigin, Position, XYPosition } from './general';
import { Handle } from './handle';

/** Base interface for user-defined node data. Extend this with your own fields. */
export interface FlowNodeData {
}

/** Which boundary constrains a node's movement. */
export enum NodeExtentType {
  /** No constraint (or constrained by the flow-level nodeExtent). */
  None = 'none',
  /** Constrained to the parent node's bounds (sub-flow, not in MVP). */
  Parent = 'parent',
  /** Constrained to an explicit coordinate extent. */
  Coordinate = 'coordinate',
}

export interface NodeMeasured {
  width?: number;
  height?: number;
}

/** Handle bound to a node, declared by the user (x/y/width/height filled by measurement). */
export interface NodeHandle {
  id?: string;
  x: number;
  y: number;
  width?: number;
  height?: number;
  position: Position;
  type: string;
}

/**
 * Framework independent node data structure, user-facing.
 * Create with object literals.
 */
export interface FlowNode<T extends FlowNodeData> {
  /** Unique id of a node. */
  id: string;
  /** Position of a node on the pane. */
  position: XYPosition;
  /** Arbitrary data passed to a node. */
  data: T;
  /** Type of node defined in nodeTypes. */
  type?: string;
  sourcePosition?: Position;
  targetPosition?: Position;
  hidden?: boolean;
  selected?: boolean;
  dragging?: boolean;
  draggable?: boolean;
  selectable?: boolean;
  connectable?: boolean;
  resizable?: boolean;
  deletable?: boolean;
  width?: number;
  height?: number;
  initialWidth?: number;
  initialHeight?: number;
  /** Parent node id. Child positions are relative to the parent's top-left. */
  parentId?: string;
  zIndex?: number;
  extentType?: NodeExtentType;
  extent?: CoordinateExtent;
  /** Expand the parent when this node is moved beyond its bounds. */
  expandParent?: boolean;
  origin?: NodeOrigin;
  handles?: NodeHandle[];
  measured?: NodeMeasured;
  /** Spoken label used by ArkUI accessibility services. */
  ariaLabel?: string;
  focusable?: boolean;
}

export interface NodeHandleBounds {
  source?: Handle[];
  target?: Handle[];
}

export interface NodeBounds {
  x: number;
  y: number;
  width?: number;
  height?: number;
}

export type NodeLookup = Map<string, InternalNode>;

/** Immutable geometry captured at the beginning of one node-drag transaction. */
export interface NodeDragSnapshot {
  id: string;
  position: XYPosition;
  positionAbsolute: XYPosition;
  width: number;
  height: number;
  extentType: NodeExtentType;
  extent?: CoordinateExtent;
}

/**
 * Internal runtime node. Wraps the user node with measured dimensions,
 * absolute position and handle bounds.
 *
 * @ObservedV2 so @Trace fields give property-level UI refresh
 * (dragging one node only re-renders that node and affected edges).
 */
@ObservedV2
export class InternalNode {
  /** The original node object provided by the user. */
  userNode: FlowNode<FlowNodeData>;

  id: string;
  type?: string;
  @Trace position: XYPosition;
  @Trace measured: NodeMeasured;
  @Trace hidden: boolean;
  @Trace selected: boolean;
  @Trace dragging: boolean;
  @Trace resizing: boolean = false;
  draggable: boolean;
  selectable: boolean;
  connectable: boolean;
  resizable: boolean;
  deletable: boolean;
  zIndex: number;
  width?: number;
  height?: number;
  initialWidth?: number;
  initialHeight?: number;
  sourcePosition?: Position;
  targetPosition?: Position;
  parentId?: string;
  extentType: NodeExtentType;
  extent?: CoordinateExtent;
  expandParent: boolean;
  origin?: NodeOrigin;
  ariaLabel?: string;
  focusable: boolean;
  /** Top-left absolute position in flow coordinates after resolving parents and origin. */
  @Trace positionAbsolute: XYPosition;
  /** z computed from selection/parent ordering. */
  @Trace z: number = 0;
  handleBounds?: NodeHandleBounds;

  constructor(userNode: FlowNode<FlowNodeData>) {
    this.userNode = userNode;
    this.id = userNode.id;
    this.type = userNode.type;
    this.position = { x: userNode.position.x, y: userNode.position.y };
    this.positionAbsolute = { x: userNode.position.x, y: userNode.position.y };
    this.measured = {
      width: userNode.measured?.width,
      height: userNode.measured?.height,
    };
    this.hidden = userNode.hidden ?? false;
    this.selected = userNode.selected ?? false;
    this.dragging = userNode.dragging ?? false;
    this.draggable = userNode.draggable ?? true;
    this.selectable = userNode.selectable ?? true;
    this.connectable = userNode.connectable ?? true;
    this.resizable = userNode.resizable ?? true;
    this.deletable = userNode.deletable ?? true;
    this.zIndex = userNode.zIndex ?? 0;
    this.width = userNode.width;
    this.height = userNode.height;
    this.initialWidth = userNode.initialWidth;
    this.initialHeight = userNode.initialHeight;
    this.sourcePosition = userNode.sourcePosition;
    this.targetPosition = userNode.targetPosition;
    this.parentId = userNode.parentId;
    this.extentType = userNode.extentType ?? NodeExtentType.None;
    this.extent = userNode.extent;
    this.expandParent = userNode.expandParent ?? false;
    this.origin = userNode.origin;
    this.ariaLabel = userNode.ariaLabel;
    this.focusable = userNode.focusable ?? true;
  }

  /** Effective width: measured > declared > initial > 0. */
  get dimensionWidth(): number {
    return this.measured.width ?? this.width ?? this.initialWidth ?? 0;
  }

  /**
   * Syncs declared fields from a new user node object (controlled mode).
   * Measured size and handle bounds are preserved.
   */
  syncFromUser(userNode: FlowNode<FlowNodeData>): void {
    this.userNode = userNode;
    this.type = userNode.type;
    this.position = { x: userNode.position.x, y: userNode.position.y };
    this.positionAbsolute = { x: userNode.position.x, y: userNode.position.y };
    this.hidden = userNode.hidden ?? false;
    this.selected = userNode.selected ?? false;
    this.dragging = userNode.dragging ?? false;
    this.draggable = userNode.draggable ?? true;
    this.selectable = userNode.selectable ?? true;
    this.connectable = userNode.connectable ?? true;
    this.resizable = userNode.resizable ?? true;
    this.deletable = userNode.deletable ?? true;
    this.zIndex = userNode.zIndex ?? 0;
    this.width = userNode.width;
    this.height = userNode.height;
    this.initialWidth = userNode.initialWidth;
    this.initialHeight = userNode.initialHeight;
    this.sourcePosition = userNode.sourcePosition;
    this.targetPosition = userNode.targetPosition;
    this.parentId = userNode.parentId;
    this.extentType = userNode.extentType ?? NodeExtentType.None;
    this.extent = userNode.extent;
    this.expandParent = userNode.expandParent ?? false;
    this.origin = userNode.origin;
    this.ariaLabel = userNode.ariaLabel;
    this.focusable = userNode.focusable ?? true;
  }

  /** Effective height: measured > declared > initial > 0. */
  get dimensionHeight(): number {
    return this.measured.height ?? this.height ?? this.initialHeight ?? 0;
  }

  get hasDimensions(): boolean {
    return (this.measured.width ?? this.width ?? this.initialWidth) !== undefined &&
      (this.measured.height ?? this.height ?? this.initialHeight) !== undefined;
  }
}
