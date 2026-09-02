import {
  EdgeMarker, EdgePathItem, FlowStore, getEdgeAtPoint, HandleType, MarkerType,
  Position, XYPosition,
} from 'hm-core';
import { ConnectionDragController } from '../controllers/ConnectionDragController';

function markerRenderKey(marker: EdgeMarker | undefined): string {
  if (marker === undefined) {
    return '';
  }
  return `${marker.type}|${marker.color ?? ''}|${marker.width ?? 0}|` +
    `${marker.height ?? 0}|${marker.strokeWidth ?? 0}`;
}

/** Immutable projection key used by both standalone and mixed renderers. */
export function edgeRenderKey(item: EdgePathItem): string {
  return `${item.id}|${item.d}|${item.selected}|${item.animated}|` +
    `${item.type ?? ''}|${item.label ?? ''}|${item.labelX}|${item.labelY}|` +
    `${item.source}|${item.target}|${item.sourceX}|${item.sourceY}|` +
    `${item.targetX}|${item.targetY}|${item.sourcePosition}|${item.targetPosition}|` +
    `${item.interactionWidth}|${item.zIndex}|${item.focusable}|${item.ariaLabel ?? ''}|` +
    `${item.style?.strokeColor ?? ''}|${item.style?.strokeWidth ?? 0}|` +
    `${item.style?.selectedStrokeColor ?? ''}|${item.style?.selectedStrokeWidth ?? 0}|` +
    `${item.style?.dashLength ?? 0}|${item.style?.dashGap ?? 0}|` +
    `${item.labelStyle?.fontSize ?? 0}|${item.labelStyle?.fontColor ?? ''}|` +
    `${item.labelStyle?.backgroundColor ?? ''}|${item.labelStyle?.paddingHorizontal ?? 0}|` +
    `${item.labelStyle?.paddingVertical ?? 0}|${item.labelStyle?.borderRadius ?? 0}|` +
    `${markerRenderKey(item.markerStart)}|${markerRenderKey(item.markerEnd)}|` +
    `${item.renderRevision}`;
}

/** Owns the per-edge animation state so ForEach edges animate independently. */
@ComponentV2
struct AnimatedEdgePath {
  @Param item: EdgePathItem | undefined = undefined;
  @Param color: string = '#b1b1b7';
  @Local dashOffset: number = 0;

  private pathScale(): number {
    return this.getUIContext().vp2px(1);
  }

  build() {
    Path()
      .commands(this.item?.d ?? '')
      .width('100%')
      .height('100%')
      .scale({ x: this.pathScale(), y: this.pathScale(), centerX: 0, centerY: 0 })
      .stroke(this.color)
      .strokeWidth(this.item?.selected
        ? (this.item?.style?.selectedStrokeWidth ?? this.item?.style?.strokeWidth ?? 2)
        : (this.item?.style?.strokeWidth ?? 1.5))
      .strokeDashArray([
        this.item?.style?.dashLength ?? 6,
        this.item?.style?.dashGap ?? 6,
      ])
      .strokeDashOffset(this.dashOffset)
      .fillOpacity(0)
      .strokeLineCap(LineCapStyle.Round)
      .hitTestBehavior(HitTestMode.None)
      .animation({
        duration: 800,
        curve: Curve.Linear,
        iterations: -1,
        playMode: PlayMode.Normal,
      })
      .onAppear(() => {
        this.dashOffset = -24;
      })
  }
}

/** Touch target rendered on a selected edge endpoint. */
@ComponentV2
struct EdgeReconnectHandle {
  @Param store: FlowStore = new FlowStore();
  @Param item: EdgePathItem | undefined = undefined;
  @Param endpoint: HandleType = HandleType.Source;
  @Param radius: number = 7;
  private dragPointer: XYPosition = { x: 0, y: 0 };
  private connectionController: ConnectionDragController =
    new ConnectionDragController(new FlowStore());

  aboutToAppear(): void {
    this.connectionController.setStore(this.store);
  }

  @Monitor('store')
  onStoreChange(): void {
    this.connectionController.setStore(this.store);
  }

  aboutToDisappear(): void {
    this.connectionController.dispose();
  }

  private centerX(): number {
    if (this.item === undefined) {
      return 0;
    }
    return this.endpoint === HandleType.Source ? this.item.sourceX : this.item.targetX;
  }

