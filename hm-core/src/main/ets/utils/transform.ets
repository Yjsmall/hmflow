/**
 * Ported from @xyflow/system: utils/general.ts (pure-geometry parts)
 *
 * ArkTS adaptations:
 * - Transform / SnapGrid / CoordinateExtent tuples -> interfaces (see types/general.ets)
 * - Default-parameter object literals declared as interfaces
 * - Browser-only helpers (isMacOs, isDomNodeVisible, dev warnings) removed
 */

import {
  Box, CoordinateExtent, Dimensions, Padding, PartialDimensions, Rect,
  SnapGrid, Transform, Viewport, XYPosition,
} from '../types/general';
import { FlowNode, FlowNodeData, InternalNode } from '../types/node';

export function clamp(val: number, min: number = 0, max: number = 1): number {
  return Math.min(Math.max(val, min), max);
}

/**
 * Constrains a viewport transform so the visible flow-space rectangle stays
 * inside translateExtent. If the extent is smaller than the viewport, it is
 * centered on that axis, matching d3-zoom's default constrain function.
 */
export function constrainViewport(
  transform: Transform,
  width: number,
  height: number,
  translateExtent: CoordinateExtent,
): Transform {
  if (width <= 0 || height <= 0) {
    return { x: transform.x, y: transform.y, zoom: transform.zoom };
  }

  const minX = width - translateExtent.maxX * transform.zoom;
  const maxX = -translateExtent.minX * transform.zoom;
  const minY = height - translateExtent.maxY * transform.zoom;
  const maxY = -translateExtent.minY * transform.zoom;

  return {
    x: minX > maxX ? (minX + maxX) / 2 : clamp(transform.x, minX, maxX),
    y: minY > maxY ? (minY + maxY) / 2 : clamp(transform.y, minY, maxY),
    zoom: transform.zoom,
  };
}

export interface AutoPanResult extends XYPosition {
}

function calcAutoPanVelocity(value: number, min: number, max: number): number {
  if (value < min) {
    return clamp(Math.abs(value - min), 1, min) / min;
  }
  if (value > max) {
    return -clamp(Math.abs(value - max), 1, min) / min;
  }
  return 0;
}

/** Screen-space viewport movement while a pointer is near the canvas edge. */
export function calcAutoPan(
  position: XYPosition,
  bounds: Dimensions,
  speed: number = 15,
  distance: number = 40,
): AutoPanResult {
  const xDistance = Math.min(Math.max(distance, 1), Math.max(bounds.width / 2, 1));
  const yDistance = Math.min(Math.max(distance, 1), Math.max(bounds.height / 2, 1));
  return {
    x: calcAutoPanVelocity(position.x, xDistance, bounds.width - xDistance) * speed,
    y: calcAutoPanVelocity(position.y, yDistance, bounds.height - yDistance) * speed,
  };
}

export function clampPosition(
  position: XYPosition,
  extent: CoordinateExtent,
  dimensions?: PartialDimensions,
): XYPosition {
  return {
    x: clamp(position.x, extent.minX, extent.maxX - (dimensions?.width ?? 0)),
    y: clamp(position.y, extent.minY, extent.maxY - (dimensions?.height ?? 0)),
  };
}

export function getBoundsOfBoxes(box1: Box, box2: Box): Box {
  return {
    x: Math.min(box1.x, box2.x),
    y: Math.min(box1.y, box2.y),
    x2: Math.max(box1.x2, box2.x2),
    y2: Math.max(box1.y2, box2.y2),
  };
}

export function rectToBox(rect: Rect): Box {
  return { x: rect.x, y: rect.y, x2: rect.x + rect.width, y2: rect.y + rect.height };
}

export function boxToRect(box: Box): Rect {
  return { x: box.x, y: box.y, width: box.x2 - box.x, height: box.y2 - box.y };
}

export function internalNodeToRect(node: InternalNode): Rect {
  return {
    x: node.positionAbsolute.x,
    y: node.positionAbsolute.y,
    width: node.dimensionWidth,
    height: node.dimensionHeight,
  };
}

export function internalNodeToBox(node: InternalNode): Box {
  const x = node.positionAbsolute.x;
  const y = node.positionAbsolute.y;
  return { x, y, x2: x + node.dimensionWidth, y2: y + node.dimensionHeight };
}

export function getBoundsOfRects(rect1: Rect, rect2: Rect): Rect {
  return boxToRect(getBoundsOfBoxes(rectToBox(rect1), rectToBox(rect2)));
}

export function getRectsOverlappingArea(
  aX: number, aY: number, aWidth: number, aHeight: number,
  bX: number, bY: number, bWidth: number, bHeight: number,
): number {
  const xOverlap = Math.max(0, Math.min(aX + aWidth, bX + bWidth) - Math.max(aX, bX));
  const yOverlap = Math.max(0, Math.min(aY + aHeight, bY + bHeight) - Math.max(aY, bY));

  return Math.ceil(xOverlap * yOverlap);
}

export function getOverlappingArea(rectA: Rect, rectB: Rect): number {
  return getRectsOverlappingArea(
    rectA.x, rectA.y, rectA.width, rectA.height,
    rectB.x, rectB.y, rectB.width, rectB.height,
  );
}

export function isNumeric(n: number): boolean {
  return !isNaN(n) && isFinite(n);
}

