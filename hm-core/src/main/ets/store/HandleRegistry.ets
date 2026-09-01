/**
 * HandleRegistry replaces the DOM-based handle lookup of @xyflow/system
 * (document.querySelector('.xyflow__handle[data-id=...]')).
 *
 * HandleComponents in hm-flow report their measured bounds here via
 * onAreaChange; hit-testing during a connection reads from this registry
 * (through InternalNode.handleBounds).
 */

import { Position } from '../types/general';
import { Handle, HandleBounds, HandleType, handleKey } from '../types/handle';

/** All registered handles of a node, split by type. */
export interface NodeHandleLists {
  source: Handle[];
  target: Handle[];
}

export class HandleRegistry {
  private registry: Map<string, HandleBounds> = new Map<string, HandleBounds>();

  /** Insert or update a handle's bounds. x/y are node-relative flow coordinates. */
  upsert(bounds: HandleBounds): void {
    this.registry.set(handleKey(bounds.nodeId, bounds.handleId, bounds.type), bounds);
  }

  remove(nodeId: string, handleId: string | undefined, type: HandleType): void {
    this.registry.delete(handleKey(nodeId, handleId, type));
  }

  removeAllOfNode(nodeId: string): void {
    const staleKeys: string[] = [];
    this.registry.forEach((bounds: HandleBounds, key: string) => {
      if (bounds.nodeId === nodeId) {
        staleKeys.push(key);
      }
    });
    staleKeys.forEach((key: string) => this.registry.delete(key));
  }

  get(nodeId: string, handleId: string | undefined, type: HandleType): HandleBounds | undefined {
    return this.registry.get(handleKey(nodeId, handleId, type));
  }

  /** All registered handles of a node, split by type (node-relative coords). */
  boundsOfNode(nodeId: string): NodeHandleLists {
    const source: Handle[] = [];
    const target: Handle[] = [];

    this.registry.forEach((bounds: HandleBounds) => {
      if (bounds.nodeId !== nodeId) {
        return;
      }
      const handle: Handle = {
        id: bounds.handleId,
        nodeId: bounds.nodeId,
        x: bounds.x,
        y: bounds.y,
        position: bounds.position ?? Position.Left,
        type: bounds.type,
        width: bounds.width,
        height: bounds.height,
        isConnectable: bounds.isConnectable,
        isConnectableStart: bounds.isConnectableStart,
        isConnectableEnd: bounds.isConnectableEnd,
        isValidConnection: bounds.isValidConnection,
      };
      if (bounds.type === HandleType.Source) {
        source.push(handle);
      } else {
        target.push(handle);
      }
    });

    return { source, target };
  }

  clear(): void {
    this.registry.clear();
  }

  get size(): number {
    return this.registry.size;
  }
}