  private centerY(): number {
    if (this.item === undefined) {
      return 0;
    }
    return this.endpoint === HandleType.Source ? this.item.sourceY : this.item.targetY;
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

  build() {
    Row()
      .width(this.radius * 2)
      .height(this.radius * 2)
      .position({
        x: this.centerX() - this.radius,
        y: this.centerY() - this.radius,
      })
      .borderRadius(this.radius)
      .backgroundColor('#ffffff')
      .border({ width: 2, color: '#1a73e8' })
      .responseRegion({
        x: -this.radius,
        y: -this.radius,
        width: this.radius * 4,
        height: this.radius * 4,
      })
      .priorityGesture(
        PanGesture({ fingers: 1, distance: this.store.connectionDragThreshold })
          .onActionStart((event: GestureEvent) => {
            if (this.item === undefined) {
              return;
            }
            const fallback = this.store.flowToScreenPosition({
              x: this.centerX(), y: this.centerY(),
            });
            this.dragPointer = this.pointerInCanvas(event, fallback);
            this.connectionController.startReconnect(
              this.item.id, this.endpoint, this.dragPointer,
            );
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
          })
      )
  }
}

/**
 * Renders one edge as ArkUI Path components. The `d` strings produced by
 * hm-core are SVG path commands, which Path.commands() consumes directly —
 * the same strings the React version feeds into SVG <path d="...">.
 */
@ComponentV2
export struct EdgeItemRenderer {
  @Param store: FlowStore = new FlowStore();
  @Param item: EdgePathItem | undefined = undefined;
  /** Custom edge builders keyed by FlowEdge.type. */
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};

  private pathScale(): number {
    return this.getUIContext().vp2px(1);
  }

  private edgeColor(item: EdgePathItem): string {
    if (item.selected) {
      return item.style?.selectedStrokeColor ?? item.style?.strokeColor ?? '#1a73e8';
    }
    return item.style?.strokeColor ?? '#b1b1b7';
  }

  private edgeWidth(item: EdgePathItem): number {
    if (item.selected) {
      return item.style?.selectedStrokeWidth ?? item.style?.strokeWidth ?? 2;
    }
    return item.style?.strokeWidth ?? 1.5;
  }

  private handleEdgeKey(item: EdgePathItem, event: KeyEvent | undefined): void {
    if (event === undefined || event.type !== KeyType.Down ||
      !this.store.keyboardAccessible || !item.focusable || !this.store.interactive) {
      return;
    }
    if (event.keyCode === 23 || event.keyCode === 62 || event.keyCode === 66 ||
      event.keyText === 'Enter' || event.keyText === ' ') {
      this.store.toggleEdgeSelected(item.id);
      event.stopPropagation();
    }
  }

  private directionForPosition(position: Position, reverse: boolean): XYPosition {
    let direction: XYPosition;
    switch (position) {
      case Position.Left:
        direction = { x: -1, y: 0 };
        break;
      case Position.Right:
        direction = { x: 1, y: 0 };
        break;
      case Position.Top:
        direction = { x: 0, y: -1 };
        break;
      default:
        direction = { x: 0, y: 1 };
        break;
    }
    if (reverse) {
      return { x: -direction.x, y: -direction.y };
    }
    return direction;
  }

  /**
   * Marker direction points toward the arrow tip. Straight edges use their
   * actual diagonal; routed edges use the first/last handle tangent.
   */
  private markerDirection(item: EdgePathItem, atStart: boolean): XYPosition {
    if (item.type === 'straight') {
      let dx = item.targetX - item.sourceX;
      let dy = item.targetY - item.sourceY;
      const length = Math.sqrt(dx * dx + dy * dy);
      if (length > 0) {
        dx /= length;
        dy /= length;
        return atStart ? { x: -dx, y: -dy } : { x: dx, y: dy };
      }
    }
    if (atStart) {
      return this.directionForPosition(item.sourcePosition, true);
    }
    return this.directionForPosition(item.targetPosition, true);
  }

  /**
   * Converts React Flow's marker viewport into a small path anchored at the
   * edge endpoint. Marker width/height retain their React Flow defaults.
   */
  private markerCommands(item: EdgePathItem, marker: EdgeMarker, atStart: boolean): string {
    const anchorX = atStart ? item.sourceX : item.targetX;
    const anchorY = atStart ? item.sourceY : item.targetY;
    const direction = this.markerDirection(item, atStart);
    const width = marker.width ?? 12.5;
    const height = marker.height ?? 12.5;
    const length = width * 0.4;
    const halfHeight = height * 0.32;
    const baseX = anchorX - direction.x * length;
    const baseY = anchorY - direction.y * length;
    const normalX = -direction.y;
    const normalY = direction.x;
    const firstX = baseX + normalX * halfHeight;
    const firstY = baseY + normalY * halfHeight;
    const secondX = baseX - normalX * halfHeight;
    const secondY = baseY - normalY * halfHeight;
    const close = marker.type === MarkerType.ArrowClosed ? ' Z' : '';
    return `M ${firstX},${firstY} L ${anchorX},${anchorY} L ${secondX},${secondY}${close}`;
  }

