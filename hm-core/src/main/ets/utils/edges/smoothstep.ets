/**
 * Ported from @xyflow/system: utils/edges/smoothstep-edge.ts
 *
 * ArkTS adaptations:
 * - Dynamic property access (dir[dirAccessor], sourceDir[dirAccessor]) is
 *   forbidden in ArkTS -> explicit Axis enum + coord() helpers.
 * - Array destructuring -> named locals.
 * - handleDirections computed-key literal -> directionForPosition() switch.
 */

import { Position, XYPosition } from '../../types/general';
import { EdgePathResult, getEdgeCenter } from './edgeGeneral';

export interface GetSmoothStepPathParams {
  /** The `x` position of the source handle. */
  sourceX: number;
  /** The `y` position of the source handle. */
  sourceY: number;
  /** The side of the source handle. @default Position.Bottom */
  sourcePosition?: Position;
  /** The `x` position of the target handle. */
  targetX: number;
  /** The `y` position of the target handle. */
  targetY: number;
  /** The side of the target handle. @default Position.Top */
  targetPosition?: Position;
  /** @default 5 */
  borderRadius?: number;
  centerX?: number;
  centerY?: number;
  /** @default 20 */
  offset?: number;
  /**
   * Controls where the bend occurs along the path.
   * 0 = at source, 1 = at target, 0.5 = midpoint. @default 0.5
   */
  stepPosition?: number;
}

enum Axis {
  X = 'x',
  Y = 'y',
}

function coord(p: XYPosition, axis: Axis): number {
  return axis === Axis.X ? p.x : p.y;
}

function withCoord(p: XYPosition, axis: Axis, value: number): XYPosition {
  return axis === Axis.X ? { x: value, y: p.y } : { x: p.x, y: value };
}

function oppositeAxis(axis: Axis): Axis {
  return axis === Axis.X ? Axis.Y : Axis.X;
}

function directionForPosition(pos: Position): XYPosition {
  switch (pos) {
    case Position.Left:
      return { x: -1, y: 0 };
    case Position.Right:
      return { x: 1, y: 0 };
    case Position.Top:
      return { x: 0, y: -1 };
    case Position.Bottom:
      return { x: 0, y: 1 };
  }
}

function getDirection(source: XYPosition, sourcePosition: Position, target: XYPosition): XYPosition {
  if (sourcePosition === Position.Left || sourcePosition === Position.Right) {
    return source.x < target.x ? { x: 1, y: 0 } : { x: -1, y: 0 };
  }
  return source.y < target.y ? { x: 0, y: 1 } : { x: 0, y: -1 };
}

function distance(a: XYPosition, b: XYPosition): number {
  return Math.sqrt(Math.pow(b.x - a.x, 2) + Math.pow(b.y - a.y, 2));
}

interface GetPointsParams {
  source: XYPosition;
  sourcePosition: Position;
  target: XYPosition;
  targetPosition: Position;
  centerX?: number;
  centerY?: number;
  offset: number;
  stepPosition: number;
}

interface GetPointsResult {
  points: XYPosition[];
  centerX: number;
  centerY: number;
  offsetX: number;
  offsetY: number;
}

/*
 * With this function we try to mimic an orthogonal edge routing behaviour.
 * It's not as good as a real orthogonal edge routing, but it's faster and
 * good enough as a default for step and smooth step edges.
 */
