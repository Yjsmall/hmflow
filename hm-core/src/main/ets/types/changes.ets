/**
 * Ported from @xyflow/system: types/changes.ts
 *
 * ArkTS adaptations:
 * - Discriminated unions with string literal tags ('position', 'select', ...)
 *   are not supported in ArkTS -> NodeChangeType / EdgeChangeType enums.
 * - Each change variant is an independent interface; consumers switch on
 *   `change.type` and cast with `as`.
 */

import { Dimensions, XYPosition } from './general';
import { FlowNode, FlowNodeData } from './node';
import { FlowEdge, FlowEdgeData } from './edge';

export enum NodeChangeType {
  Dimensions = 'dimensions',
  Position = 'position',
  Select = 'select',
  Remove = 'remove',
  Add = 'add',
  Replace = 'replace',
}

export interface NodeDimensionChange {
  id: string;
  type: NodeChangeType;
  dimensions?: Dimensions;
  /** True while the node is being resized via a resizer UI. */
  resizing?: boolean;
  /** If true, set width/height attributes instead of just measured dimensions. */
  setAttributes?: boolean;
}

export interface NodePositionChange {
  id: string;
  type: NodeChangeType;
  position?: XYPosition;
  positionAbsolute?: XYPosition;
  dragging?: boolean;
}

export interface NodeSelectionChange {
  id: string;
  type: NodeChangeType;
  selected: boolean;
}

export interface NodeRemoveChange {
  id: string;
  type: NodeChangeType;
}

export interface NodeAddChange<T extends FlowNodeData> {
  item: FlowNode<T>;
  type: NodeChangeType;
  index?: number;
}

export interface NodeReplaceChange<T extends FlowNodeData> {
  id: string;
  item: FlowNode<T>;
  type: NodeChangeType;
}

export type NodeChange<T extends FlowNodeData> =
  NodeDimensionChange | NodePositionChange | NodeSelectionChange |
  NodeRemoveChange | NodeAddChange<T> | NodeReplaceChange<T>;

export enum EdgeChangeType {
  Select = 'select',
  Remove = 'remove',
  Add = 'add',
  Replace = 'replace',
}

export interface EdgeSelectionChange {
  id: string;
  type: EdgeChangeType;
  selected: boolean;
}

export interface EdgeRemoveChange {
  id: string;
  type: EdgeChangeType;
}

export interface EdgeAddChange<T extends FlowEdgeData> {
  item: FlowEdge<T>;
  type: EdgeChangeType;
  index?: number;
}

export interface EdgeReplaceChange<T extends FlowEdgeData> {
  id: string;
  item: FlowEdge<T>;
  type: EdgeChangeType;
}

export type EdgeChange<T extends FlowEdgeData> =
  EdgeSelectionChange | EdgeRemoveChange | EdgeAddChange<T> | EdgeReplaceChange<T>;

export type OnNodesChange = (changes: NodeChange<FlowNodeData>[]) => void;
export type OnEdgesChange = (changes: EdgeChange<FlowEdgeData>[]) => void;