  @Builder
  private marker(item: EdgePathItem, marker: EdgeMarker, atStart: boolean) {
    Path()
      .commands(this.markerCommands(item, marker, atStart))
      .width('100%')
      .height('100%')
      .scale({ x: this.pathScale(), y: this.pathScale(), centerX: 0, centerY: 0 })
      .stroke(marker.color ?? this.edgeColor(item))
      .strokeWidth(marker.strokeWidth ?? 1)
      .fill(marker.type === MarkerType.ArrowClosed ?
        (marker.color ?? this.edgeColor(item)) : Color.Transparent)
      .strokeLineCap(LineCapStyle.Round)
      .strokeLineJoin(LineJoinStyle.Round)
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private edge(item: EdgePathItem) {
    Stack() {
      if (item.type !== undefined && this.edgeTypes[item.type] !== undefined) {
        this.edgeTypes[item.type].builder(item)
      } else {
        if (item.animated) {
          AnimatedEdgePath({
            item,
            color: this.edgeColor(item),
          })
        } else {
          Path()
            .commands(item.d)
            .width('100%')
            .height('100%')
            .scale({ x: this.pathScale(), y: this.pathScale(), centerX: 0, centerY: 0 })
            .stroke(this.edgeColor(item))
            .strokeWidth(this.edgeWidth(item))
            .fillOpacity(0)
            .strokeLineCap(LineCapStyle.Round)
            .hitTestBehavior(HitTestMode.None)
        }

        if (item.markerStart !== undefined) {
          this.marker(item, item.markerStart, true)
        }
        if (item.markerEnd !== undefined) {
          this.marker(item, item.markerEnd, false)
        }

        if (item.label !== undefined && item.label.length > 0) {
          Text(item.label)
            .fontSize(item.labelStyle?.fontSize ?? 10)
            .fontColor(item.labelStyle?.fontColor ?? '#333333')
            .backgroundColor(item.labelStyle?.backgroundColor ?? '#ffffff')
            .padding({
              left: item.labelStyle?.paddingHorizontal ?? 4,
              right: item.labelStyle?.paddingHorizontal ?? 4,
              top: item.labelStyle?.paddingVertical ?? 2,
              bottom: item.labelStyle?.paddingVertical ?? 2,
            })
            .borderRadius(item.labelStyle?.borderRadius ?? 2)
            .position({ x: item.labelX, y: item.labelY })
            .translate({ x: '-50%', y: '-50%' })
            .hitTestBehavior(HitTestMode.None)
        }
      }

    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
    .focusable(this.store.keyboardAccessible && item.focusable)
    .accessibilityText(item.ariaLabel ?? `边 ${item.source} 到 ${item.target}`)
    .onKeyEvent((event?: KeyEvent) => {
      this.handleEdgeKey(item, event);
    })
  }

  build() {
    Stack() {
      if (this.item !== undefined) {
        this.edge(this.item)
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
    .zIndex(this.item?.zIndex ?? 0)
  }
}

/** Standalone edge layer retained for direct consumers. */
@ComponentV2
export struct EdgeRenderer {
  @Param store: FlowStore = new FlowStore();
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};

  build() {
    Stack() {
      ForEach(
        this.store.edgePaths,
        (item: EdgePathItem) => {
          EdgeItemRenderer({ store: this.store, item, edgeTypes: this.edgeTypes })
        },
        (item: EdgePathItem) => edgeRenderKey(item),
      )
    }
    .width('100%')
    .height('100%')
    // Let empty edge-layer areas pass through to canvas pan/selection.
    .hitTestBehavior(HitTestMode.Transparent)
    .gesture(
      TapGesture({ count: 1 })
        .onAction((event: GestureEvent) => {
          if (!this.store.interactive || event.fingerList.length === 0) {
            return;
          }
          const finger = event.fingerList[0];
          const point = this.store.screenToFlowPosition({
            x: finger.globalX - this.store.canvasGlobalX,
            y: finger.globalY - this.store.canvasGlobalY,
          });
          const edge = getEdgeAtPoint(this.store.edgePaths, point);
          if (edge !== undefined) {
            this.store.clickEdge(edge.id);
          }
        })
    )
  }
}

/**
 * Reconnect handles are rendered above NodeRenderer. Rendering them inside
 * EdgeRenderer leaves them underneath the node's own connection handles, so
 * a reconnect drag starts a new connection instead.
 */
@ComponentV2
export struct EdgeReconnectRenderer {
  @Param store: FlowStore = new FlowStore();

  @Computed
  get reconnectableEdges(): EdgePathItem[] {
    return this.store.edgePaths.filter((item: EdgePathItem) =>
      item.selected && item.reconnectable);
  }

  build() {
    Stack() {
      ForEach(
        this.reconnectableEdges,
        (item: EdgePathItem) => {
          if (this.store.interactive) {
            EdgeReconnectHandle({
              store: this.store,
              item,
              endpoint: HandleType.Source,
            })
            EdgeReconnectHandle({
              store: this.store,
              item,
              endpoint: HandleType.Target,
            })
          }
        },
        (item: EdgePathItem) => `${item.id}|${item.d}`,
      )
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
