/**
 * Ported from @xyflow/system: utils/edges/general.ts (pure parts)
 *
 * The tuple returns [path, labelX, labelY, offsetX, offsetY] are replaced by
 * the EdgePathResult interface (ArkTS forbids array destructuring).
 * `d` is an SVG path string, directly consumable by ArkUI Path.commands().
 */

import { Connection, Rect, Transform } from '../../types/general';
import {
  DefaultEdgeOptions, EdgeMarker, EdgeMarkerType, FlowEdge, FlowEdgeData, MarkerType,
} from '../../types/edge';
import { InternalNode } from '../../types/node';
import { boxToRect, getBoundsOfBoxes, getOverlappingArea, internalNodeToBox } from '../transform';

/** Result of an edge path computation (was a 5-element tuple). */
export interface EdgePathResult {
  d: string;
  labelX: number;
  labelY: number;
  offsetX: number;
  offsetY: number;
}

export interface EdgeCenterParams {
  sourceX: number;
  sourceY: number;
  targetX: number;
  targetY: number;
}

/** Center point + offsets for straight edges and simple smoothstep edges. */
export function getEdgeCenter(params: EdgeCenterParams): EdgePathResult {
  const xOffset = Math.abs(params.targetX - params.sourceX) / 2;
  const centerX = params.targetX < params.sourceX
    ? params.targetX + xOffset
    : params.targetX - xOffset;

  const yOffset = Math.abs(params.targetY - params.sourceY) / 2;
  const centerY = params.targetY < params.sourceY
    ? params.targetY + yOffset
    : params.targetY - yOffset;

  return { d: '', labelX: centerX, labelY: centerY, offsetX: xOffset, offsetY: yOffset };
}

/** Is the edge (bounding box of its two nodes) inside the current viewport? */
export function isEdgeVisible(
  sourceNode: InternalNode,
  targetNode: InternalNode,
  width: number,
  height: number,
  transform: Transform,
): boolean {
  const edgeBox = getBoundsOfBoxes(internalNodeToBox(sourceNode), internalNodeToBox(targetNode));

  let x2 = edgeBox.x2;
  let y2 = edgeBox.y2;
  if (edgeBox.x === x2) {
    x2 += 1;
  }
  if (edgeBox.y === y2) {
    y2 += 1;
  }

  const viewRect: Rect = {
    x: -transform.x / transform.zoom,
    y: -transform.y / transform.zoom,
    width: width / transform.zoom,
    height: height / transform.zoom,
  };

  return getOverlappingArea(viewRect, boxToRect({ x: edgeBox.x, y: edgeBox.y, x2, y2 })) > 0;
}

/**
 * Resolves an edge's stacking level against its endpoints.
 *
 * Edges connected to a child node inherit that node's z level so they can
 * render above the parent container. Selected endpoints only participate
 * when edge elevation is enabled, matching @xyflow/system.
 */
export function getElevatedEdgeZIndex(
  sourceNode: InternalNode,
  targetNode: InternalNode,
  selected: boolean,
  zIndex: number,
  elevateOnSelect: boolean,
): number {
  const edgeZ = elevateOnSelect && selected ? zIndex + 1000 : zIndex;
  const sourceZ = sourceNode.parentId !== undefined ||
    (elevateOnSelect && sourceNode.selected) ? sourceNode.z : 0;
  const targetZ = targetNode.parentId !== undefined ||
    (elevateOnSelect && targetNode.selected) ? targetNode.z : 0;
  return edgeZ + Math.max(sourceZ, targetZ);
}

/** Converts marker shortcuts into the single renderer-facing representation. */
export function normalizeEdgeMarker(
  marker: EdgeMarkerType | undefined,
  onError?: (id: string, message: string) => void,
): EdgeMarker | undefined {
  if (marker === undefined) {
    return undefined;
  }
  const resolved: EdgeMarker = typeof marker === 'string' ? { type: marker } : marker;
  if (resolved.type !== MarkerType.Arrow && resolved.type !== MarkerType.ArrowClosed) {
    onError?.('009', `[HmFlow] Marker type ${resolved.type} does not exist.`);
    return undefined;
  }
  return resolved;
}

