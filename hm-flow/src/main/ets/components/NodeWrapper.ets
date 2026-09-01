import {
  AutoPanResult, calcAutoPan, copyNode, Dimensions, FlowNode, FlowNodeData,
  FlowStore, InternalNode, NodeChange, NodeChangeType, NodePositionChange, XYPosition,
} from 'hm-core';
import { DefaultNode } from './DefaultNode';

/**
 * Positions a node inside the viewport (flow coordinates) and reports its
 * measured size back to the store (replacing ResizeObserver).
 * Custom node types are dispatched through the nodeTypes builder registry.
 *
 * Node dragging re-implements @xyflow/system's XYDrag (d3-drag):
 * the screen-space pan delta is converted to flow coordinates by dividing
 * by the current zoom. Dragging a selected node moves the whole selection
 * (multi-drag); a tap toggles the node's selection.
 */
@ComponentV2
export struct NodeWrapper {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};

  /** Positions of all dragged nodes captured at drag start (flow coords). */
  private dragStartPositions: Map<string, XYPosition> = new Map<string, XYPosition>();
  private dragPointer: XYPosition = { x: 0, y: 0 };
  private dragDelta: XYPosition = { x: 0, y: 0 };
  private autoPanFlowOffset: XYPosition = { x: 0, y: 0 };
  private autoPanTimer: number = -1;
  private autoPanViewportActive: boolean = false;
  private dragActive: boolean = false;

  private wrapperWidth(): number {
    const width = this.node?.dimensionWidth ?? 0;
    return width > 0 ? width : 150;
  }

  private wrapperHeight(): number {
    const height = this.node?.dimensionHeight ?? 0;
    return height > 0 ? height : 40;
  }

  aboutToDisappear(): void {
    this.finishDrag();
  }

  private pointerInCanvas(event: GestureEvent): XYPosition {
    if (event.fingerList.length === 0) {
      return this.dragPointer;
    }
    return {
      x: event.fingerList[0].globalX - this.store.canvasGlobalX,
      y: event.fingerList[0].globalY - this.store.canvasGlobalY,
    };
  }

  private updateDraggedNodes(): void {
    this.store.moveNodesBy(this.dragStartPositions, {
      x: this.dragDelta.x + this.autoPanFlowOffset.x,
      y: this.dragDelta.y + this.autoPanFlowOffset.y,
    });
  }

  private startAutoPan(): void {
    this.stopAutoPan();
    if (!this.store.autoPanOnNodeDrag) {
      return;
    }
    this.autoPanTimer = setInterval(() => {
      if (this.node === undefined || !this.node.dragging) {
        return;
      }
      const bounds: Dimensions = { width: this.store.width, height: this.store.height };
      const movement: AutoPanResult = calcAutoPan(
        this.dragPointer,
        bounds,
        this.store.autoPanSpeed,
        this.store.autoPanDistance,
      );
      if (movement.x === 0 && movement.y === 0) {
        return;
      }
      if (!this.autoPanViewportActive) {
        this.autoPanViewportActive = true;
        this.store.beginViewportChange();
      }
      this.store.panBy(movement);
      const zoom = this.store.viewport.zoom;
      this.autoPanFlowOffset.x -= movement.x / zoom;
      this.autoPanFlowOffset.y -= movement.y / zoom;
      this.updateDraggedNodes();
    }, 16);
  }

  private stopAutoPan(): void {
    if (this.autoPanTimer >= 0) {
      clearInterval(this.autoPanTimer);
      this.autoPanTimer = -1;
    }
    if (this.autoPanViewportActive) {
      this.autoPanViewportActive = false;
      this.store.endViewportChange();
    }
  }

  private eventNode(node: InternalNode): FlowNode<FlowNodeData> {
    const eventNode = copyNode(node.userNode);
    eventNode.position = { x: node.position.x, y: node.position.y };
    eventNode.selected = node.selected;
    eventNode.dragging = node.dragging;
    return eventNode;
  }

  private eventDraggedNodes(): FlowNode<FlowNodeData>[] {
    const nodes: FlowNode<FlowNodeData>[] = [];
    this.dragStartPositions.forEach((_position: XYPosition, id: string) => {
      const node = this.store.nodeLookup.get(id);
      if (node !== undefined) {
        nodes.push(this.eventNode(node));
      }
    });
    return nodes;
  }

  private accessibilityLabel(): string {
    return this.node?.ariaLabel ?? `节点 ${this.node?.id ?? ''}`;
  }

  private handleNodeKey(event: KeyEvent | undefined): void {
    if (event === undefined || event.type !== KeyType.Down ||
      this.node === undefined || !this.store.keyboardAccessible ||
      !this.node.focusable || !this.store.interactive) {
      return;
    }
    if (event.keyCode === 23 || event.keyCode === 62 || event.keyCode === 66 ||
      event.keyText === 'Enter' || event.keyText === ' ') {
      this.store.toggleNodeSelected(this.node.id);
      event.stopPropagation();
    }
  }

  private emitDragEnd(): void {
    const changes: NodeChange<FlowNodeData>[] = [];
    this.dragStartPositions.forEach((_start: XYPosition, id: string) => {
      const moved = this.store.nodeLookup.get(id);
      if (moved !== undefined) {
        const change: NodePositionChange = {
          id,
          type: NodeChangeType.Position,
          position: { x: moved.position.x, y: moved.position.y },
          dragging: false,
        };
        changes.push(change);
      }
    });
    if (changes.length > 0) {
      this.store.applyNodeChangesToStore(changes);
    }
  }

  /** Commit the last visible drag position for both end and cancellation. */
  private finishDrag(): void {
    this.stopAutoPan();
    if (!this.dragActive) {
      return;
    }
    this.dragActive = false;
    if (this.node !== undefined) {
      this.node.dragging = false;
      this.store.onNodeDragStop?.(
        this.eventNode(this.node),
        this.eventDraggedNodes(),
      );
    }
    // A cancelled recognizer may already have moved internal nodes. Emitting
    // their final positions keeps a controlled host on the same state.
    this.emitDragEnd();
  }

  build() {
    Column() {
      if (this.node !== undefined) {
        if (this.node.type !== undefined && this.nodeTypes[this.node.type] !== undefined) {
          this.nodeTypes[this.node.type].builder(this.node)
        } else {
          DefaultNode({ store: this.store, node: this.node })
        }
      }
    }
    .position({
      x: this.node?.positionAbsolute.x ?? 0,
      y: this.node?.positionAbsolute.y ?? 0,
    })
    // Explicit size + absolute position keeps the wrapper's top-left in flow
    // coordinates. `offset` would start from Stack's centered layout slot.
    .width(this.wrapperWidth())
    .height(this.wrapperHeight())
    .onAreaChange((_old: Area, area: Area) => {
      const width = area.width as number;
      const height = area.height as number;
      // Skip degenerate reports (fully clipped node) so the last good
      // measurement survives; see FlowStore.updateNodeMeasured.
      if (this.node !== undefined && width > 0 && height > 0) {
        this.store.updateNodeMeasured(this.node.id, width, height);
      }
    })
    .focusable(this.store.keyboardAccessible && (this.node?.focusable ?? true))
    .focusOnTouch(true)
    .accessibilityGroup(true)
    .accessibilityText(this.accessibilityLabel())
    .onKeyEvent((event?: KeyEvent) => {
      this.handleNodeKey(event);
    })
    .gesture(
      // Keep the threshold aligned with the canvas PanGesture. A larger
      // threshold lets the ancestor canvas recognizer win first on device,
      // which turns a node drag into a viewport pan.
      PanGesture({ fingers: 1, distance: 1 })
        .onActionStart((event: GestureEvent) => {
          if (this.node === undefined || !this.node.draggable || !this.store.interactive) {
            return;
          }
          // dragging a selected node moves the whole selection
          if (this.node.selected) {
            this.dragStartPositions = this.store.snapshotSelectedPositions();
          } else {
            this.dragStartPositions = new Map<string, XYPosition>();
            this.dragStartPositions.set(this.node.id, {
              x: this.node.position.x,
              y: this.node.position.y,
            });
          }
          this.dragPointer = this.pointerInCanvas(event);
          this.dragDelta = { x: 0, y: 0 };
          this.autoPanFlowOffset = { x: 0, y: 0 };
          this.node.dragging = true;
          this.dragActive = true;
          this.startAutoPan();
          this.store.onNodeDragStart?.(
            this.eventNode(this.node),
            this.eventDraggedNodes(),
          );
        })
        .onActionUpdate((event: GestureEvent) => {
          if (!this.dragActive || this.node === undefined) {
            return;
          }
          const zoom = this.store.viewport.zoom;
          this.dragPointer = this.pointerInCanvas(event);
          this.dragDelta = { x: event.offsetX / zoom, y: event.offsetY / zoom };
          this.updateDraggedNodes();
          this.store.onNodeDrag?.(
            this.eventNode(this.node),
            this.eventDraggedNodes(),
          );
        })
        .onActionEnd((_event: GestureEvent) => {
          this.finishDrag();
        })
        .onActionCancel(() => {
          this.finishDrag();
        })
    )
    .parallelGesture(
      TapGesture({ count: 1 })
        .onAction(() => {
          if (this.node !== undefined) {
            if (this.store.interactive) {
              this.store.toggleNodeSelected(this.node.id);
            }
          }
        })
    )
  }
}
