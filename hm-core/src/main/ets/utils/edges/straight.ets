/**
 * Ported from @xyflow/system: utils/edges/straight-edge.ts
 */

import { EdgePathResult, getEdgeCenter } from './edgeGeneral';

export interface GetStraightPathParams {
  sourceX: number;
  sourceY: number;
  targetX: number;
  targetY: number;
}

/** Straight line path between two points. */
export function getStraightPath(params: GetStraightPathParams): EdgePathResult {
  const center = getEdgeCenter({
    sourceX: params.sourceX,
    sourceY: params.sourceY,
    targetX: params.targetX,
    targetY: params.targetY,
  });

  return {
    d: `M ${params.sourceX},${params.sourceY}L ${params.targetX},${params.targetY}`,
    labelX: center.labelX,
    labelY: center.labelY,
    offsetX: center.offsetX,
    offsetY: center.offsetY,
  };
}
