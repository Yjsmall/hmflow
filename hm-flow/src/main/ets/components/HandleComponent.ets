import {
  FlowStore, getHandlePosition, Handle, HandleBounds, HandleType,
  IsValidConnection, isFlowActivationKey, Position, XYPosition,
} from 'hm-core';
import { ConnectionDragController } from '../controllers/ConnectionDragController';

/**
 * Connection anchor on a node. Registers its bounds into the store's
 * HandleRegistry (replacing @xyflow/system's document.querySelector lookup).
 *
 * Bounds are derived from the node's measured size + the handle's side,
 * in node-relative flow coordinates.
 */
@ComponentV2
export struct HandleComponent {
  @Param store: FlowStore = new FlowStore();
  @Param nodeId: string = '';
  @Param handleId: string = '';
  @Param type: HandleType = HandleType.Source;
  @Param handlePosition: Position = Position.Right;
  @Param nodeWidth: number = 0;
  @Param nodeHeight: number = 0;
  @Param handleSize: number = 10;
  /** Optional handle center in node-relative coordinates. */
  @Param nodeRelativeX: number | undefined = undefined;
  @Param nodeRelativeY: number | undefined = undefined;
  @Param isConnectable: boolean = true;
  @Param isConnectableStart: boolean = true;
  @Param isConnectableEnd: boolean = true;
  @Param isValidConnection: IsValidConnection | undefined = undefined;

  private registeredStore: FlowStore | undefined = undefined;
  private registeredNodeId: string = '';
  private registeredHandleId: string | undefined = undefined;
  private registeredType: HandleType = HandleType.Source;
  private isRegistered: boolean = false;
  private dragPointer: XYPosition = { x: 0, y: 0 };
  private connectionController: ConnectionDragController =
    new ConnectionDragController(new FlowStore());

  aboutToAppear(): void {
    this.connectionController.setStore(this.store);
    this.register();
  }

  aboutToDisappear(): void {
    this.connectionController.dispose();
    this.unregisterPrevious();
  }

  @Monitor(
    'store', 'nodeId', 'handleId', 'type',
    'nodeWidth', 'nodeHeight', 'handleSize', 'handlePosition',
    'nodeRelativeX', 'nodeRelativeY', 'isConnectable',
    'isConnectableStart', 'isConnectableEnd', 'isValidConnection',
  )
  onRegistrationParamChange(): void {
    this.connectionController.setStore(this.store);
    this.register();
  }

  private unregisterPrevious(): void {
    if (!this.isRegistered || this.registeredStore === undefined) {
      return;
    }
    this.registeredStore.unregisterHandle(
      this.registeredNodeId,
      this.registeredHandleId,
      this.registeredType,
    );
    this.registeredStore = undefined;
    this.isRegistered = false;
  }

  /** Top-left of the handle bounds, node-relative flow coordinates. */
  private boundsX(): number {
    const half = this.handleSize / 2;
    if (this.nodeRelativeX !== undefined) {
      return this.nodeRelativeX - half;
    }
    switch (this.handlePosition) {
      case Position.Right:
        return this.nodeWidth - half;
      case Position.Left:
        return -half;
      default:
        return this.nodeWidth / 2 - half;
    }
  }

  private boundsY(): number {
    const half = this.handleSize / 2;
    if (this.nodeRelativeY !== undefined) {
      return this.nodeRelativeY - half;
    }
    switch (this.handlePosition) {
      case Position.Bottom:
        return this.nodeHeight - half;
      case Position.Top:
        return -half;
      default:
        return this.nodeHeight / 2 - half;
    }
  }

  private register(): void {
    const currentHandleId = this.handleId === '' ? undefined : this.handleId;
    const registrationChanged = this.isRegistered &&
      (this.registeredStore !== this.store || this.registeredNodeId !== this.nodeId ||
        this.registeredHandleId !== currentHandleId || this.registeredType !== this.type);
    if (registrationChanged) {
      this.unregisterPrevious();
    }
    if (this.nodeId === '' || this.nodeWidth <= 0 || this.nodeHeight <= 0) {
      this.unregisterPrevious();
      return;
    }
    const bounds: HandleBounds = {
      nodeId: this.nodeId,
      handleId: currentHandleId,
      type: this.type,
      position: this.handlePosition,
      x: this.boundsX(),
      y: this.boundsY(),
      width: this.handleSize,
      height: this.handleSize,
      isConnectable: this.isConnectable,
      isConnectableStart: this.isConnectableStart,
      isConnectableEnd: this.isConnectableEnd,
      isValidConnection: this.isValidConnection,
    };
    this.store.registerHandle(bounds);
    this.registeredStore = this.store;
    this.registeredNodeId = this.nodeId;
    this.registeredHandleId = currentHandleId;
    this.registeredType = this.type;
    this.isRegistered = true;
  }

  private canStart(): boolean {
    const node = this.store.nodeLookup.get(this.nodeId);
    return node !== undefined && node.connectable && this.store.nodesConnectable &&
      this.store.interactive &&
      this.isConnectable && this.isConnectableStart;
  }

