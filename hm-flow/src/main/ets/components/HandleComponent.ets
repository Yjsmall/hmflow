import {
  FlowStore, getHandlePosition, Handle, HandleBounds, HandleType,
  IsValidConnection, Position,
} from 'hm-core';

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

  aboutToAppear(): void {
    this.register();
  }

  aboutToDisappear(): void {
    this.unregisterPrevious();
  }

  @Monitor(
    'store', 'nodeId', 'handleId', 'type',
    'nodeWidth', 'nodeHeight', 'handleSize', 'handlePosition',
    'nodeRelativeX', 'nodeRelativeY', 'isConnectable',
    'isConnectableStart', 'isConnectableEnd', 'isValidConnection',
  )
  onRegistrationParamChange(): void {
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
    return node !== undefined && node.connectable && this.store.interactive &&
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

  private activateClickConnection(): void {
    if (!this.store.connectOnClick || !this.store.interactive) {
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
      !this.store.keyboardAccessible || !this.isConnectable) {
      return;
    }
    if (event.keyCode === 23 || event.keyCode === 62 || event.keyCode === 66 ||
      event.keyText === 'Enter' || event.keyText === ' ') {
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
      // enlarge the touch area for fingers (visual stays 10vp)
      .responseRegion({
        x: -this.handleSize,
        y: -this.handleSize,
        width: this.handleSize * 3,
        height: this.handleSize * 3,
      })
      // Handles must win against both the node drag and the ancestor canvas
      // pan gesture. With normal priority the canvas recognizer can claim the
      // drag first on a physical device.
      .priorityGesture(
        GestureGroup(
          GestureMode.Exclusive,
          PanGesture({ fingers: 1, distance: 1 })
          .onActionStart((_event: GestureEvent) => {
            this.startConnection();
          })
          .onActionUpdate((event: GestureEvent) => {
            if (!this.store.connection.inProgress) {
              return;
            }
            // pointer = drag start anchor + screen delta / zoom (flow coords)
            const zoom = this.store.renderTransform.zoom;
            this.store.updateConnection({
              x: this.store.connection.fromX + event.offsetX / zoom,
              y: this.store.connection.fromY + event.offsetY / zoom,
            });
          })
          .onActionEnd((_event: GestureEvent) => {
            this.store.endConnection();
          })
          .onActionCancel(() => {
            this.store.cancelConnection();
          }),
          TapGesture({ count: 1 })
            .onAction(() => {
              this.activateClickConnection();
            }),
        )
      )
  }
}