function getPoints(params: GetPointsParams): GetPointsResult {
  const sourceDir = directionForPosition(params.sourcePosition);
  const targetDir = directionForPosition(params.targetPosition);
  const sourceGapped: XYPosition = {
    x: params.source.x + sourceDir.x * params.offset,
    y: params.source.y + sourceDir.y * params.offset,
  };
  const targetGapped: XYPosition = {
    x: params.target.x + targetDir.x * params.offset,
    y: params.target.y + targetDir.y * params.offset,
  };
  const dir = getDirection(sourceGapped, params.sourcePosition, targetGapped);
  const dirAxis: Axis = dir.x !== 0 ? Axis.X : Axis.Y;
  const currDir = coord(dir, dirAxis);

  let points: XYPosition[] = [];
  let centerX: number = 0;
  let centerY: number = 0;
  let sourceGapOffset: XYPosition = { x: 0, y: 0 };
  let targetGapOffset: XYPosition = { x: 0, y: 0 };

  const edgeCenter = getEdgeCenter({
    sourceX: params.source.x,
    sourceY: params.source.y,
    targetX: params.target.x,
    targetY: params.target.y,
  });

  // opposite handle positions, default case
  if (coord(sourceDir, dirAxis) * coord(targetDir, dirAxis) === -1) {
    if (dirAxis === Axis.X) {
      // Primary direction is horizontal, so stepPosition affects X coordinate
      centerX = params.centerX ?? sourceGapped.x + (targetGapped.x - sourceGapped.x) * params.stepPosition;
      centerY = params.centerY ?? (sourceGapped.y + targetGapped.y) / 2;
    } else {
      // Primary direction is vertical, so stepPosition affects Y coordinate
      centerX = params.centerX ?? (sourceGapped.x + targetGapped.x) / 2;
      centerY = params.centerY ?? sourceGapped.y + (targetGapped.y - sourceGapped.y) * params.stepPosition;
    }

    /*
     *    --->
     *    |
     * >---
     */
    const verticalSplit: XYPosition[] = [
      { x: centerX, y: sourceGapped.y },
      { x: centerX, y: targetGapped.y },
    ];
    /*
     *    |
     *  ---
     *  |
     */
    const horizontalSplit: XYPosition[] = [
      { x: sourceGapped.x, y: centerY },
      { x: targetGapped.x, y: centerY },
    ];

    if (coord(sourceDir, dirAxis) === currDir) {
      points = dirAxis === Axis.X ? verticalSplit : horizontalSplit;
    } else {
      points = dirAxis === Axis.X ? horizontalSplit : verticalSplit;
    }
  } else {
    // sourceTarget takes x from source and y from target, targetSource the opposite
    const sourceTarget: XYPosition[] = [{ x: sourceGapped.x, y: targetGapped.y }];
    const targetSource: XYPosition[] = [{ x: targetGapped.x, y: sourceGapped.y }];
    // this handles edges with same handle positions
    if (dirAxis === Axis.X) {
      points = sourceDir.x === currDir ? targetSource : sourceTarget;
    } else {
      points = sourceDir.y === currDir ? sourceTarget : targetSource;
    }

    if (params.sourcePosition === params.targetPosition) {
      const diff = Math.abs(coord(params.source, dirAxis) - coord(params.target, dirAxis));

      /*
       * if an edge goes from right to right for example and the distance is less
       * than the offset, the added point and the gapped source/target overlap.
       * To avoid the weird path this causes we add a gapOffset.
       */
      if (diff <= params.offset) {
        const gapOffset = Math.min(params.offset - 1, params.offset - diff);
        if (coord(sourceDir, dirAxis) === currDir) {
          const sign = coord(sourceGapped, dirAxis) > coord(params.source, dirAxis) ? -1 : 1;
          sourceGapOffset = withCoord(sourceGapOffset, dirAxis, sign * gapOffset);
        } else {
          const sign = coord(targetGapped, dirAxis) > coord(params.target, dirAxis) ? -1 : 1;
          targetGapOffset = withCoord(targetGapOffset, dirAxis, sign * gapOffset);
        }
      }
    }

    // these are conditions for handling mixed handle positions like Right -> Bottom
    if (params.sourcePosition !== params.targetPosition) {
      const opposite = oppositeAxis(dirAxis);
      const isSameDir = coord(sourceDir, dirAxis) === coord(targetDir, opposite);
      const sourceGtTargetOppo = coord(sourceGapped, opposite) > coord(targetGapped, opposite);
      const sourceLtTargetOppo = coord(sourceGapped, opposite) < coord(targetGapped, opposite);
      const flipSourceTarget =
        (coord(sourceDir, dirAxis) === 1 &&
          ((!isSameDir && sourceGtTargetOppo) || (isSameDir && sourceLtTargetOppo))) ||
        (coord(sourceDir, dirAxis) !== 1 &&
          ((!isSameDir && sourceLtTargetOppo) || (isSameDir && sourceGtTargetOppo)));

      if (flipSourceTarget) {
        points = dirAxis === Axis.X ? sourceTarget : targetSource;
      }
    }

    const sourceGapPoint: XYPosition = {
      x: sourceGapped.x + sourceGapOffset.x,
      y: sourceGapped.y + sourceGapOffset.y,
    };
    const targetGapPoint: XYPosition = {
      x: targetGapped.x + targetGapOffset.x,
      y: targetGapped.y + targetGapOffset.y,
    };
    const maxXDistance = Math.max(
      Math.abs(sourceGapPoint.x - points[0].x), Math.abs(targetGapPoint.x - points[0].x),
    );
    const maxYDistance = Math.max(
      Math.abs(sourceGapPoint.y - points[0].y), Math.abs(targetGapPoint.y - points[0].y),
    );

    // we want to place the label on the longest segment of the edge
    if (maxXDistance >= maxYDistance) {
      centerX = (sourceGapPoint.x + targetGapPoint.x) / 2;
      centerY = points[0].y;
    } else {
      centerX = points[0].x;
      centerY = (sourceGapPoint.y + targetGapPoint.y) / 2;
    }
  }

  const gappedSource: XYPosition = {
    x: sourceGapped.x + sourceGapOffset.x,
    y: sourceGapped.y + sourceGapOffset.y,
  };
  const gappedTarget: XYPosition = {
    x: targetGapped.x + targetGapOffset.x,
    y: targetGapped.y + targetGapOffset.y,
  };

  const pathPoints: XYPosition[] = [params.source];
  // only add gapped source/target if they differ from the endpoints,
  // duplicates can cause issues with the bends
  if (gappedSource.x !== points[0].x || gappedSource.y !== points[0].y) {
    pathPoints.push(gappedSource);
  }
  points.forEach((p: XYPosition) => pathPoints.push(p));
  const lastPoint = points[points.length - 1];
  if (gappedTarget.x !== lastPoint.x || gappedTarget.y !== lastPoint.y) {
    pathPoints.push(gappedTarget);
  }
  pathPoints.push(params.target);

  return {
    points: pathPoints,
    centerX,
    centerY,
    offsetX: edgeCenter.offsetX,
    offsetY: edgeCenter.offsetY,
  };
}

