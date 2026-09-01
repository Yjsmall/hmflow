/**
 * Pure coordinate helpers used by the ArkUI MiniMap.
 *
 * The MiniMap uses one uniform scale and centers the flow bounds in the
 * available rectangle. All inputs and outputs are in vp/flow units; the UI
 * layer is responsible for rendering.
 */

import { Rect, Transform, XYPosition } from '../types/general';

export interface MiniMapTransform {
  scale: number;
  offsetX: number;
  offsetY: number;
}

/** Current screen viewport expressed as a rectangle in flow coordinates. */
export function getViewportRect(
  transform: Transform,
  viewportWidth: number,
  viewportHeight: number,
): Rect {
  return {
    x: -transform.x / transform.zoom,
    y: -transform.y / transform.zoom,
    width: viewportWidth / transform.zoom,
    height: viewportHeight / transform.zoom,
  };
}

/** Uniform transform that fits `bounds` inside a MiniMap rectangle. */
export function getMiniMapTransform(
  bounds: Rect,
  miniMapWidth: number,
  miniMapHeight: number,
  padding: number = 8,
): MiniMapTransform {
  const availableWidth = Math.max(miniMapWidth - padding * 2, 1);
  const availableHeight = Math.max(miniMapHeight - padding * 2, 1);
  const boundsWidth = Math.max(bounds.width, 1);
  const boundsHeight = Math.max(bounds.height, 1);
  const scale = Math.min(availableWidth / boundsWidth, availableHeight / boundsHeight);
  const renderedWidth = bounds.width * scale;
  const renderedHeight = bounds.height * scale;

  return {
    scale,
    offsetX: padding + (availableWidth - renderedWidth) / 2 - bounds.x * scale,
    offsetY: padding + (availableHeight - renderedHeight) / 2 - bounds.y * scale,
  };
}

export function flowPointToMiniMap(
  point: XYPosition,
  transform: MiniMapTransform,
): XYPosition {
  return {
    x: point.x * transform.scale + transform.offsetX,
    y: point.y * transform.scale + transform.offsetY,
  };
}

export function miniMapPointToFlow(
  point: XYPosition,
  transform: MiniMapTransform,
): XYPosition {
  return {
    x: (point.x - transform.offsetX) / transform.scale,
    y: (point.y - transform.offsetY) / transform.scale,
  };
}

export function flowRectToMiniMap(rect: Rect, transform: MiniMapTransform): Rect {
  const topLeft = flowPointToMiniMap({ x: rect.x, y: rect.y }, transform);
  return {
    x: topLeft.x,
    y: topLeft.y,
    width: rect.width * transform.scale,
    height: rect.height * transform.scale,
  };
}
