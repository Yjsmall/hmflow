import { Connection, XYPosition } from './general';
import { FlowEdge, FlowEdgeData } from './edge';
import { FlowNode, FlowNodeData } from './node';
import { HandleType, OnConnectStartParams } from './handle';

/** Platform-neutral event payloads used by HmFlow and FlowStore. */
export interface FlowSelection {
  nodes: FlowNode<FlowNodeData>[];
  edges: FlowEdge<FlowEdgeData>[];
}

export interface FlowDeleteResult {
  nodes: FlowNode<FlowNodeData>[];
  edges: FlowEdge<FlowEdgeData>[];
}

export type OnNodeDrag = (
  node: FlowNode<FlowNodeData>,
  nodes: FlowNode<FlowNodeData>[],
) => void;

export type OnNodeClick = (node: FlowNode<FlowNodeData>) => void;
export type OnEdgeClick = (edge: FlowEdge<FlowEdgeData>) => void;
/** Flow-space position of a pane tap. */
export type OnPaneClick = (position: XYPosition) => void;
export type OnSelectionDrag = (nodes: FlowNode<FlowNodeData>[]) => void;

export type OnSelectionChange = (selection: FlowSelection) => void;
export type OnSelectionStart = () => void;
export type OnSelectionEnd = (selection: FlowSelection) => void;

export type OnConnectStart = (params: OnConnectStartParams) => void;
export type OnConnectEnd = (connection: Connection | undefined) => void;

export type OnNodesDelete = (nodes: FlowNode<FlowNodeData>[]) => void;
export type OnEdgesDelete = (edges: FlowEdge<FlowEdgeData>[]) => void;
export type OnDelete = (result: FlowDeleteResult) => void;
export type OnBeforeDelete = (result: FlowDeleteResult) => boolean;

/** Re-export-friendly endpoint payload for consumers implementing combined events. */
export interface ReconnectEndpoint {
  edgeId: string;
  handleType: HandleType;
}