function getBend(a: XYPosition, b: XYPosition, c: XYPosition, size: number): string {
  const bendSize = Math.min(distance(a, b) / 2, distance(b, c) / 2, size);
  const x = b.x;
  const y = b.y;

  // no bend
  if ((a.x === x && x === c.x) || (a.y === y && y === c.y)) {
    return `L${x} ${y}`;
  }

  // first segment is horizontal
  if (a.y === y) {
    const xDir = a.x < c.x ? -1 : 1;
    const yDir = a.y < c.y ? 1 : -1;
    return `L ${x + bendSize * xDir},${y}Q ${x},${y} ${x},${y + bendSize * yDir}`;
  }

  const xDir = a.x < c.x ? 1 : -1;
  const yDir = a.y < c.y ? -1 : 1;
  return `L ${x},${y + bendSize * yDir}Q ${x},${y} ${x + bendSize * xDir},${y}`;
}

/**
 * Stepped path between two nodes; `borderRadius` rounds the step corners.
 * `result.d` is an SVG path string for ArkUI Path.commands().
 */
export function getSmoothStepPath(params: GetSmoothStepPathParams): EdgePathResult {
  const result = getPoints({
    source: { x: params.sourceX, y: params.sourceY },
    sourcePosition: params.sourcePosition ?? Position.Bottom,
    target: { x: params.targetX, y: params.targetY },
    targetPosition: params.targetPosition ?? Position.Top,
    centerX: params.centerX,
    centerY: params.centerY,
    offset: params.offset ?? 20,
    stepPosition: params.stepPosition ?? 0.5,
  });
  const borderRadius = params.borderRadius ?? 5;
  const points = result.points;

  let path = `M${points[0].x} ${points[0].y}`;

  for (let i = 1; i < points.length - 1; i++) {
    path += getBend(points[i - 1], points[i], points[i + 1], borderRadius);
  }

  path += `L${points[points.length - 1].x} ${points[points.length - 1].y}`;

  return {
    d: path,
    labelX: result.centerX,
    labelY: result.centerY,
    offsetX: result.offsetX,
    offsetY: result.offsetY,
  };
}
