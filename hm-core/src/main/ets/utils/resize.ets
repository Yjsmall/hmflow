/**
 * Framework-independent node resize geometry for the ArkUI NodeResizer.
 */

import { CoordinateExtent, NodeOrigin, Rect, XYPosition } from '../types/general';
import { clamp } from './transform';

export enum ResizeDirection {
  TopLeft = 'top-left',
  Top = 'top',
  TopRight = 'top-right',
  Right = 'right',
  BottomRight = 'bottom-right',
  Bottom = 'bottom',
  BottomLeft = 'bottom-left',
  Left = 'left',
}

export interface CalculateNodeResizeParams {
  startRect: Rect;
  direction: ResizeDirection;
  delta: XYPosition;
  minWidth?: number;
  minHeight?: number;
  maxWidth?: number;
  maxHeight?: number;
  keepAspectRatio?: boolean;
  origin?: NodeOrigin;
  extent?: CoordinateExtent;
}

function affectsLeft(direction: ResizeDirection): boolean {
  return direction === ResizeDirection.TopLeft ||
    direction === ResizeDirection.Left ||
    direction === ResizeDirection.BottomLeft;
}

function affectsRight(direction: ResizeDirection): boolean {
  return direction === ResizeDirection.TopRight ||
    direction === ResizeDirection.Right ||
    direction === ResizeDirection.BottomRight;
}

function affectsTop(direction: ResizeDirection): boolean {
  return direction === ResizeDirection.TopLeft ||
    direction === ResizeDirection.Top ||
    direction === ResizeDirection.TopRight;
}

function affectsBottom(direction: ResizeDirection): boolean {
  return direction === ResizeDirection.BottomLeft ||
    direction === ResizeDirection.Bottom ||
    direction === ResizeDirection.BottomRight;
}

/** Calculates the resized flow-space rectangle while keeping the opposite side fixed. */
export function calculateNodeResize(params: CalculateNodeResizeParams): Rect {
  const start = params.startRect;
  const left = affectsLeft(params.direction);
  const right = affectsRight(params.direction);
  const top = affectsTop(params.direction);
  const bottom = affectsBottom(params.direction);
  const horizontal = left || right;
  const vertical = top || bottom;
  const keepAspectRatio = params.keepAspectRatio ?? false;
  const originX = params.origin?.x ?? 0;
  const originY = params.origin?.y ?? 0;
  let effectiveLeft = left;
  let effectiveTop = top;
  let changesWidth = horizontal;
  let changesHeight = vertical;
  if (keepAspectRatio && horizontal && !vertical) {
    changesHeight = true;
    effectiveTop = left;
  } else if (keepAspectRatio && vertical && !horizontal) {
    changesWidth = true;
    effectiveLeft = top;
  }
  const minWidth = Math.max(params.minWidth ?? 10, 1);
  const minHeight = Math.max(params.minHeight ?? 10, 1);
  let maxWidth = Math.max(params.maxWidth ?? Number.MAX_VALUE, minWidth);
  let maxHeight = Math.max(params.maxHeight ?? Number.MAX_VALUE, minHeight);

  if (params.extent !== undefined) {
    const startLeft = start.x - start.width * originX;
    const startTop = start.y - start.height * originY;
    if (changesWidth) {
      const extentWidth = effectiveLeft
        ? startLeft + start.width - params.extent.minX
        : params.extent.maxX - startLeft;
      maxWidth = Math.max(Math.min(maxWidth, extentWidth), minWidth);
    }
    if (changesHeight) {
      const extentHeight = effectiveTop
        ? startTop + start.height - params.extent.minY
        : params.extent.maxY - startTop;
      maxHeight = Math.max(Math.min(maxHeight, extentHeight), minHeight);
    }
  }

  let rawWidth = start.width;
  let rawHeight = start.height;
  if (left) {
    rawWidth = start.width - params.delta.x;
  } else if (right) {
    rawWidth = start.width + params.delta.x;
  }
  if (top) {
    rawHeight = start.height - params.delta.y;
  } else if (bottom) {
    rawHeight = start.height + params.delta.y;
  }

  let width = clamp(rawWidth, minWidth, maxWidth);
  let height = clamp(rawHeight, minHeight, maxHeight);

  if (keepAspectRatio && start.width > 0 && start.height > 0) {
    const ratio = start.width / start.height;
    const minAspectWidth = Math.max(minWidth, minHeight * ratio);
    const maxAspectWidth = Math.min(maxWidth, maxHeight * ratio);

    if (horizontal && vertical) {
      // XYResizer keeps the side that would produce the larger aspect-locked
      // rectangle. During shrinking this deliberately uses the smaller shrink.
      const desiredWidth = Math.max(rawWidth, rawHeight * ratio);
      width = clamp(desiredWidth, minAspectWidth, maxAspectWidth);
      height = width / ratio;
    } else if (horizontal) {
      width = clamp(rawWidth, minAspectWidth, maxAspectWidth);
      height = width / ratio;
    } else if (vertical) {
      const minAspectHeight = minAspectWidth / ratio;
      const maxAspectHeight = maxAspectWidth / ratio;
      height = clamp(rawHeight, minAspectHeight, maxAspectHeight);
      width = height * ratio;
    }
  }

  const deltaWidth = effectiveLeft ? start.width - width : width - start.width;
  const deltaHeight = effectiveTop ? start.height - height : height - start.height;
  const x = changesWidth
    ? start.x + (effectiveLeft ? deltaWidth * (1 - originX) : deltaWidth * originX)
    : start.x;
  const y = changesHeight
    ? start.y + (effectiveTop ? deltaHeight * (1 - originY) : deltaHeight * originY)
    : start.y;
  return { x, y, width, height };
}
