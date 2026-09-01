import {
  AutoPanResult, calcAutoPan, Dimensions, EdgePathItem, FlowStore, InternalNode,
  Position, SelectionMode, Transform, XYPosition,
} from 'hm-core';
import { ViewportComponent } from './ViewportComponent';
import { Background, BackgroundVariant } from './Background';
import { ToolbarOverlay } from './Toolbars';

/**
 * Measures the canvas, hosts the viewport and the canvas-level gestures.
 *
 * Pan/zoom re-implements @xyflow/system's XYPanZoom (d3-zoom) with ArkUI
 * gestures: PanGesture for translation, PinchGesture for scale around the
 * pinch center. When `selectMode` is on, the same pan gesture drives a
 * box selection instead (touch UIs have no shift-click).
 */
@ComponentV2
export struct GraphView {
  @Param store: FlowStore = new FlowStore();
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};
  @Param showNodeResizer: boolean = false;
  @Param nodeResizeMinWidth: number = 40;
  @Param nodeResizeMinHeight: number = 24;
  @Param nodeResizeMaxWidth: number = Number.MAX_VALUE;
  @Param nodeResizeMaxHeight: number = Number.MAX_VALUE;
  @Param nodeResizeKeepAspectRatio: boolean = false;
  @Param nodeToolbar: WrappedBuilder<[InternalNode]> | undefined = undefined;
  @Param edgeToolbar: WrappedBuilder<[EdgePathItem]> | undefined = undefined;
  @Param nodeToolbarPosition: Position = Position.Top;
  @Param nodeToolbarOffset: number = 10;
  /** Box selection mode: canvas drag draws a selection rect. */
  @Param selectMode: boolean = false;
  @Param selectionMode: SelectionMode = SelectionMode.Partial;
  @Param keyboardMoveStep: number = 5;
  @Param showBackground: boolean = true;
  @Param backgroundVariant: BackgroundVariant = BackgroundVariant.Dots;
  @Param backgroundGap: number = 24;
  @Param backgroundPatternColor: string = '#d4d4d4';

  /** Viewport transform captured when a pan/pinch gesture starts. */
  private gestureStartTransform: Transform = { x: 0, y: 0, zoom: 1 };
  private selectionPointer: XYPosition = { x: 0, y: 0 };
  private selectionAutoPanTimer: number = -1;
  private selectionAutoPanViewportActive: boolean = false;

  aboutToDisappear(): void {
    this.stopSelectionAutoPan();
  }

  private startSelectionAutoPan(): void {
    this.stopSelectionAutoPan();
    if (!this.store.autoPanOnSelection) {
      return;
    }
    this.selectionAutoPanTimer = setInterval(() => {
      if (this.store.userSelectionRect === undefined) {
        return;
      }
      const bounds: Dimensions = { width: this.store.width, height: this.store.height };
      const movement: AutoPanResult = calcAutoPan(
        this.selectionPointer,
        bounds,
        this.store.autoPanSpeed,
        this.store.autoPanDistance,
      );
      if (movement.x !== 0 || movement.y !== 0) {
        if (!this.selectionAutoPanViewportActive) {
          this.selectionAutoPanViewportActive = true;
          this.store.beginViewportChange();
        }
        this.store.panBy(movement);
      }
    }, 16);
  }

  private stopSelectionAutoPan(): void {
    if (this.selectionAutoPanTimer >= 0) {
      clearInterval(this.selectionAutoPanTimer);
      this.selectionAutoPanTimer = -1;
    }
    if (this.selectionAutoPanViewportActive) {
      this.selectionAutoPanViewportActive = false;
      this.store.endViewportChange();
    }
  }

  /** Pointer position relative to this component (vp). */
  private eventLocalPoint(event: GestureEvent): XYPosition {
    if (event.fingerList.length > 0) {
      return { x: event.fingerList[0].localX, y: event.fingerList[0].localY };
    }
    return { x: 0, y: 0 };
  }

  private handleKeyEvent(event: KeyEvent | undefined): void {
    if (event === undefined || event.type !== KeyType.Down ||
      !this.store.keyboardAccessible || !this.store.interactive) {
      return;
    }
    const text = event.keyText;
    if (event.keyCode === 67 || event.keyCode === 112 ||
      text === 'Backspace' || text === 'Delete') {
      const deleted = this.store.deleteSelected();
      if (deleted[0] > 0 || deleted[1] > 0) {
        event.stopPropagation();
      }
      return;
    }

    let movement: XYPosition | undefined = undefined;
    if (event.keyCode === 19 || text === 'ArrowUp') {
      movement = { x: 0, y: -this.keyboardMoveStep };
    } else if (event.keyCode === 20 || text === 'ArrowDown') {
      movement = { x: 0, y: this.keyboardMoveStep };
    } else if (event.keyCode === 21 || text === 'ArrowLeft') {
      movement = { x: -this.keyboardMoveStep, y: 0 };
    } else if (event.keyCode === 22 || text === 'ArrowRight') {
      movement = { x: this.keyboardMoveStep, y: 0 };
    }
    if (movement !== undefined && this.store.moveSelectedBy(movement) > 0) {
      event.stopPropagation();
    }
  }

  /**
   * Canvas pan must fail when a drag starts on a node or one of its handles.
   * Gesture priority alone is not reliable through the transformed,
   * transparent renderer layers on a physical device.
   */
  private pointerHitsNode(event: BaseGestureEvent): boolean {
    if (event.fingerList.length === 0) {
      return false;
    }
    const finger = event.fingerList[0];
    const point = this.store.screenToFlowPosition({
      x: finger.localX,
      y: finger.localY,
    });
    const hitSlop = 16 / this.store.viewport.zoom;
    return this.store.visibleNodes.some((node: InternalNode) => {
      const left = node.positionAbsolute.x - hitSlop;
      const top = node.positionAbsolute.y - hitSlop;
      const right = node.positionAbsolute.x + node.dimensionWidth + hitSlop;
      const bottom = node.positionAbsolute.y + node.dimensionHeight + hitSlop;
      return point.x >= left && point.x <= right &&
        point.y >= top && point.y <= bottom;
    });
  }

  build() {
    Stack() {
      if (this.showBackground) {
        Background({
          store: this.store,
          variant: this.backgroundVariant,
          gap: this.backgroundGap,
          dotColor: this.backgroundPatternColor,
        })
      }

      ViewportComponent({
        store: this.store,
        nodeTypes: this.nodeTypes,
        edgeTypes: this.edgeTypes,
        showNodeResizer: this.showNodeResizer,
        nodeResizeMinWidth: this.nodeResizeMinWidth,
        nodeResizeMinHeight: this.nodeResizeMinHeight,
        nodeResizeMaxWidth: this.nodeResizeMaxWidth,
        nodeResizeMaxHeight: this.nodeResizeMaxHeight,
        nodeResizeKeepAspectRatio: this.nodeResizeKeepAspectRatio,
      })

      ToolbarOverlay({
        store: this.store,
        nodeContent: this.nodeToolbar,
        edgeContent: this.edgeToolbar,
        nodeToolbarPosition: this.nodeToolbarPosition,
        nodeToolbarOffset: this.nodeToolbarOffset,
      })

      // in-progress box selection (screen space, above the viewport)
      if (this.store.userSelectionRect !== undefined) {
        Column()
          .width(this.store.userSelectionRect.width)
          .height(this.store.userSelectionRect.height)
          .offset({
            x: this.store.userSelectionRect.x,
            y: this.store.userSelectionRect.y,
          })
          .backgroundColor('rgba(26, 115, 232, 0.08)')
          .border({ width: 1, color: '#1a73e8', style: BorderStyle.Dashed })
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_old: Area, area: Area) => {
      this.store.updateDimensions(
        area.width as number,
        area.height as number,
        area.globalPosition.x as number,
        area.globalPosition.y as number,
      );
    })
    .focusable(this.store.keyboardAccessible)
    .focusOnTouch(true)
    .accessibilityText('流程画布')
    .onKeyEvent((event?: KeyEvent) => {
      this.handleKeyEvent(event);
    })
    .gesture(
      GestureGroup(
        GestureMode.Parallel,
        PanGesture({ fingers: 1, distance: 1 })
          .tag('hmflow-canvas-pan')
          .onActionStart((event: GestureEvent) => {
            if (!this.store.interactive) {
              return;
            }
            if (this.selectMode && this.store.interactive) {
              this.selectionPointer = this.eventLocalPoint(event);
              this.store.startSelection(this.selectionPointer);
              this.startSelectionAutoPan();
            } else {
              this.gestureStartTransform = this.store.viewport.transform;
              this.store.beginViewportChange();
            }
          })
          .onActionUpdate((event: GestureEvent) => {
            if (!this.store.interactive) {
              return;
            }
            if (this.selectMode && this.store.interactive) {
              this.selectionPointer = this.eventLocalPoint(event);
              this.store.updateSelection(this.selectionPointer);
            } else {
              this.store.setTransform({
                x: this.gestureStartTransform.x + event.offsetX,
                y: this.gestureStartTransform.y + event.offsetY,
                zoom: this.gestureStartTransform.zoom,
              });
            }
          })
          .onActionEnd((_event: GestureEvent) => {
            if (!this.store.interactive) {
              return;
            }
            if (this.selectMode && this.store.interactive) {
              this.stopSelectionAutoPan();
              this.store.endSelection(this.selectionMode === SelectionMode.Partial);
            } else {
              this.store.endViewportChange();
            }
          })
          .onActionCancel(() => {
            if (!this.store.interactive) {
              return;
            }
            if (this.selectMode && this.store.interactive) {
              this.stopSelectionAutoPan();
              this.store.cancelSelection();
            } else {
              this.store.endViewportChange();
            }
          }),
        PinchGesture({ fingers: 2 })
          .onActionStart((_event: GestureEvent) => {
            if (!this.store.interactive) {
              return;
            }
            this.gestureStartTransform = this.store.viewport.transform;
            this.store.beginViewportChange();
          })
          .onActionUpdate((event: GestureEvent) => {
            if (!this.store.interactive) {
              return;
            }
            this.store.pinchTo(event.scale, {
              x: event.pinchCenterX,
              y: event.pinchCenterY,
            }, this.gestureStartTransform);
          })
          .onActionEnd((_event: GestureEvent) => {
            this.store.endViewportChange();
          })
          .onActionCancel(() => {
            this.store.endViewportChange();
          }),
      )
    )
    .onGestureJudgeBegin((gestureInfo: GestureInfo, event: BaseGestureEvent) => {
      if (gestureInfo.tag === 'hmflow-canvas-pan' && this.pointerHitsNode(event)) {
        return GestureJudgeResult.REJECT;
      }
      return GestureJudgeResult.CONTINUE;
    })
  }
}
