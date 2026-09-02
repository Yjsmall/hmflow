import {
  FlowStore, InternalNode, isFlowActivationKey, XYPosition,
} from 'hm-core';
import { DefaultNode, GroupNode, InputNode, OutputNode } from './DefaultNode';
import { NodeDragController } from '../controllers/NodeDragController';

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

  private dragPointer: XYPosition = { x: 0, y: 0 };
  private dragController: NodeDragController = new NodeDragController(new FlowStore());

  private wrapperWidth(): number {
    const width = this.node?.dimensionWidth ?? 0;
    return width > 0 ? width : 150;
  }

  private wrapperHeight(): number {
    const height = this.node?.dimensionHeight ?? 0;
    return height > 0 ? height : 40;
  }

  aboutToAppear(): void {
    this.dragController.setStore(this.store);
  }

  @Monitor('store')
  onStoreChange(): void {
    this.dragController.setStore(this.store);
  }

  aboutToDisappear(): void {
    this.dragController.dispose();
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

  private accessibilityLabel(): string {
    return this.node?.ariaLabel ?? `节点 ${this.node?.id ?? ''}`;
  }

  private gestureWindowPoint(event: BaseGestureEvent): XYPosition | undefined {
    if (event.fingerList.length === 0) {
      return undefined;
    }
    return {
      x: event.fingerList[0].globalX,
      y: event.fingerList[0].globalY,
    };
  }

  private allowsNodeDrag(event: BaseGestureEvent): boolean {
    const point = this.gestureWindowPoint(event);
    return this.node !== undefined && point !== undefined &&
      this.store.nodeInteractionRegistry.allowsNodeDrag(this.node.id, point.x, point.y);
  }

  private blocksNodeTap(event: BaseGestureEvent): boolean {
    const point = this.gestureWindowPoint(event);
    return this.node !== undefined && point !== undefined &&
      this.store.nodeInteractionRegistry.blocksNodeTap(this.node.id, point.x, point.y);
  }

  private handleNodeKey(event: KeyEvent | undefined): void {
    if (event === undefined || event.type !== KeyType.Down ||
      this.node === undefined || !this.store.keyboardAccessible ||
      this.store.keyboardInputActive || !this.node.focusable || !this.store.interactive) {
      return;
    }
    if (isFlowActivationKey(event.keyCode, event.keyText)) {
      this.store.selectNode(this.node.id);
      event.stopPropagation();
    }
  }

  build() {
    Column() {
      if (this.node !== undefined) {
        if (this.node.type !== undefined && this.nodeTypes[this.node.type] !== undefined) {
          this.nodeTypes[this.node.type].builder(this.node)
        } else if (this.node.type === 'input') {
          InputNode({ store: this.store, node: this.node })
        } else if (this.node.type === 'output') {
          OutputNode({ store: this.store, node: this.node })
        } else if (this.node.type === 'group') {
          GroupNode({ store: this.store, node: this.node })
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
    .zIndex(this.node?.z ?? 0)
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
      PanGesture({ fingers: 1, distance: this.store.nodeDragThreshold })
        .tag('hmflow-node-drag')
        .onActionStart((event: GestureEvent) => {
          if (this.node === undefined || !this.allowsNodeDrag(event)) {
            return;
          }
          this.dragPointer = this.pointerInCanvas(event);
          this.dragController.start(this.node.id, this.dragPointer);
        })
        .onActionUpdate((event: GestureEvent) => {
          this.dragPointer = this.pointerInCanvas(event);
          this.dragController.update(
            this.dragPointer,
            { x: event.offsetX, y: event.offsetY },
          );
        })
        .onActionEnd((_event: GestureEvent) => {
          this.dragController.finish();
        })
        .onActionCancel(() => {
          this.dragController.finish();
        })
    )
    .parallelGesture(
      TapGesture({ count: 1 })
        .tag('hmflow-node-tap')
        .onAction((event: GestureEvent) => {
          if (this.node !== undefined && !this.blocksNodeTap(event)) {
            if (this.store.interactive) {
              this.store.clickNode(this.node.id);
            }
          }
        })
    )
    .onGestureJudgeBegin((gestureInfo: GestureInfo, event: BaseGestureEvent) => {
      if (gestureInfo.tag === 'hmflow-node-drag' && !this.allowsNodeDrag(event)) {
        return GestureJudgeResult.REJECT;
      }
      if (gestureInfo.tag === 'hmflow-node-tap' && this.blocksNodeTap(event)) {
        return GestureJudgeResult.REJECT;
      }
      return GestureJudgeResult.CONTINUE;
    })
  }
}
