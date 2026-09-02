/**
 * Ported from @xyflow/system: types/edges.ts
 *
 * ArkTS adaptations:
 * - EdgeBase<EdgeData extends Record<string, unknown>> -> FlowEdge<T extends FlowEdgeData>
 * - EdgeMarkerType retains the source's string shortcut while EdgePathItem
 *   stores a normalized EdgeMarker for ArkUI rendering
 */

import { Connection, Position } from './general';
import { HandleType } from './handle';

/** Base interface for user-defined edge data. Extend this with your own fields. */
export interface FlowEdgeData {
}

export interface SmoothStepPathOptions {
  offset?: number;
  borderRadius?: number;
  stepPosition?: number;
}

export interface StepPathOptions {
  offset?: number;
}

export interface BezierPathOptions {
  curvature?: number;
}

/** Unified ArkTS-friendly path options for all built-in edge variants. */
export interface EdgePathOptions {
  curvature?: number;
  offset?: number;
  borderRadius?: number;
  stepPosition?: number;
}

export interface EdgeStyle {
  strokeColor?: string;
  strokeWidth?: number;
  selectedStrokeColor?: string;
  selectedStrokeWidth?: number;
  dashLength?: number;
  dashGap?: number;
}

export interface EdgeLabelStyle {
  fontColor?: string;
  fontSize?: number;
  backgroundColor?: string;
  paddingHorizontal?: number;
  paddingVertical?: number;
  borderRadius?: number;
}

export enum ConnectionLineType {
  Bezier = 'default',
  Straight = 'straight',
  Step = 'step',
  SmoothStep = 'smoothstep',
  SimpleBezier = 'simplebezier',
}

export enum MarkerType {
  Arrow = 'arrow',
  ArrowClosed = 'arrowclosed',
}

export interface EdgeMarker {
  type: string;
  color?: string;
  width?: number;
  height?: number;
  markerUnits?: string;
  orient?: string;
  strokeWidth?: number;
}

/** Built-in marker shortcut or a fully configured marker. */
export type EdgeMarkerType = string | EdgeMarker;

/** Defaults applied when an edge omits the corresponding property. */
export interface DefaultEdgeOptions {
  type?: string;
  animated?: boolean;
  hidden?: boolean;
  deletable?: boolean;
  selectable?: boolean;
  reconnectable?: boolean | HandleType;
  label?: string;
  labelStyle?: EdgeLabelStyle;
  style?: EdgeStyle;
  pathOptions?: EdgePathOptions;
  data?: FlowEdgeData;
  markerStart?: EdgeMarkerType;
  markerEnd?: EdgeMarkerType;
  zIndex?: number;
  interactionWidth?: number;
  ariaLabel?: string;
  focusable?: boolean;
}

export interface EdgePosition {
  sourceX: number;
  sourceY: number;
  targetX: number;
  targetY: number;
  sourcePosition: Position;
  targetPosition: Position;
}

/**
 * Framework independent edge data structure, user-facing.
 * Create with object literals.
 */
export interface FlowEdge<T extends FlowEdgeData> {
  /** Unique id of an edge. */
  id: string;
  /** Type of edge defined in edgeTypes. */
  type?: string;
  /** Id of source node. */
  source: string;
  /** Id of target node. */
  target: string;
  /** Id of source handle, only needed if there are multiple handles per node. */
  sourceHandle?: string;
  /** Id of target handle, only needed if there are multiple handles per node. */
  targetHandle?: string;
  animated?: boolean;
  hidden?: boolean;
  deletable?: boolean;
  selectable?: boolean;
  /** Whether source/target endpoints can be dragged to a different handle. */
  reconnectable?: boolean | HandleType;
  /** Text rendered at the path's computed label position. */
  label?: string;
  labelStyle?: EdgeLabelStyle;
  style?: EdgeStyle;
  pathOptions?: EdgePathOptions;
  /** Arbitrary data passed to an edge. */
  data?: T;
  selected?: boolean;
  markerStart?: EdgeMarkerType;
  markerEnd?: EdgeMarkerType;
  zIndex?: number;
  /** Width of the invisible tap area around the edge path. */
  interactionWidth?: number;
  /** Spoken label used by ArkUI accessibility services. */
  ariaLabel?: string;
  focusable?: boolean;
}

