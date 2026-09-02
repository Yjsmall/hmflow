import { EdgeMarker, EdgePathItem, MarkerType } from '../../types/edge';
import { Position, XYPosition } from '../../types/general';

function directionForPosition(position: Position): XYPosition {
  switch (position) {
    case Position.Left:
      return { x: -1, y: 0 };
    case Position.Right:
      return { x: 1, y: 0 };
    case Position.Top:
      return { x: 0, y: -1 };
    default:
      return { x: 0, y: 1 };
  }
}

function normalizeDirection(direction: XYPosition): XYPosition {
  const length = Math.hypot(direction.x, direction.y);
  return length > 0
    ? { x: direction.x / length, y: direction.y / length }
    : { x: 1, y: 0 };
}

function fixedOrientDirection(orient: string | undefined): XYPosition | undefined {
  if (orient === undefined || orient === 'auto' || orient === 'auto-start-reverse') {
    return undefined;
  }
  const value = orient.endsWith('deg')
    ? orient.substring(0, orient.length - 3)
    : orient;
  const degrees = Number(value);
  if (!Number.isFinite(degrees)) {
    return undefined;
  }
  const radians = degrees * Math.PI / 180;
  return { x: Math.cos(radians), y: Math.sin(radians) };
}

function markerDirection(
  item: EdgePathItem,
  marker: EdgeMarker,
  atStart: boolean,
): XYPosition {
  const fixed = fixedOrientDirection(marker.orient);
  if (fixed !== undefined) {
    return fixed;
  }

  let direction: XYPosition;
  if (item.type === 'straight') {
    direction = normalizeDirection({
      x: item.targetX - item.sourceX,
      y: item.targetY - item.sourceY,
    });
  } else if (atStart) {
    direction = directionForPosition(item.sourcePosition);
  } else {
    const targetDirection = directionForPosition(item.targetPosition);
    direction = { x: -targetDirection.x, y: -targetDirection.y };
  }

  if (atStart && (marker.orient ?? 'auto-start-reverse') === 'auto-start-reverse') {
    return { x: -direction.x, y: -direction.y };
  }
  return direction;
}

/** Builds the marker path in flow coordinates using SVG marker scale/orient rules. */
export function getEdgeMarkerCommands(
  item: EdgePathItem,
  marker: EdgeMarker,
  atStart: boolean,
  edgeStrokeWidth: number,
): string {
  const anchorX = atStart ? item.sourceX : item.targetX;
  const anchorY = atStart ? item.sourceY : item.targetY;
  const direction = markerDirection(item, marker, atStart);
  const markerScale = marker.markerUnits === 'userSpaceOnUse' ? 1 : edgeStrokeWidth;
  const width = (marker.width ?? 12.5) * markerScale;
  const height = (marker.height ?? 12.5) * markerScale;
  const length = width * 0.4;
  const halfHeight = height * 0.32;
  const baseX = anchorX - direction.x * length;
  const baseY = anchorY - direction.y * length;
  const normalX = -direction.y;
  const normalY = direction.x;
  const firstX = baseX + normalX * halfHeight;
  const firstY = baseY + normalY * halfHeight;
  const secondX = baseX - normalX * halfHeight;
  const secondY = baseY - normalY * halfHeight;
  const close = marker.type === MarkerType.ArrowClosed ? ' Z' : '';
  return `M ${firstX},${firstY} L ${anchorX},${anchorY} L ${secondX},${secondY}${close}`;
}
