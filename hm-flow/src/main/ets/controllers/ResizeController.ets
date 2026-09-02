import {
  calculateNodeResize, CoordinateExtent, FlowStore, InternalNode, NodeExtentType,
  Rect, ResizeDirection, XYPosition,
} from 'hm-core';

export class ResizeControllerOptions {
  minWidth: number = 40;
  minHeight: number = 24;
  maxWidth: number = Number.MAX_VALUE;
  maxHeight: number = Number.MAX_VALUE;
  keepAspectRatio: boolean = false;
}

interface ResizeChildSnapshot {
  id: string;
  positionAbsolute: XYPosition;
  width: number;
  height: number;
  constrainsParent: boolean;
}

/** Owns one resize transaction independently from ArkUI gesture objects. */
export class ResizeController {
  private store: FlowStore;
  private active: boolean = false;
  private changed: boolean = false;
  private nodeId: string | undefined = undefined;
  private direction: ResizeDirection = ResizeDirection.BottomRight;
  private options: ResizeControllerOptions = new ResizeControllerOptions();
  private startRect: Rect = { x: 0, y: 0, width: 0, height: 0 };
  private startPositionAbsolute: XYPosition = { x: 0, y: 0 };
  private resizeExtent: CoordinateExtent | undefined = undefined;
  private children: ResizeChildSnapshot[] = [];
  private changedChildIds: string[] = [];

  constructor(store: FlowStore) {
    this.store = store;
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.finish();
    this.store = store;
  }

  start(
    nodeId: string,
    direction: ResizeDirection,
    options: ResizeControllerOptions = new ResizeControllerOptions(),
  ): boolean {
    this.finish();
    const node = this.store.nodeLookup.get(nodeId);
    if (node === undefined || !this.store.interactive || !node.resizable) {
      return false;
    }

    this.nodeId = nodeId;
    this.direction = direction;
    this.options = options;
    this.startRect = this.nodeRect(node);
    this.startPositionAbsolute = {
      x: node.positionAbsolute.x,
      y: node.positionAbsolute.y,
    };
    this.resizeExtent = this.resolveExtent(node);
    this.children = this.snapshotChildren(nodeId);
    this.changedChildIds = [];
    this.changed = false;
    this.active = true;
    node.resizing = true;
    this.store.onNodeResizeStart?.(node.id, this.copyRect(this.startRect));
    return true;
  }

  update(screenOffset: XYPosition): boolean {
    const node = this.currentNode();
    if (!this.active || node === undefined) {
      return false;
    }
    const zoom = this.store.renderTransform.zoom;
    if (zoom <= 0) {
      return false;
    }

    const rect = calculateNodeResize({
      startRect: this.startRect,
      direction: this.direction,
      delta: { x: screenOffset.x / zoom, y: screenOffset.y / zoom },
      minWidth: this.effectiveMinWidth(),
      minHeight: this.effectiveMinHeight(),
      maxWidth: this.options.maxWidth,
      maxHeight: this.options.maxHeight,
      keepAspectRatio: this.options.keepAspectRatio,
      origin: node.origin ?? this.store.nodeOrigin,
      extent: this.resizeExtent,
    });
    const current = this.nodeRect(node);
    if (this.rectEquals(current, rect)) {
      return false;
    }

    this.store.updateNodeRect(node.id, rect);
    this.compensateChildren();
    const appliedRect = this.nodeRect(node);
    this.store.publishNodeResizeChanges(
      node.id,
      this.changedChildIds,
      true,
    );
    this.store.onNodeResize?.(node.id, this.copyRect(appliedRect));
    this.changed = true;
    return true;
  }

  finish(): boolean {
    if (!this.active) {
      return false;
    }
    this.active = false;
    const node = this.currentNode();
    if (node !== undefined) {
      const rect = this.nodeRect(node);
      if (this.changed) {
        this.store.commitNodeResize(node.id, rect, this.changedChildIds);
        this.store.onNodeResizeEnd?.(node.id, this.copyRect(rect));
      } else {
        node.resizing = false;
      }
    }
    this.reset();
    return true;
  }

  dispose(): void {
    this.finish();
  }

  get isActive(): boolean {
    return this.active;
  }

  private currentNode(): InternalNode | undefined {
    return this.nodeId === undefined
      ? undefined
      : this.store.nodeLookup.get(this.nodeId);
  }

  private nodeRect(node: InternalNode): Rect {
    return {
      x: node.position.x,
      y: node.position.y,
      width: node.dimensionWidth,
      height: node.dimensionHeight,
    };
  }

  private copyRect(rect: Rect): Rect {
    return { x: rect.x, y: rect.y, width: rect.width, height: rect.height };
  }

