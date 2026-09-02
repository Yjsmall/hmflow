import {
  FlowStore, NodeInteractionBounds, NodeInteractionRole,
} from 'hm-core';

/**
 * Wraps interactive content inside a custom node.
 * Protected regions keep child controls from starting node gestures; drag-handle
 * regions make the node draggable only from one or more explicitly registered areas.
 */
@ComponentV2
export struct NodeInteractionRegion {
  @Param store: FlowStore = new FlowStore();
  @Param nodeId: string = '';
  @Param regionId: string = '';
  @Param role: NodeInteractionRole = NodeInteractionRole.Protected;
  @Param blockWheel: boolean = true;
  @Param blockShortcuts: boolean = true;
  @Param content: WrappedBuilder<[]> | undefined = undefined;

  private registeredStore: FlowStore | undefined = undefined;
  private registeredNodeId: string = '';
  private registeredRegionId: string = '';
  private windowX: number = 0;
  private windowY: number = 0;
  private regionWidth: number = 0;
  private regionHeight: number = 0;

  aboutToDisappear(): void {
    this.unregisterPrevious();
  }

  @Monitor('store', 'nodeId', 'regionId', 'role', 'blockWheel')
  onRegistrationParamChange(): void {
    this.registerCurrent();
  }

  private unregisterPrevious(): void {
    if (this.registeredStore !== undefined) {
      this.registeredStore.unregisterNodeInteraction(
        this.registeredNodeId,
        this.registeredRegionId,
      );
      this.registeredStore = undefined;
    }
  }

  private registerCurrent(): void {
    const identityChanged = this.registeredStore !== undefined &&
      (this.registeredStore !== this.store || this.registeredNodeId !== this.nodeId ||
        this.registeredRegionId !== this.regionId);
    if (identityChanged) {
      this.unregisterPrevious();
    }
    if (this.nodeId === '' || this.regionId === '' ||
      this.regionWidth <= 0 || this.regionHeight <= 0) {
      return;
    }
    const bounds: NodeInteractionBounds = {
      nodeId: this.nodeId,
      regionId: this.regionId,
      role: this.role,
      x: this.windowX,
      y: this.windowY,
      width: this.regionWidth,
      height: this.regionHeight,
      blockWheel: this.blockWheel,
    };
    this.store.registerNodeInteraction(bounds);
    this.registeredStore = this.store;
    this.registeredNodeId = this.nodeId;
    this.registeredRegionId = this.regionId;
  }

  build() {
    Stack() {
      if (this.content !== undefined) {
        this.content.builder()
      }
    }
    .onAreaChange((_old: Area, area: Area) => {
      this.windowX = area.globalPosition.x as number;
      this.windowY = area.globalPosition.y as number;
      this.regionWidth = area.width as number;
      this.regionHeight = area.height as number;
      this.registerCurrent();
    })
    .onKeyEvent((event?: KeyEvent) => {
      if (event !== undefined && this.blockShortcuts) {
        event.stopPropagation();
      }
    })
  }
}