/**
 * A fully resolved edge path ready for rendering.
 * `d` is an SVG path string consumable by ArkUI Path.commands().
 */
export class EdgePathItem {
  id: string;
  d: string;
  labelX: number;
  labelY: number;
  label?: string;
  selected: boolean;
  animated: boolean;
  selectable: boolean;
  reconnectable: boolean;
  sourceReconnectable: boolean;
  targetReconnectable: boolean;
  interactionWidth: number;
  type?: string;
  source: string;
  target: string;
  sourceHandle?: string;
  targetHandle?: string;
  sourceX: number;
  sourceY: number;
  targetX: number;
  targetY: number;
  sourcePosition: Position;
  targetPosition: Position;
  markerStart?: EdgeMarker;
  markerEnd?: EdgeMarker;
  style?: EdgeStyle;
  labelStyle?: EdgeLabelStyle;
  /** Business data forwarded to custom edge builders. */
  data?: FlowEdgeData;
  /** Store revision used to invalidate immutable ArkUI edge projections. */
  renderRevision: number;
  zIndex: number;
  ariaLabel?: string;
  focusable: boolean;

  constructor(id: string, d: string, labelX: number, labelY: number,
    selected: boolean, animated: boolean, selectable: boolean, reconnectable: boolean,
    interactionWidth: number, source: string, target: string,
    sourceHandle: string | undefined, targetHandle: string | undefined,
    sourceX: number, sourceY: number, targetX: number, targetY: number,
    sourcePosition: Position, targetPosition: Position, type?: string,
    label?: string, markerStart?: EdgeMarker, markerEnd?: EdgeMarker,
    style?: EdgeStyle, labelStyle?: EdgeLabelStyle, zIndex: number = 0,
    ariaLabel?: string, focusable: boolean = true, data?: FlowEdgeData,
    renderRevision: number = 0,
    sourceReconnectable: boolean = reconnectable,
    targetReconnectable: boolean = reconnectable) {
    this.id = id;
    this.d = d;
    this.labelX = labelX;
    this.labelY = labelY;
    this.label = label;
    this.selected = selected;
    this.animated = animated;
    this.selectable = selectable;
    this.reconnectable = reconnectable;
    this.sourceReconnectable = sourceReconnectable;
    this.targetReconnectable = targetReconnectable;
    this.interactionWidth = interactionWidth;
    this.type = type;
    this.source = source;
    this.target = target;
    this.sourceHandle = sourceHandle;
    this.targetHandle = targetHandle;
    this.sourceX = sourceX;
    this.sourceY = sourceY;
    this.targetX = targetX;
    this.targetY = targetY;
    this.sourcePosition = sourcePosition;
    this.targetPosition = targetPosition;
    this.markerStart = markerStart;
    this.markerEnd = markerEnd;
    this.style = style;
    this.labelStyle = labelStyle;
    this.data = data;
    this.renderRevision = renderRevision;
    this.zIndex = zIndex;
    this.ariaLabel = ariaLabel;
    this.focusable = focusable;
  }
}

export type EdgeLookup<T extends FlowEdgeData> = Map<string, FlowEdge<T>>;

export type OnReconnect = (
  oldEdge: FlowEdge<FlowEdgeData>,
  newConnection: Connection,
) => void;

export type OnReconnectStart = (
  edge: FlowEdge<FlowEdgeData>,
  endpoint: HandleType,
) => void;

export type OnReconnectEnd = (
  edge: FlowEdge<FlowEdgeData>,
  endpoint: HandleType,
  successful: boolean,
) => void;
