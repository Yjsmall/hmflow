/**
 * Ported from @xyflow/system: utils/edges/bezier-edge.ts
 * Pure geometry — translated 1:1, only the tuple returns became EdgePathResult.
 */

import { Position } from '../../types/general';
import { EdgePathResult } from './edgeGeneral';

export interface GetBezierPathParams {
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
  /** The curvature of the bezier edge. @default 0.25 */
  curvature?: number;
}

interface ControlPoint {
  x: number;
  y: number;
}

export interface BezierCenterParams {
  sourceX: number;
  sourceY: number;
  targetX: number;
  targetY: number;
  sourceControlX: number;
  sourceControlY: number;
  targetControlX: number;
  targetControlY: number;
}

export function getBezierEdgeCenter(params: BezierCenterParams): EdgePathResult {
  /*
   * cubic bezier t=0.5 mid point, not the actual mid point, but easy to calculate
   * https://stackoverflow.com/questions/67516101
   */
  const centerX = params.sourceX * 0.125 + params.sourceControlX * 0.375 +
    params.targetControlX * 0.375 + params.targetX * 0.125;
  const centerY = params.sourceY * 0.125 + params.sourceControlY * 0.375 +
    params.targetControlY * 0.375 + params.targetY * 0.125;
  const offsetX = Math.abs(centerX - params.sourceX);
  const offsetY = Math.abs(centerY - params.sourceY);

  return { d: '', labelX: centerX, labelY: centerY, offsetX, offsetY };
}

function calculateControlOffset(distance: number, curvature: number): number {
  if (distance >= 0) {
    return 0.5 * distance;
  }

  return curvature * 25 * Math.sqrt(-distance);
}

function getControlWithCurvature(
  pos: Position, x1: number, y1: number, x2: number, y2: number, c: number,
): ControlPoint {
  switch (pos) {
    case Position.Left:
      return { x: x1 - calculateControlOffset(x1 - x2, c), y: y1 };
    case Position.Right:
      return { x: x1 + calculateControlOffset(x2 - x1, c), y: y1 };
    case Position.Top:
      return { x: x1, y: y1 - calculateControlOffset(y1 - y2, c) };
    case Position.Bottom:
      return { x: x1, y: y1 + calculateControlOffset(y2 - y1, c) };
  }
}

/**
 * Returns everything you need to render a bezier edge between two nodes.
 * `result.d` is an SVG path string for ArkUI Path.commands().
 */
export function getBezierPath(params: GetBezierPathParams): EdgePathResult {
  const sourcePosition = params.sourcePosition ?? Position.Bottom;
  const targetPosition = params.targetPosition ?? Position.Top;
  const curvature = params.curvature ?? 0.25;

  const sourceControl = getControlWithCurvature(
    sourcePosition, params.sourceX, params.sourceY, params.targetX, params.targetY, curvature,
  );
  const targetControl = getControlWithCurvature(
    targetPosition, params.targetX, params.targetY, params.sourceX, params.sourceY, curvature,
  );
  const center = getBezierEdgeCenter({
    sourceX: params.sourceX,
    sourceY: params.sourceY,
    targetX: params.targetX,
    targetY: params.targetY,
    sourceControlX: sourceControl.x,
    sourceControlY: sourceControl.y,
    targetControlX: targetControl.x,
    targetControlY: targetControl.y,
  });

  return {
    d: `M${params.sourceX},${params.sourceY} C${sourceControl.x},${sourceControl.y} ${targetControl.x},${targetControl.y} ${params.targetX},${params.targetY}`,
    labelX: center.labelX,
    labelY: center.labelY,
    offsetX: center.offsetX,
    offsetY: center.offsetY,
  };
}