  private startConnection(): void {
    if (!this.canStart()) {
      return;
    }
    const node = this.store.nodeLookup.get(this.nodeId);
    if (node === undefined) {
      return;
    }
    const handle: Handle = {
      id: this.handleId === '' ? undefined : this.handleId,
      nodeId: this.nodeId,
      x: this.boundsX(),
      y: this.boundsY(),
      position: this.handlePosition,
      type: this.type,
      width: this.handleSize,
      height: this.handleSize,
      isConnectable: this.isConnectable,
      isConnectableStart: this.isConnectableStart,
      isConnectableEnd: this.isConnectableEnd,
      isValidConnection: this.isValidConnection,
    };
    const anchor = getHandlePosition(node, handle, this.handlePosition);
    this.store.startConnection(
      this.nodeId,
      this.handleId === '' ? undefined : this.handleId,
      this.type,
      this.handlePosition,
      anchor,
      this.isValidConnection,
    );
  }

  private pointerInCanvas(event: GestureEvent, fallback: XYPosition): XYPosition {
    if (event.fingerList.length === 0) {
      return fallback;
    }
    return {
      x: event.fingerList[0].globalX - this.store.canvasGlobalX,
      y: event.fingerList[0].globalY - this.store.canvasGlobalY,
    };
  }

  private startDragConnection(event: GestureEvent): void {
    if (!this.canStart()) {
      return;
    }
    const node = this.store.nodeLookup.get(this.nodeId);
    if (node === undefined) {
      return;
    }
    const handle: Handle = {
      id: this.handleId === '' ? undefined : this.handleId,
      nodeId: this.nodeId,
      x: this.boundsX(),
      y: this.boundsY(),
      position: this.handlePosition,
      type: this.type,
      width: this.handleSize,
      height: this.handleSize,
      isConnectable: this.isConnectable,
      isConnectableStart: this.isConnectableStart,
      isConnectableEnd: this.isConnectableEnd,
      isValidConnection: this.isValidConnection,
    };
    const anchor = getHandlePosition(node, handle, this.handlePosition);
    const fallback = this.store.flowToScreenPosition(anchor);
    this.dragPointer = this.pointerInCanvas(event, fallback);
    this.connectionController.startConnection({
      nodeId: this.nodeId,
      handleId: this.handleId === '' ? undefined : this.handleId,
      type: this.type,
      position: this.handlePosition,
      anchor,
      isValidConnection: this.isValidConnection,
    }, this.dragPointer);
  }

  private activateClickConnection(): void {
    if (!this.store.connectOnClick || !this.store.nodesConnectable || !this.store.interactive) {
      return;
    }
    if (this.store.connection.inProgress) {
      this.store.endConnectionAtHandle(
        this.nodeId,
        this.handleId === '' ? undefined : this.handleId,
        this.type,
      );
    } else {
      this.startConnection();
    }
  }

  private handleKeyEvent(event: KeyEvent | undefined): void {
    if (event === undefined || event.type !== KeyType.Down ||
      !this.store.keyboardAccessible || this.store.keyboardInputActive || !this.isConnectable) {
      return;
    }
    if (isFlowActivationKey(event.keyCode, event.keyText)) {
      this.activateClickConnection();
      event.stopPropagation();
    }
  }

  build() {
    Row()
      .width(this.handleSize)
      .height(this.handleSize)
      .borderRadius(this.handleSize / 2)
      .backgroundColor('#ffffff')
      .border({ width: 1.5, color: this.type === HandleType.Source ? '#1a73e8' : '#7a7a7a' })
      .opacity(this.isConnectable ? 1 : 0.45)
      .focusable(this.store.keyboardAccessible && this.isConnectable)
      .accessibilityText(
        `${this.type === HandleType.Source ? '输出' : '输入'}连接点 ${this.handleId}`,
      )
      .onKeyEvent((event?: KeyEvent) => {
        this.handleKeyEvent(event);
      })
      .position({ x: this.boundsX(), y: this.boundsY() })
      // Keep a 48vp screen-space target while the visual remains compact.
      .responseRegion({
        x: (this.handleSize - 48 / this.store.renderTransform.zoom) / 2,
        y: (this.handleSize - 48 / this.store.renderTransform.zoom) / 2,
        width: 48 / this.store.renderTransform.zoom,
        height: 48 / this.store.renderTransform.zoom,
      })
      // Handles must win against both the node drag and the ancestor canvas
      // pan gesture. With normal priority the canvas recognizer can claim the
      // drag first on a physical device.
      .priorityGesture(
        GestureGroup(
          GestureMode.Exclusive,
          PanGesture({ fingers: 1, distance: this.store.connectionDragThreshold })
          .onActionStart((event: GestureEvent) => {
            this.startDragConnection(event);
          })
          .onActionUpdate((event: GestureEvent) => {
            this.dragPointer = this.pointerInCanvas(event, this.dragPointer);
            this.connectionController.update(this.dragPointer);
          })
          .onActionEnd((event: GestureEvent) => {
            this.dragPointer = this.pointerInCanvas(event, this.dragPointer);
            this.connectionController.update(this.dragPointer);
            this.connectionController.finish();
          })
          .onActionCancel(() => {
            this.connectionController.cancel();
          }),
          TapGesture({ count: 1 })
            .onAction(() => {
              this.activateClickConnection();
            }),
        )
      )
  }
}
