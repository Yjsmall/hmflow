/**
 * Ported from @xyflow/system: types/utils.ts + types/general.ts
 *
 * ArkTS adaptations:
 * - Object-literal type aliases -> interface
 * - Tuple types ([number, number], Transform, CoordinateExtent) -> interface
 *   (ArkTS forbids array destructuring assignment)
 * - 'string | null' unions -> optional field (undefined only)
 * - d3 related types removed (interaction layer is rewritten with ArkUI gestures)
 */

/** Position of a handle on a node edge side. */
export enum Position {
  Left = 'left',
  Top = 'top',
  Right = 'right',
  Bottom = 'bottom',
}

export function oppositePosition(pos: Position): Position {
  switch (pos) {
    case Position.Left:
      return Position.Right;
    case Position.Right:
      return Position.Left;
    case Position.Top:
      return Position.Bottom;
    case Position.Bottom:
      return Position.Top;
  }
}

export interface XYPosition {
  x: number;
  y: number;
}

export interface XYZPosition {
  x: number;
  y: number;
  z: number;
}

export interface Dimensions {
  width: number;
  height: number;
}

/** All optional dimensions, used where the source type was Partial<Dimensions>. */
export interface PartialDimensions {
  width?: number;
  height?: number;
}

export interface Rect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface Box {
  x: number;
  y: number;
  x2: number;
  y2: number;
}

/**
 * Viewport transform. Was `Transform = [number, number, number]` (d3 tuple).
 * `screen = flow * zoom + (x, y)`
 */
export interface Transform {
  x: number;
  y: number;
  zoom: number;
}

/**
 * Bounds of a draggable area. Was `[[minX, minY], [maxX, maxY]]`.
 */
export interface CoordinateExtent {
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
}

/** Infinite extent, replaces the source default [[-inf, -inf], [inf, inf]]. */
export function infiniteExtent(): CoordinateExtent {
  return {
    minX: Number.NEGATIVE_INFINITY,
    minY: Number.NEGATIVE_INFINITY,
    maxX: Number.POSITIVE_INFINITY,
    maxY: Number.POSITIVE_INFINITY,
  };
}

/** Was `NodeOrigin = [number, number]`. */
export interface NodeOrigin {
  x: number;
  y: number;
}

export function defaultNodeOrigin(): NodeOrigin {
  return { x: 0, y: 0 };
}

/** Was `SnapGrid = [number, number]`. */
export interface SnapGrid {
  x: number;
  y: number;
}

export interface Viewport {
  x: number;
  y: number;
  zoom: number;
}

/** A semantic key name, HarmonyOS key code, or alternative key list. */
export type FlowKeyCode = string | number | Array<string | number>;

/** The minimal description of an edge between two nodes. */
export interface Connection {
  source: string;
  target: string;
  sourceHandle?: string;
  targetHandle?: string;
}

export interface HandleConnection {
  source: string;
  target: string;
  sourceHandle?: string;
  targetHandle?: string;
  edgeId: string;
}

export enum ConnectionMode {
  Strict = 'strict',
  Loose = 'loose',
}

export type OnConnect = (connection: Connection) => void;

export type OnError = (id: string, message: string) => void;

/** Connection lookup: nodeId -> handleKey -> connection. */
export type ConnectionLookup = Map<string, Map<string, HandleConnection>>;

export enum SelectionMode {
  Partial = 'partial',
  Full = 'full',
}

export interface SelectionRect {
  /** Current rectangle in screen coordinates. */
  x: number;
  y: number;
  width: number;
  height: number;
  /** Gesture start in flow coordinates so auto-pan can move its screen projection. */
  startX: number;
  startY: number;
}

export type PaddingUnit = 'px' | '%';

/**
 * Padding for fitView. The source allowed `number | "0.1" | "25px" | "10%"` and
 * per-side objects; in ArkTS we model it explicitly.
 */
export interface Padding {
  /** Uniform proportional padding (same meaning as the source number form). */
  ratio?: number;
  top?: number;
  right?: number;
  bottom?: number;
  left?: number;
}

export interface FitViewOptions {
  padding?: Padding;
  includeHiddenNodes?: boolean;
  minZoom?: number;
  maxZoom?: number;
  duration?: number;
  /** Only fit these node ids. Empty/undefined = all visible nodes. */
  nodeIds?: string[];
}
