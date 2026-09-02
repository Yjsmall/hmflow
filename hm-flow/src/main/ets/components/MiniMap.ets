import {
  flowRectToMiniMap, FlowStore, getBoundsOfRects, getInternalNodesBounds,
  getMiniMapTransform, getViewportRect, InternalNode, MiniMapTransform,
  miniMapPointToFlow, Rect, Transform, XYPosition,
} from 'hm-core';

@ComponentV2
struct MiniMapNodeView {
  @Param node: InternalNode | undefined = undefined;
  @Param mapTransform: MiniMapTransform = { scale: 1, offsetX: 0, offsetY: 0 };
  @Param nodeColor: string = '#b8b8c0';
  @Param selectedNodeColor: string = '#1a73e8';

  @Computed
  get rect(): Rect {
    if (this.node === undefined) {
      return { x: 0, y: 0, width: 0, height: 0 };
    }
    return flowRectToMiniMap({
      x: this.node.positionAbsolute.x,
      y: this.node.positionAbsolute.y,
      width: this.node.dimensionWidth,
      height: this.node.dimensionHeight,
    }, this.mapTransform);
  }

  build() {
    Column()
      .width(Math.max(this.rect.width, 2))
      .height(Math.max(this.rect.height, 2))
      .position({ x: this.rect.x, y: this.rect.y })
      .backgroundColor(this.node?.selected ? this.selectedNodeColor : this.nodeColor)
      .borderRadius(1)
      .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * Touch-first overview map for HmFlow.
 *
 * Visible nodes and the main viewport are mapped into one stable, uniformly
 * scaled coordinate system. Tapping or dragging the map centers the main
 * viewport on the corresponding flow-space point.
 */
@ComponentV2
export struct MiniMap {
  @Param store: FlowStore = new FlowStore();
  @Param miniMapWidth: number = 180;
  @Param miniMapHeight: number = 120;
  @Param mapPadding: number = 8;
  @Param pannable: boolean = true;
  @Param zoomable: boolean = false;
  @Param mapBackgroundColor: string = '#ffffff';
  @Param nodeColor: string = '#b8b8c0';
  @Param selectedNodeColor: string = '#1a73e8';
  @Param viewportColor: string = 'rgba(26, 115, 232, 0.10)';
  @Param viewportStrokeColor: string = '#1a73e8';

  private gestureTransform: MiniMapTransform = { scale: 1, offsetX: 0, offsetY: 0 };
  private pinchStartTransform: Transform = { x: 0, y: 0, zoom: 1 };

  @Computed
  get visibleNodes(): InternalNode[] {
    const nodes: InternalNode[] = [];
    this.store.nodeList.forEach((node: InternalNode) => {
      if (!node.hidden) {
        nodes.push(node);
      }
    });
    return nodes;
  }

  @Computed
  get viewportFlowRect(): Rect {
    return getViewportRect(
      this.store.renderTransform,
      this.store.width,
      this.store.height,
    );
  }

  @Computed
  get flowBounds(): Rect {
    // Keep a dependency on lookup swaps while getInternalNodesBounds reads
    // each observable node's position/dimensions.
    const version = this.store.lookupVersion;
    if (version < 0 || this.visibleNodes.length === 0) {
      return this.viewportFlowRect;
    }
    const nodeBounds = getInternalNodesBounds(
      this.store.nodeLookup,
      (node: InternalNode) => !node.hidden,
    );
    return getBoundsOfRects(nodeBounds, this.viewportFlowRect);
  }

  @Computed
  get mapTransform(): MiniMapTransform {
    return getMiniMapTransform(
      this.flowBounds,
      this.miniMapWidth,
      this.miniMapHeight,
      this.mapPadding,
    );
  }

  @Computed
  get viewportMapRect(): Rect {
    return flowRectToMiniMap(this.viewportFlowRect, this.mapTransform);
  }

  private localPoint(event: GestureEvent): XYPosition {
    if (event.fingerList.length > 0) {
      return {
        x: event.fingerList[0].localX,
        y: event.fingerList[0].localY,
      };
    }
    return { x: this.miniMapWidth / 2, y: this.miniMapHeight / 2 };
  }

  private centerAt(event: GestureEvent, transform: MiniMapTransform): void {
    if (!this.pannable) {
      return;
    }
    const flowPoint = miniMapPointToFlow(this.localPoint(event), transform);
    this.store.setCenter(flowPoint.x, flowPoint.y);
  }

  private startPinch(): void {
    if (!this.zoomable) {
      return;
    }
    this.pinchStartTransform = this.store.viewport.transform;
    this.store.beginViewportChange();
  }

  private updatePinch(event: GestureEvent): void {
    if (!this.zoomable) {
      return;
    }
    const flowPoint = miniMapPointToFlow({
      x: event.pinchCenterX,
      y: event.pinchCenterY,
    }, this.mapTransform);
    this.store.pinchTo(
      event.scale,
      this.store.flowToScreenPosition(flowPoint),
      this.pinchStartTransform,
    );
  }

  build() {
    Stack() {
      ForEach(
        this.visibleNodes,
        (node: InternalNode) => {
          MiniMapNodeView({
            node,
            mapTransform: this.mapTransform,
            nodeColor: this.nodeColor,
            selectedNodeColor: this.selectedNodeColor,
          })
        },
        (node: InternalNode) => node.id,
      )

      Column()
        .width(Math.max(this.viewportMapRect.width, 1))
        .height(Math.max(this.viewportMapRect.height, 1))
        .position({ x: this.viewportMapRect.x, y: this.viewportMapRect.y })
        .backgroundColor(this.viewportColor)
        .border({ width: 1, color: this.viewportStrokeColor })
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.miniMapWidth)
    .height(this.miniMapHeight)
    .backgroundColor(this.mapBackgroundColor)
    .border({ width: 1, color: '#d7d7dc' })
    .borderRadius(6)
    .clip(true)
    .accessibilityText('流程缩略图')
    .hitTestBehavior(HitTestMode.Default)
    .gesture(
      GestureGroup(
        GestureMode.Parallel,
        GestureGroup(
          GestureMode.Exclusive,
          PanGesture({ fingers: 1, distance: 2 })
            .onActionStart((event: GestureEvent) => {
              this.gestureTransform = this.mapTransform;
              this.centerAt(event, this.gestureTransform);
            })
            .onActionUpdate((event: GestureEvent) => {
              this.centerAt(event, this.gestureTransform);
            }),
          TapGesture({ count: 1 })
            .onAction((event: GestureEvent) => {
              this.centerAt(event, this.mapTransform);
            }),
        ),
        PinchGesture({ fingers: 2 })
          .onActionStart(() => this.startPinch())
          .onActionUpdate((event: GestureEvent) => this.updatePinch(event))
          .onActionEnd(() => this.store.endViewportChange())
          .onActionCancel(() => this.store.endViewportChange()),
      )
    )
  }
}
