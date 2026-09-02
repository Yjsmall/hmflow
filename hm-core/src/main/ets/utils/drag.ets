/** Framework-independent multi-node drag geometry ported from XYDrag. */

import { CoordinateExtent, Rect, SnapGrid, XYPosition } from '../types/general';
import { NodeDragSnapshot, NodeExtentType } from '../types/node';
import { snapPosition } from './transform';

/**
 * Uses the first drag item as the grid reference so every selected node gets
 * exactly the same snap correction and their relative spacing is preserved.
 */
export function calculateMultiDragSnapOffset(
  snapshots: Map<string, NodeDragSnapshot>,
  delta: XYPosition,
  snapGrid: SnapGrid,
): XYPosition {
  const references: NodeDragSnapshot[] = [];
  snapshots.forEach((snapshot: NodeDragSnapshot) => references.push(snapshot));
  if (references.length === 0) {
    return { x: 0, y: 0 };
  }
  const reference: NodeDragSnapshot = references[0];

  const position: XYPosition = {
    x: reference.position.x + delta.x,
    y: reference.position.y + delta.y,
  };
  const snapped = snapPosition(position, snapGrid);
  return { x: snapped.x - position.x, y: snapped.y - position.y };
}

/** Bounding rectangle of the drag roots at gesture start. */
export function getDragSnapshotBounds(
  snapshots: Map<string, NodeDragSnapshot>,
): Rect {
  let minX = Number.POSITIVE_INFINITY;
  let minY = Number.POSITIVE_INFINITY;
  let maxX = Number.NEGATIVE_INFINITY;
  let maxY = Number.NEGATIVE_INFINITY;
  snapshots.forEach((snapshot: NodeDragSnapshot) => {
    minX = Math.min(minX, snapshot.positionAbsolute.x);
    minY = Math.min(minY, snapshot.positionAbsolute.y);
    maxX = Math.max(maxX, snapshot.positionAbsolute.x + snapshot.width);
    maxY = Math.max(maxY, snapshot.positionAbsolute.y + snapshot.height);
  });
  if (minX === Number.POSITIVE_INFINITY) {
    return { x: 0, y: 0, width: 0, height: 0 };
  }
  return { x: minX, y: minY, width: maxX - minX, height: maxY - minY };
}

/**
 * Produces the per-node global extent used by XYDrag for a multi-selection.
 * Clamping any item against this extent constrains the selection as one box.
 */
export function getMultiDragNodeExtent(
  snapshot: NodeDragSnapshot,
  selectionBounds: Rect,
  nodeExtent: CoordinateExtent,
): CoordinateExtent | undefined {
  if (snapshot.extent !== undefined || snapshot.extentType !== NodeExtentType.None) {
    return undefined;
  }
  return {
    minX: snapshot.positionAbsolute.x - selectionBounds.x + nodeExtent.minX,
    minY: snapshot.positionAbsolute.y - selectionBounds.y + nodeExtent.minY,
    maxX: snapshot.positionAbsolute.x + snapshot.width -
      (selectionBounds.x + selectionBounds.width) + nodeExtent.maxX,
    maxY: snapshot.positionAbsolute.y + snapshot.height -
      (selectionBounds.y + selectionBounds.height) + nodeExtent.maxY,
  };
}
