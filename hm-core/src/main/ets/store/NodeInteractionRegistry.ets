/** ArkUI-native replacement for DOM dragHandle/nodrag/nowheel regions. */
export enum NodeInteractionRole {
  Protected = 'protected',
  DragHandle = 'drag-handle',
}

/** Bounds use window coordinates because gesture and axis events expose window positions. */
export interface NodeInteractionBounds {
  nodeId: string;
  regionId: string;
  role: NodeInteractionRole;
  x: number;
  y: number;
  width: number;
  height: number;
  blockWheel: boolean;
}

function interactionKey(nodeId: string, regionId: string): string {
  return `${nodeId}::${regionId}`;
}

function contains(bounds: NodeInteractionBounds, x: number, y: number): boolean {
  return x >= bounds.x && x <= bounds.x + bounds.width &&
    y >= bounds.y && y <= bounds.y + bounds.height;
}

export class NodeInteractionRegistry {
  private registry: Map<string, NodeInteractionBounds> =
    new Map<string, NodeInteractionBounds>();

  upsert(bounds: NodeInteractionBounds): void {
    this.registry.set(interactionKey(bounds.nodeId, bounds.regionId), bounds);
  }

  remove(nodeId: string, regionId: string): void {
    this.registry.delete(interactionKey(nodeId, regionId));
  }

  removeAllOfNode(nodeId: string): void {
    const staleKeys: string[] = [];
    this.registry.forEach((bounds: NodeInteractionBounds, key: string) => {
      if (bounds.nodeId === nodeId) {
        staleKeys.push(key);
      }
    });
    staleKeys.forEach((key: string) => this.registry.delete(key));
  }

  /** Protected regions always reject drag; registered handles make dragging handle-only. */
  allowsNodeDrag(nodeId: string, windowX: number, windowY: number): boolean {
    let hasDragHandle = false;
    let hitsDragHandle = false;
    let hitsProtectedRegion = false;
    this.registry.forEach((bounds: NodeInteractionBounds) => {
      if (bounds.nodeId !== nodeId) {
        return;
      }
      if (bounds.role === NodeInteractionRole.DragHandle) {
        hasDragHandle = true;
        if (contains(bounds, windowX, windowY)) {
          hitsDragHandle = true;
        }
      } else if (contains(bounds, windowX, windowY)) {
        hitsProtectedRegion = true;
      }
    });
    return !hitsProtectedRegion && (!hasDragHandle || hitsDragHandle);
  }

  blocksNodeTap(nodeId: string, windowX: number, windowY: number): boolean {
    let blocked = false;
    this.registry.forEach((bounds: NodeInteractionBounds) => {
      if (bounds.nodeId === nodeId && bounds.role === NodeInteractionRole.Protected &&
        contains(bounds, windowX, windowY)) {
        blocked = true;
      }
    });
    return blocked;
  }

  blocksViewportAxis(windowX: number, windowY: number): boolean {
    let blocked = false;
    this.registry.forEach((bounds: NodeInteractionBounds) => {
      if (bounds.blockWheel && contains(bounds, windowX, windowY)) {
        blocked = true;
      }
    });
    return blocked;
  }

  clear(): void {
    this.registry.clear();
  }

  get size(): number {
    return this.registry.size;
  }
}
