/**
 * Ported from @xyflow/system: utils/connections.ts + xyhandle/utils.ts (pure parts)
 *
 * The handle hit-testing no longer goes through document.querySelector —
 * it reads InternalNode.handleBounds, which the HandleRegistry in hm-flow
 * keeps up to date via onAreaChange.
 */

import { ConnectionMode, HandleConnection, Rect, XYPosition } from '../types/general';
import { Handle, HandleType } from '../types/handle';
import { InternalNode, NodeLookup } from '../types/node';
import { getOverlappingArea, internalNodeToRect } from './transform';
import { getHandlePosition } from './edges/positions';

/** Handle reference used when starting a connection. */
export interface FromHandleRef {
  nodeId: string;
  type: HandleType;
  id?: string;
}

/*
 * This distance is used for the area around the user pointer
 * while doing a connection for finding the closest nodes.
 */
const ADDITIONAL_DISTANCE = 250;

function getNodesWithinDistance(
  position: XYPosition,
  nodeLookup: NodeLookup,
  distance: number,
): InternalNode[] {
  const nodes: InternalNode[] = [];
  const rect: Rect = {
    x: position.x - distance,
    y: position.y - distance,
    width: distance * 2,
    height: distance * 2,
  };

  nodeLookup.forEach((node: InternalNode) => {
    if (getOverlappingArea(rect, internalNodeToRect(node)) > 0) {
      nodes.push(node);
    }
  });

  return nodes;
}

/**
 * Finds the handle closest to `position` within `connectionRadius`
 * (flow coordinates). Prefers the opposite handle type on ties.
 * Was xyhandle/utils.ts getClosestHandle.
 */
export function getClosestHandle(
  position: XYPosition,
  connectionRadius: number,
  nodeLookup: NodeLookup,
  fromHandle: FromHandleRef,
): Handle | undefined {
  let closestHandles: Handle[] = [];
  let minDistance = Number.POSITIVE_INFINITY;

  const closeNodes = getNodesWithinDistance(
    position, nodeLookup, connectionRadius + ADDITIONAL_DISTANCE,
  );

  closeNodes.forEach((node: InternalNode) => {
    const allHandles: Handle[] =
      (node.handleBounds?.source ?? []).concat(node.handleBounds?.target ?? []);

    allHandles.forEach((handle: Handle) => {
      if (handle.isConnectable === false || handle.isConnectableEnd === false) {
        return;
      }
      // skip the handle the connection started from
      if (fromHandle.nodeId === handle.nodeId &&
        fromHandle.type === handle.type &&
        fromHandle.id === handle.id) {
        return;
      }

      // absolute position of the handle
      const abs = getHandlePosition(node, handle, handle.position, true);

      const distance = Math.sqrt(Math.pow(abs.x - position.x, 2) + Math.pow(abs.y - position.y, 2));
      if (distance > connectionRadius) {
        return;
      }

      const absHandle: Handle = {
        id: handle.id,
        nodeId: handle.nodeId,
        x: abs.x,
        y: abs.y,
        position: handle.position,
        type: handle.type,
        width: handle.width,
        height: handle.height,
        isConnectable: handle.isConnectable,
        isConnectableStart: handle.isConnectableStart,
        isConnectableEnd: handle.isConnectableEnd,
        isValidConnection: handle.isValidConnection,
      };

      if (distance < minDistance) {
        closestHandles = [absHandle];
        minDistance = distance;
      } else if (distance === minDistance) {
        // when multiple handles are on the same distance we collect all of them
        closestHandles.push(absHandle);
      }
    });
  });

  if (closestHandles.length === 0) {
    return undefined;
  }
  // when multiple handles overlay each other we prefer the opposite handle
  if (closestHandles.length > 1) {
    const oppositeType = fromHandle.type === HandleType.Source ? HandleType.Target : HandleType.Source;
    return closestHandles.find((handle: Handle) => handle.type === oppositeType) ?? closestHandles[0];
  }

  return closestHandles[0];
}

/**
 * Resolves a handle on a node by id (first handle when no id given).
 * Was xyhandle/utils.ts getHandle.
 */
export function getHandle(
  nodeId: string,
  handleType: HandleType,
  handleId: string | undefined,
  nodeLookup: NodeLookup,
  connectionMode: ConnectionMode,
  withAbsolutePosition: boolean = false,
): Handle | undefined {
  const node = nodeLookup.get(nodeId);
  if (!node) {
    return undefined;
  }

  const handles: Handle[] = connectionMode === ConnectionMode.Strict
    ? (handleType === HandleType.Source
      ? (node.handleBounds?.source ?? [])
      : (node.handleBounds?.target ?? []))
    : (node.handleBounds?.source ?? []).concat(node.handleBounds?.target ?? []);

  const handle = (handleId !== undefined
    ? handles.find((h: Handle) => h.id === handleId)
    : handles[0]);

  if (!handle) {
    return undefined;
  }

  if (!withAbsolutePosition) {
    return handle;
  }

  const abs = getHandlePosition(node, handle, handle.position, true);
  return {
    id: handle.id,
    nodeId: handle.nodeId,
    x: abs.x,
    y: abs.y,
    position: handle.position,
    type: handle.type,
    width: handle.width,
    height: handle.height,
    isConnectable: handle.isConnectable,
    isConnectableStart: handle.isConnectableStart,
    isConnectableEnd: handle.isConnectableEnd,
    isValidConnection: handle.isValidConnection,
  };
}

/**
 * A connection is valid when the target handle passes validation;
 * invalid (but visible) when only inside the connection radius.
 */
export function isConnectionValid(
  isInsideConnectionRadius: boolean,
  isHandleValid: boolean,
): boolean | undefined {
  if (isHandleValid) {
    return true;
  }
  if (isInsideConnectionRadius) {
    return false;
  }
  return undefined;
}

export function areConnectionMapsEqual(
  a: Map<string, HandleConnection> | undefined,
  b: Map<string, HandleConnection> | undefined,
): boolean {
  if (!a && !b) {
    return true;
  }

  if (!a || !b || a.size !== b.size) {
    return false;
  }

  let equal = true;
  a.forEach((_value: HandleConnection, key: string) => {
    if (!b.has(key)) {
      equal = false;
    }
  });

  return equal;
}

/** Calls `cb` for all connections in `a` that are not in `b`. */
export function handleConnectionChange(
  a: Map<string, HandleConnection>,
  b: Map<string, HandleConnection>,
  cb?: (diff: HandleConnection[]) => void,
): void {
  if (!cb) {
    return;
  }

  const diff: HandleConnection[] = [];

  a.forEach((connection: HandleConnection, key: string) => {
    if (!b.has(key)) {
      diff.push(connection);
    }
  });

  if (diff.length > 0) {
    cb(diff);
  }
}

export function getConnectionStatus(isValid: boolean | undefined): string | undefined {
  if (isValid === undefined) {
    return undefined;
  }
  return isValid ? 'valid' : 'invalid';
}