  private resolveExtent(node: InternalNode): CoordinateExtent | undefined {
    if (node.extent !== undefined) {
      return node.extent;
    }
    if (node.extentType !== NodeExtentType.Parent || node.parentId === undefined) {
      return undefined;
    }
    const parent = this.store.nodeLookup.get(node.parentId);
    if (parent === undefined) {
      return undefined;
    }
    return {
      minX: 0,
      minY: 0,
      maxX: parent.dimensionWidth,
      maxY: parent.dimensionHeight,
    };
  }

  private snapshotChildren(nodeId: string): ResizeChildSnapshot[] {
    const snapshots: ResizeChildSnapshot[] = [];
    this.store.nodeLookup.forEach((child: InternalNode) => {
      if (child.parentId === nodeId) {
        snapshots.push({
          id: child.id,
          positionAbsolute: {
            x: child.positionAbsolute.x,
            y: child.positionAbsolute.y,
          },
          width: child.dimensionWidth,
          height: child.dimensionHeight,
          constrainsParent: child.extentType === NodeExtentType.Parent || child.expandParent,
        });
      }
    });
    return snapshots;
  }

  private effectiveMinWidth(): number {
    if (!this.changesWidth()) {
      return this.options.minWidth;
    }
    let minimum = this.options.minWidth;
    this.children.forEach((child: ResizeChildSnapshot) => {
      if (!child.constrainsParent) {
        return;
      }
      const childMinimum = this.resizesFromLeft()
        ? this.startPositionAbsolute.x + this.startRect.width - child.positionAbsolute.x
        : child.positionAbsolute.x + child.width - this.startPositionAbsolute.x;
      minimum = Math.max(minimum, childMinimum);
    });
    return minimum;
  }

  private effectiveMinHeight(): number {
    if (!this.changesHeight()) {
      return this.options.minHeight;
    }
    let minimum = this.options.minHeight;
    this.children.forEach((child: ResizeChildSnapshot) => {
      if (!child.constrainsParent) {
        return;
      }
      const childMinimum = this.resizesFromTop()
        ? this.startPositionAbsolute.y + this.startRect.height - child.positionAbsolute.y
        : child.positionAbsolute.y + child.height - this.startPositionAbsolute.y;
      minimum = Math.max(minimum, childMinimum);
    });
    return minimum;
  }

  private compensateChildren(): void {
    const parent = this.currentNode();
    if (parent === undefined) {
      return;
    }
    this.children.forEach((snapshot: ResizeChildSnapshot) => {
      const child = this.store.nodeLookup.get(snapshot.id);
      if (child === undefined) {
        return;
      }
      const originX = child.origin?.x ?? this.store.nodeOrigin.x;
      const originY = child.origin?.y ?? this.store.nodeOrigin.y;
      const nextPosition: XYPosition = {
        x: snapshot.positionAbsolute.x - parent.positionAbsolute.x +
          child.dimensionWidth * originX,
        y: snapshot.positionAbsolute.y - parent.positionAbsolute.y +
          child.dimensionHeight * originY,
      };
      if (nextPosition.x !== child.position.x || nextPosition.y !== child.position.y) {
        this.store.updateNodePosition(child.id, nextPosition);
        if (!this.changedChildIds.includes(child.id)) {
          this.changedChildIds.push(child.id);
        }
      }
    });
  }

  private changesWidth(): boolean {
    return this.direction === ResizeDirection.Left ||
      this.direction === ResizeDirection.Right ||
      this.direction === ResizeDirection.TopLeft ||
      this.direction === ResizeDirection.TopRight ||
      this.direction === ResizeDirection.BottomLeft ||
      this.direction === ResizeDirection.BottomRight ||
      this.options.keepAspectRatio;
  }

  private changesHeight(): boolean {
    return this.direction === ResizeDirection.Top ||
      this.direction === ResizeDirection.Bottom ||
      this.direction === ResizeDirection.TopLeft ||
      this.direction === ResizeDirection.TopRight ||
      this.direction === ResizeDirection.BottomLeft ||
      this.direction === ResizeDirection.BottomRight ||
      this.options.keepAspectRatio;
  }

  private resizesFromLeft(): boolean {
    if (this.direction === ResizeDirection.Left ||
      this.direction === ResizeDirection.TopLeft ||
      this.direction === ResizeDirection.BottomLeft) {
      return true;
    }
    return this.options.keepAspectRatio && this.direction === ResizeDirection.Top;
  }

  private resizesFromTop(): boolean {
    if (this.direction === ResizeDirection.Top ||
      this.direction === ResizeDirection.TopLeft ||
      this.direction === ResizeDirection.TopRight) {
      return true;
    }
    return this.options.keepAspectRatio && this.direction === ResizeDirection.Left;
  }

  private rectEquals(a: Rect, b: Rect): boolean {
    return a.x === b.x && a.y === b.y &&
      a.width === b.width && a.height === b.height;
  }

  private reset(): void {
    this.changed = false;
    this.nodeId = undefined;
    this.children = [];
    this.changedChildIds = [];
    this.resizeExtent = undefined;
  }
}
