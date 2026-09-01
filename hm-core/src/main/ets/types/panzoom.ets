/**
 * Ported from @xyflow/system: types/panzoom.ts
 *
 * d3-specific types (D3ZoomInstance, D3SelectionInstance, D3ZoomEvent, ...)
 * are removed entirely — the pan/zoom interaction is re-implemented with
 * ArkUI PanGesture / PinchGesture in hm-flow.
 */

import { Transform, Viewport } from './general';

export enum PanOnScrollMode {
  Free = 'free',
  Vertical = 'vertical',
  Horizontal = 'horizontal',
}

export interface ViewportHelperFunctionOptions {
  duration?: number;
  ease?: (t: number) => number;
}

export interface SetCenterOptions {
  duration?: number;
  ease?: (t: number) => number;
  zoom?: number;
}

export interface FitBoundsOptions {
  duration?: number;
  ease?: (t: number) => number;
  padding?: number;
}

export type OnMove = (viewport: Viewport) => void;
export type OnMoveStart = (viewport: Viewport) => void;
export type OnMoveEnd = (viewport: Viewport) => void;

/** Result of a pan/zoom gesture step: the new transform to apply. */
export interface PanZoomStep {
  transform: Transform;
}
