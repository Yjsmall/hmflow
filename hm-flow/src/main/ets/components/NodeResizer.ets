import {
  FlowStore, InternalNode, ResizeDirection,
} from 'hm-core';
import {
  ResizeController, ResizeControllerOptions,
} from '../controllers/ResizeController';

const RESIZE_DIRECTIONS: ResizeDirection[] = [
  ResizeDirection.TopLeft,
  ResizeDirection.Top,
  ResizeDirection.TopRight,
  ResizeDirection.Right,
  ResizeDirection.BottomRight,
  ResizeDirection.Bottom,
  ResizeDirection.BottomLeft,
  ResizeDirection.Left,
];

@ComponentV2
struct NodeResizeHandle {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;
  @Param resizeDirection: ResizeDirection = ResizeDirection.BottomRight;
  @Param minWidth: number = 40;
  @Param minHeight: number = 24;
  @Param maxWidth: number = Number.MAX_VALUE;
  @Param maxHeight: number = Number.MAX_VALUE;
  @Param keepAspectRatio: boolean = false;
  @Param color: string = '#1a73e8';

  private resizeController: ResizeController = new ResizeController(new FlowStore());

  aboutToAppear(): void {
    this.resizeController.setStore(this.store);
  }

  @Monitor('store')
  onStoreChange(): void {
    this.resizeController.setStore(this.store);
  }

  aboutToDisappear(): void {
    this.resizeController.dispose();
  }

  private handleSize(): number {
    return 10 / this.store.renderTransform.zoom;
  }

  private handleX(): number {
    const width = this.node?.dimensionWidth ?? 0;
    const size = this.handleSize();
    switch (this.resizeDirection) {
      case ResizeDirection.TopLeft:
      case ResizeDirection.Left:
      case ResizeDirection.BottomLeft:
        return -size / 2;
      case ResizeDirection.TopRight:
      case ResizeDirection.Right:
      case ResizeDirection.BottomRight:
        return width - size / 2;
      default:
        return width / 2 - size / 2;
    }
  }

  private handleY(): number {
    const height = this.node?.dimensionHeight ?? 0;
    const size = this.handleSize();
    switch (this.resizeDirection) {
      case ResizeDirection.TopLeft:
      case ResizeDirection.Top:
      case ResizeDirection.TopRight:
        return -size / 2;
      case ResizeDirection.BottomLeft:
      case ResizeDirection.Bottom:
      case ResizeDirection.BottomRight:
        return height - size / 2;
      default:
        return height / 2 - size / 2;
    }
  }

  private controllerOptions(): ResizeControllerOptions {
    const options = new ResizeControllerOptions();
    options.minWidth = this.minWidth;
    options.minHeight = this.minHeight;
    options.maxWidth = this.maxWidth;
    options.maxHeight = this.maxHeight;
    options.keepAspectRatio = this.keepAspectRatio;
    return options;
  }

  build() {
    Row()
      .width(this.handleSize())
      .height(this.handleSize())
      .position({ x: this.handleX(), y: this.handleY() })
      .backgroundColor('#ffffff')
      .border({
        width: 1.5 / this.store.renderTransform.zoom,
        color: this.color,
      })
      .borderRadius(2 / this.store.renderTransform.zoom)
      .responseRegion({
        x: (this.handleSize() - 48 / this.store.renderTransform.zoom) / 2,
        y: (this.handleSize() - 48 / this.store.renderTransform.zoom) / 2,
        width: 48 / this.store.renderTransform.zoom,
        height: 48 / this.store.renderTransform.zoom,
      })
      .priorityGesture(
        PanGesture({ fingers: 1, distance: 1 })
          .onActionStart((_event: GestureEvent) => {
            if (this.node === undefined) {
              return;
            }
            this.resizeController.start(
              this.node.id,
              this.resizeDirection,
              this.controllerOptions(),
            );
          })
          .onActionUpdate((event: GestureEvent) => {
            this.resizeController.update({ x: event.offsetX, y: event.offsetY });
          })
          .onActionEnd((_event: GestureEvent) => {
            this.resizeController.finish();
          })
          .onActionCancel(() => {
            this.resizeController.finish();
          })
      )
  }
}

/**
 * Eight-handle flow-space resizer. Handle visuals are inverse-scaled so they
 * stay touchable at every viewport zoom.
 */
@ComponentV2
export struct NodeResizer {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;
  @Param minWidth: number = 40;
  @Param minHeight: number = 24;
  @Param maxWidth: number = Number.MAX_VALUE;
  @Param maxHeight: number = Number.MAX_VALUE;
  @Param keepAspectRatio: boolean = false;
  @Param color: string = '#1a73e8';

  build() {
    Stack() {
      Column()
        .width(this.node?.dimensionWidth ?? 0)
        .height(this.node?.dimensionHeight ?? 0)
        .border({
          width: 1 / this.store.renderTransform.zoom,
          color: this.color,
          style: BorderStyle.Dashed,
        })
        .hitTestBehavior(HitTestMode.None)

      ForEach(
        RESIZE_DIRECTIONS,
        (direction: ResizeDirection) => {
          NodeResizeHandle({
            store: this.store,
            node: this.node,
            resizeDirection: direction,
            minWidth: this.minWidth,
            minHeight: this.minHeight,
            maxWidth: this.maxWidth,
            maxHeight: this.maxHeight,
            keepAspectRatio: this.keepAspectRatio,
            color: this.color,
          })
        },
        (direction: ResizeDirection) => direction,
      )
    }
    .width(this.node?.dimensionWidth ?? 0)
    .height(this.node?.dimensionHeight ?? 0)
    .position({
      x: this.node?.positionAbsolute.x ?? 0,
      y: this.node?.positionAbsolute.y ?? 0,
    })
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/** Renders resizers for selected, resizable nodes. */
@ComponentV2
export struct NodeResizerRenderer {
  @Param store: FlowStore = new FlowStore();
  @Param resizerEnabled: boolean = false;
  @Param minWidth: number = 40;
  @Param minHeight: number = 24;
  @Param maxWidth: number = Number.MAX_VALUE;
  @Param maxHeight: number = Number.MAX_VALUE;
  @Param keepAspectRatio: boolean = false;

  build() {
    Stack() {
      if (this.resizerEnabled) {
        ForEach(
          this.store.visibleNodes,
          (node: InternalNode) => {
            if (node.selected && node.resizable && !node.hidden) {
              NodeResizer({
                store: this.store,
                node,
                minWidth: this.minWidth,
                minHeight: this.minHeight,
                maxWidth: this.maxWidth,
                maxHeight: this.maxHeight,
                keepAspectRatio: this.keepAspectRatio,
              })
            }
          },
          (node: InternalNode) => node.id,
        )
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
