/**
 * Framework-independent node resize geometry for the ArkUI NodeResizer.
 */

import { Rect, XYPosition } from '../types/general';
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
  const minWidth = Math.max(params.minWidth ?? 10, 1);
  const minHeight = Math.max(params.minHeight ?? 10, 1);
  const maxWidth = Math.max(params.maxWidth ?? Number.MAX_VALUE, minWidth);
  const maxHeight = Math.max(params.maxHeight ?? Number.MAX_VALUE, minHeight);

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
  let x = left ? start.x + start.width - width : start.x;
  let y = top ? start.y + start.height - height : start.y;

  if (params.keepAspectRatio && start.width > 0 && start.height > 0) {
    const ratio = start.width / start.height;
    const minAspectWidth = Math.max(minWidth, minHeight * ratio);
    const maxAspectWidth = Math.min(maxWidth, maxHeight * ratio);

    if (horizontal && vertical) {
      const widthChange = Math.abs(rawWidth - start.width) / start.width;
      const heightChange = Math.abs(rawHeight - start.height) / start.height;
      const desiredWidth = widthChange >= heightChange ? rawWidth : rawHeight * ratio;
      width = clamp(desiredWidth, minAspectWidth, maxAspectWidth);
      height = width / ratio;
      x = left ? start.x + start.width - width : start.x;
      y = top ? start.y + start.height - height : start.y;
    } else if (horizontal) {
      width = clamp(rawWidth, minAspectWidth, maxAspectWidth);
      height = width / ratio;
      x = left ? start.x + start.width - width : start.x;
      y = start.y + (start.height - height) / 2;
    } else if (vertical) {
      const minAspectHeight = minAspectWidth / ratio;
      const maxAspectHeight = maxAspectWidth / ratio;
      height = clamp(rawHeight, minAspectHeight, maxAspectHeight);
      width = height * ratio;
      x = start.x + (start.width - width) / 2;
      y = top ? start.y + start.height - height : start.y;
    }
  }

  return { x, y, width, height };
}