/** Applies defaults first and edge fields second, matching React Flow's spread order. */
export function applyDefaultEdgeOptions(
  edge: FlowEdge<FlowEdgeData>,
  defaults?: DefaultEdgeOptions,
): FlowEdge<FlowEdgeData> {
  return {
    id: edge.id,
    type: edge.type ?? defaults?.type,
    source: edge.source,
    target: edge.target,
    sourceHandle: edge.sourceHandle,
    targetHandle: edge.targetHandle,
    animated: edge.animated ?? defaults?.animated,
    hidden: edge.hidden ?? defaults?.hidden,
    deletable: edge.deletable ?? defaults?.deletable,
    selectable: edge.selectable ?? defaults?.selectable,
    reconnectable: edge.reconnectable ?? defaults?.reconnectable,
    label: edge.label ?? defaults?.label,
    labelStyle: edge.labelStyle ?? defaults?.labelStyle,
    style: edge.style ?? defaults?.style,
    pathOptions: edge.pathOptions ?? defaults?.pathOptions,
    data: edge.data ?? defaults?.data,
    selected: edge.selected,
    markerStart: edge.markerStart ?? defaults?.markerStart,
    markerEnd: edge.markerEnd ?? defaults?.markerEnd,
    zIndex: edge.zIndex ?? defaults?.zIndex,
    interactionWidth: edge.interactionWidth ?? defaults?.interactionWidth,
    ariaLabel: edge.ariaLabel ?? defaults?.ariaLabel,
    focusable: edge.focusable ?? defaults?.focusable,
  };
}

/** Default edge id generator: `xy-edge__{source}{sourceHandle}-{target}{targetHandle}`. */
export function getEdgeId(connection: Connection): string {
  return `xy-edge__${connection.source}${connection.sourceHandle ?? ''}-${connection.target}${connection.targetHandle ?? ''}`;
}

function connectionExists(edge: FlowEdge<FlowEdgeData>, edges: FlowEdge<FlowEdgeData>[]): boolean {
  return edges.some((el: FlowEdge<FlowEdgeData>) =>
    el.source === edge.source &&
    el.target === edge.target &&
    (el.sourceHandle === edge.sourceHandle || (el.sourceHandle === undefined && edge.sourceHandle === undefined)) &&
    (el.targetHandle === edge.targetHandle || (el.targetHandle === undefined && edge.targetHandle === undefined))
  );
}

/**
 * Convenience util to upgrade a Connection to an edge and append it.
 * Returns the original array when the edge is invalid or already exists.
 * Was `addEdge`.
 */
export function addEdge(
  connection: Connection,
  edges: FlowEdge<FlowEdgeData>[],
  onError?: (id: string, message: string) => void,
): FlowEdge<FlowEdgeData>[] {
  if (!connection.source || !connection.target) {
    onError?.('006', '[HmFlow] Edge: source and target are required.');
    return edges;
  }

  const edge: FlowEdge<FlowEdgeData> = {
    id: getEdgeId(connection),
    source: connection.source,
    target: connection.target,
    sourceHandle: connection.sourceHandle,
    targetHandle: connection.targetHandle,
  };

  if (connectionExists(edge, edges)) {
    return edges;
  }

  return edges.concat(edge);
}

export type GetEdgeId = (connection: Connection) => string;

export interface ReconnectEdgeOptions {
  shouldReplaceId?: boolean;
  getEdgeId?: GetEdgeId;
  onError?: (id: string, message: string) => void;
}

/**
 * Replaces one edge's endpoints while retaining all visual and custom data.
 * Matches @xyflow/system reconnectEdge; IDs are regenerated by default.
 */
export function reconnectEdge(
  oldEdge: FlowEdge<FlowEdgeData>,
  newConnection: Connection,
  edges: FlowEdge<FlowEdgeData>[],
  options?: ReconnectEdgeOptions,
): FlowEdge<FlowEdgeData>[] {
  if (!newConnection.source || !newConnection.target) {
    options?.onError?.('006', '[HmFlow] Edge: source and target are required.');
    return edges;
  }
  if (!edges.some((edge: FlowEdge<FlowEdgeData>) => edge.id === oldEdge.id)) {
    options?.onError?.('007', `[HmFlow] The old edge with id=${oldEdge.id} does not exist.`);
    return edges;
  }

  const shouldReplaceId = options?.shouldReplaceId ?? true;
  const getId = options?.getEdgeId ?? getEdgeId;
  const reconnected: FlowEdge<FlowEdgeData> = {
    id: shouldReplaceId ? getId(newConnection) : oldEdge.id,
    type: oldEdge.type,
    source: newConnection.source,
    target: newConnection.target,
    sourceHandle: newConnection.sourceHandle,
    targetHandle: newConnection.targetHandle,
    animated: oldEdge.animated,
    hidden: oldEdge.hidden,
    deletable: oldEdge.deletable,
    selectable: oldEdge.selectable,
    reconnectable: oldEdge.reconnectable,
    label: oldEdge.label,
    data: oldEdge.data,
    selected: oldEdge.selected,
    markerStart: oldEdge.markerStart,
    markerEnd: oldEdge.markerEnd,
    zIndex: oldEdge.zIndex,
    interactionWidth: oldEdge.interactionWidth,
  };

  return edges
    .filter((edge: FlowEdge<FlowEdgeData>) => edge.id !== oldEdge.id)
    .concat(reconnected);
}