export function snapPosition(position: XYPosition, snapGrid: SnapGrid): XYPosition {
  return {
    x: snapGrid.x * Math.round(position.x / snapGrid.x),
    y: snapGrid.y * Math.round(position.y / snapGrid.y),
  };
}

/**
 * Screen (renderer) point -> flow point. `x' = (x - tx) / zoom`.
 * Was `pointToRendererPoint({x, y}, [tx, ty, tScale], snapToGrid, snapGrid)`.
 */
export function pointToRendererPoint(
  point: XYPosition,
  transform: Transform,
  snapToGrid: boolean = false,
  snapGrid?: SnapGrid,
): XYPosition {
  const position: XYPosition = {
    x: (point.x - transform.x) / transform.zoom,
    y: (point.y - transform.y) / transform.zoom,
  };

  return snapToGrid && snapGrid ? snapPosition(position, snapGrid) : position;
}

/** Flow point -> screen (renderer) point. `x' = x * zoom + tx`. */
export function rendererPointToPoint(point: XYPosition, transform: Transform): XYPosition {
  return {
    x: point.x * transform.zoom + transform.x,
    y: point.y * transform.zoom + transform.y,
  };
}

/** Resolved per-side paddings in pixels. */
interface ResolvedPaddings {
  top: number;
  right: number;
  bottom: number;
  left: number;
  x: number;
  y: number;
}

function parsePaddings(padding: Padding | undefined, width: number, height: number): ResolvedPaddings {
  if (!padding) {
    return { top: 0, right: 0, bottom: 0, left: 0, x: 0, y: 0 };
  }

  if (padding.ratio !== undefined) {
    // Same proportional semantics as the source number form:
    // pad = floor((viewport - viewport / (1 + ratio)) * 0.5)
    const padY = Math.floor((height - height / (1 + padding.ratio)) * 0.5);
    const padX = Math.floor((width - width / (1 + padding.ratio)) * 0.5);
    return { top: padY, right: padX, bottom: padY, left: padX, x: padX * 2, y: padY * 2 };
  }

  const top = padding.top ?? 0;
  const right = padding.right ?? 0;
  const bottom = padding.bottom ?? 0;
  const left = padding.left ?? 0;
  return { top, right, bottom, left, x: left + right, y: top + bottom };
}

interface AppliedPaddings {
  left: number;
  top: number;
  right: number;
  bottom: number;
}

function calculateAppliedPaddings(
  bounds: Rect, x: number, y: number, zoom: number, width: number, height: number,
): AppliedPaddings {
  const transform: Transform = { x, y, zoom };
  const topLeft = rendererPointToPoint({ x: bounds.x, y: bounds.y }, transform);
  const bottomRight = rendererPointToPoint(
    { x: bounds.x + bounds.width, y: bounds.y + bounds.height }, transform,
  );

  return {
    left: Math.floor(topLeft.x),
    top: Math.floor(topLeft.y),
    right: Math.floor(width - bottomRight.x),
    bottom: Math.floor(height - bottomRight.y),
  };
}

/**
 * Returns a viewport that encloses the given bounds with padding.
 * Was `getViewportForBounds(bounds, width, height, minZoom, maxZoom, padding)`.
 */
export function getViewportForBounds(
  bounds: Rect,
  width: number,
  height: number,
  minZoom: number,
  maxZoom: number,
  padding?: Padding,
): Viewport {
  const p = parsePaddings(padding, width, height);

  const xZoom = (width - p.x) / bounds.width;
  const yZoom = (height - p.y) / bounds.height;

  const zoom = Math.min(xZoom, yZoom);
  const clampedZoom = clamp(zoom, minZoom, maxZoom);

  const boundsCenterX = bounds.x + bounds.width / 2;
  const boundsCenterY = bounds.y + bounds.height / 2;
  const x = width / 2 - boundsCenterX * clampedZoom;
  const y = height / 2 - boundsCenterY * clampedZoom;

  const newPadding = calculateAppliedPaddings(bounds, x, y, clampedZoom, width, height);

  const offsetLeft = Math.min(newPadding.left - p.left, 0);
  const offsetTop = Math.min(newPadding.top - p.top, 0);
  const offsetRight = Math.min(newPadding.right - p.right, 0);
  const offsetBottom = Math.min(newPadding.bottom - p.bottom, 0);

  return {
    x: x - offsetLeft + offsetRight,
    y: y - offsetTop + offsetBottom,
    zoom: clampedZoom,
  };
}

/** Effective dimensions of a user node: measured > declared > initial > 0. */
export function getNodeDimensions(node: FlowNode<FlowNodeData>): Dimensions {
  return {
    width: node.measured?.width ?? node.width ?? node.initialWidth ?? 0,
    height: node.measured?.height ?? node.height ?? node.initialHeight ?? 0,
  };
}

export function nodeHasDimensions(node: FlowNode<FlowNodeData>): boolean {
  return (
    (node.measured?.width ?? node.width ?? node.initialWidth) !== undefined &&
    (node.measured?.height ?? node.height ?? node.initialHeight) !== undefined
  );
}

/** Effective dimensions of an internal node. */
export function getInternalNodeDimensions(node: InternalNode): Dimensions {
  return { width: node.dimensionWidth, height: node.dimensionHeight };
}

export function areSetsEqual(a: Set<string>, b: Set<string>): boolean {
  if (a.size !== b.size) {
    return false;
  }

  let equal = true;
  a.forEach((item: string) => {
    if (!b.has(item)) {
      equal = false;
    }
  });

  return equal;
}
