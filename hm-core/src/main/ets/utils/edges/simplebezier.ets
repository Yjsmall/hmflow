/**
 * Ported from @xyflow/react SimpleBezierEdge.
 *
 * Unlike the regular bezier edge, control points always sit halfway between
 * source and target on the axis selected by each handle position.
 */

import { Position } from '../../types/general';
import { EdgePathResult } from './edgeGeneral';

export interface GetSimpleBezierPathParams {
  sourceX: number;
  sourceY: number;
  sourcePosition?: Position;
  targetX: number;
  targetY: number;
  targetPosition?: Position;
}

interface ControlPoint {
  x: number;
  y: number;
}

function getControl(
  position: Position,
  x1: number,
  y1: number,
  x2: number,
  y2: number,
): ControlPoint {
  if (position === Position.Left || position === Position.Right) {
    return { x: 0.5 * (x1 + x2), y: y1 };
  }
  return { x: x1, y: 0.5 * (y1 + y2) };
}

export function getSimpleBezierPath(params: GetSimpleBezierPathParams): EdgePathResult {
  const sourcePosition = params.sourcePosition ?? Position.Bottom;
  const targetPosition = params.targetPosition ?? Position.Top;
  const sourceControl = getControl(
    sourcePosition, params.sourceX, params.sourceY, params.targetX, params.targetY,
  );
  const targetControl = getControl(
    targetPosition, params.targetX, params.targetY, params.sourceX, params.sourceY,
  );

  // Cubic bezier point at t=0.5, matching getBezierEdgeCenter.
  const labelX = params.sourceX * 0.125 + sourceControl.x * 0.375 +
    targetControl.x * 0.375 + params.targetX * 0.125;
  const labelY = params.sourceY * 0.125 + sourceControl.y * 0.375 +
    targetControl.y * 0.375 + params.targetY * 0.125;

  return {
    d: `M${params.sourceX},${params.sourceY} C${sourceControl.x},${sourceControl.y} ${targetControl.x},${targetControl.y} ${params.targetX},${params.targetY}`,
    labelX,
    labelY,
    offsetX: Math.abs(labelX - params.sourceX),
    offsetY: Math.abs(labelY - params.sourceY),
  };
}
