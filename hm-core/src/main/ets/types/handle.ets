/**
 * Ported from @xyflow/system: types/handles.ts
 *
 * ArkTS adaptations:
 * - HandleType 'source' | 'target' union -> enum
 * - id?: string | null -> id?: string (no null/undefined duality)
 */

import { Position } from './general';

export enum HandleType {
  Source = 'source',
  Target = 'target',
}

/**
 * The subset of an edge/connection used by isValidConnection.
 */
export interface HandleConnectionLike {
  source: string;
  target: string;
  sourceHandle?: string;
  targetHandle?: string;
}

export type IsValidConnection = (connection: HandleConnectionLike) => boolean;

/**
 * A measured handle on a node. Coordinates are relative to the node's
 * top-left corner in flow coordinates.
 */
export interface Handle {
  id?: string;
  nodeId: string;
  x: number;
  y: number;
  position: Position;
  type: HandleType;
  width: number;
  height: number;
  isConnectable?: boolean;
  isConnectableStart?: boolean;
  isConnectableEnd?: boolean;
  isValidConnection?: IsValidConnection;
}

export interface HandleProps {
  /** Type of the handle. */
  type: HandleType;
  /** The side of the node the handle sits on. */
  position: Position;
  /** Should you be able to connect to/from this handle. */
  isConnectable?: boolean;
  /** Dictates whether a connection can start from this handle. */
  isConnectableStart?: boolean;
  /** Dictates whether a connection can end on this handle. */
  isConnectableEnd?: boolean;
  /** Optional if there is only one handle of this type on the node. */
  id?: string;
}

/**
 * Registered handle bounds used by the HandleRegistry for hit-testing.
 * x/y are absolute flow coordinates (node position already applied).
 */
export interface HandleBounds {
  nodeId: string;
  handleId?: string;
  type: HandleType;
  position: Position;
  x: number;
  y: number;
  width: number;
  height: number;
  isConnectable: boolean;
  isConnectableStart: boolean;
  isConnectableEnd: boolean;
  isValidConnection?: IsValidConnection;
}

/** Registry key that uniquely identifies a handle on a node. */
export function handleKey(nodeId: string, handleId: string | undefined, type: HandleType): string {
  return `${nodeId}__${type}__${handleId ?? ''}`;
}

export interface OnConnectStartParams {
  nodeId?: string;
  handleId?: string;
  handleType?: HandleType;
}
