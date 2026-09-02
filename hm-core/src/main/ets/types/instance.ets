import {
  CoordinateExtent, NodeOrigin, Position, Viewport, XYPosition,
} from './general';
import {
  EdgeLabelStyle, EdgeMarkerType, EdgePathOptions, EdgeStyle, FlowEdge, FlowEdgeData,
} from './edge';
import {
  FlowNode, FlowNodeData, NodeExtentType, NodeHandle, NodeMeasured,
} from './node';
import { HandleType } from './handle';

export interface FlowSnapshot {
  nodes: FlowNode<FlowNodeData>[];
  edges: FlowEdge<FlowEdgeData>[];
  viewport: Viewport;
}

export interface DeleteElementsOptions {
  nodeIds?: string[];
  edgeIds?: string[];
}

/** Explicit replacement fields; ArkTS cannot express TypeScript Partial<Node>. */
export interface FlowNodeUpdate {
  position?: XYPosition;
  data?: FlowNodeData;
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
  parentId?: string;
  clearParent?: boolean;
  zIndex?: number;
  extentType?: NodeExtentType;
  extent?: CoordinateExtent;
  expandParent?: boolean;
  origin?: NodeOrigin;
  handles?: NodeHandle[];
  measured?: NodeMeasured;
  ariaLabel?: string;
  focusable?: boolean;
}

/** Explicit replacement fields; ArkTS cannot express TypeScript Partial<Edge>. */
export interface FlowEdgeUpdate {
  type?: string;
  source?: string;
  target?: string;
  sourceHandle?: string;
  targetHandle?: string;
  clearSourceHandle?: boolean;
  clearTargetHandle?: boolean;
  animated?: boolean;
  hidden?: boolean;
  deletable?: boolean;
  selectable?: boolean;
  reconnectable?: boolean | HandleType;
  label?: string;
  data?: FlowEdgeData;
  selected?: boolean;
  markerStart?: EdgeMarkerType;
  markerEnd?: EdgeMarkerType;
  style?: EdgeStyle;
  labelStyle?: EdgeLabelStyle;
  pathOptions?: EdgePathOptions;
  zIndex?: number;
  interactionWidth?: number;
  ariaLabel?: string;
  focusable?: boolean;
}
