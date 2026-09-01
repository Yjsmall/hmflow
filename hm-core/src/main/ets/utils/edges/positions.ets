/**
 * Ported from @xyflow/system: utils/edges/positions.ts
 *
 * Resolves where an edge attaches to its nodes (handle positions).
 * Adapted to the HandleRegistry model: handle bounds come from
 * InternalNode.handleBounds, which hm-flow keeps up to date.
 */

import { ConnectionMode, Position, XYPosition } from '../../types/general';
import { EdgePosition } from '../../types/edge';
import { Handle } from '../../types/handle';
import { InternalNode, NodeHandleBounds } from '../../types/node';

export interface GetEdgePositionParams {
  id: string;
  sourceNode: InternalNode;
  sourceHandle?: string;
  targetNode: InternalNode;
  targetHandle?: string;
  connectionMode: ConnectionMode;
  onError?: (id: string, message: string) => void;
}

function isNodeInitialized(node: InternalNode): boolean {
  return (node.handleBounds !== undefined) &&
    (node.measured.width !== undefined || node.width !== undefined || node.initialWidth !== undefined);
}

function getHandle(bounds: Handle[] | undefined, handleId?: string): Handle | undefined {
  if (!bounds || bounds.length === 0) {
    return undefined;
  }

  // if no handleId is given, we use the first handle, otherwise we check for the id
  if (handleId === undefined) {
    return bounds[0];
  }
  return bounds.find((h: Handle) => h.id === handleId);
}

/**
 * Absolute flow position of a handle's attachment point.
 * Without `center`, the point sits on the side given by `handle.position`.
 */
export function getHandlePosition(
  node: InternalNode,
  handle: Handle | undefined,
  fallbackPosition: Position = Position.Left,
  center: boolean = false,
): XYPosition {
  const x = (handle?.x ?? 0) + node.positionAbsolute.x;
  const y = (handle?.y ?? 0) + node.positionAbsolute.y;
  const width = handle?.width ?? node.dimensionWidth;
  const height = handle?.height ?? node.dimensionHeight;

  if (center) {
    return { x: x + width / 2, y: y + height / 2 };
  }

  const position = handle?.position ?? fallbackPosition;

  switch (position) {
    case Position.Top:
      return { x: x + width / 2, y };
    case Position.Right:
      return { x: x + width, y: y + height / 2 };
    case Position.Bottom:
      return { x: x + width / 2, y: y + height };
    case Position.Left:
      return { x, y: y + height / 2 };
  }
}

/** Resolves the four anchor coordinates + sides for rendering an edge. */
export function getEdgePosition(params: GetEdgePositionParams): EdgePosition | undefined {
  const sourceNode = params.sourceNode;
  const targetNode = params.targetNode;

  if (!isNodeInitialized(sourceNode) || !isNodeInitialized(targetNode)) {
    return undefined;
  }

  const sourceBounds: NodeHandleBounds | undefined = sourceNode.handleBounds;
  const targetBounds: NodeHandleBounds | undefined = targetNode.handleBounds;

  const sourceHandle = getHandle(sourceBounds?.source, params.sourceHandle);
  const targetHandle = getHandle(
    // loose mode: every handle on the target node can accept a connection
    params.connectionMode === ConnectionMode.Strict
      ? targetBounds?.target
      : (targetBounds?.target ?? []).concat(targetBounds?.source ?? []),
    params.targetHandle,
  );

  if (!sourceHandle || !targetHandle) {
    params.onError?.(
      '008',
      `[HmFlow] Couldn't create edge for ${!sourceHandle ? 'source' : 'target'} handle id: ` +
      `${!sourceHandle ? params.sourceHandle : params.targetHandle}; edge id: ${params.id}.`,
    );
    return undefined;
  }

  const sourcePosition = sourceHandle.position ?? Position.Bottom;
  const targetPosition = targetHandle.position ?? Position.Top;
  const source = getHandlePosition(sourceNode, sourceHandle, sourcePosition);
  const target = getHandlePosition(targetNode, targetHandle, targetPosition);

  return {
    sourceX: source.x,
    sourceY: source.y,
    targetX: target.x,
    targetY: target.y,
    sourcePosition,
    targetPosition,
  };
}
