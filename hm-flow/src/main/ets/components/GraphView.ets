import {
  defaultDeleteKeyCode, defaultMultiSelectionKeyCode, EdgePathItem, FlowKeyCode,
  FlowStore, getEdgeAtPoint, InternalNode, PanOnScrollMode, Position,
  SelectionMode, XYPosition,
} from 'hm-core';
import { ViewportComponent } from './ViewportComponent';
import { Background, BackgroundVariant } from './Background';
import { ToolbarOverlay } from './Toolbars';
import { CanvasGestureController } from '../controllers/CanvasGestureController';
import {
  KeyboardController, KeyboardControllerOptions,
} from '../controllers/KeyboardController';
import {
  ViewportAxisInput, ViewportInputController, ViewportInputOptions,
} from '../controllers/ViewportInputController';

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
  @Param keyboardFastMoveMultiplier: number = 4;
  @Param deleteKeyCode: FlowKeyCode | undefined = defaultDeleteKeyCode();
  @Param multiSelectionKeyCode: FlowKeyCode | undefined = defaultMultiSelectionKeyCode();
  @Param panOnTrackpad: boolean = true;
  @Param zoomOnScroll: boolean = true;
  @Param zoomOnTrackpadPinch: boolean = true;
  @Param panOnScrollMode: PanOnScrollMode = PanOnScrollMode.Free;
  @Param panOnScrollSpeed: number = 0.5;
  @Param wheelZoomSpeed: number = 0.002;
  @Param zoomOnDoubleClick: boolean = true;
  @Param zoomOnPinch: boolean = true;
  @Param showBackground: boolean = true;
  @Param backgroundVariant: BackgroundVariant = BackgroundVariant.Dots;
  @Param backgroundGap: number = 24;
  @Param backgroundGapX: number | undefined = undefined;
  @Param backgroundGapY: number | undefined = undefined;
  @Param backgroundOffsetX: number = 0;
  @Param backgroundOffsetY: number = 0;
  @Param backgroundFillColor: string = 'transparent';
  @Param backgroundPatternColor: string = '#d4d4d4';

  private gestureController: CanvasGestureController =
    new CanvasGestureController(new FlowStore());
  private keyboardController: KeyboardController =
    new KeyboardController(new FlowStore());
  private viewportInputController: ViewportInputController =
    new ViewportInputController(new FlowStore());
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private canvasGlobalX: number = 0;
  private canvasGlobalY: number = 0;

  aboutToAppear(): void {
    this.gestureController.setStore(this.store);
    this.keyboardController.setStore(this.store);
    this.syncKeyboardOptions();
    this.viewportInputController.setStore(this.store);
  }

  @Monitor('store')
  onStoreChange(): void {
    this.gestureController.setStore(this.store);
    this.keyboardController.setStore(this.store);
    this.viewportInputController.setStore(this.store);
    if (this.canvasWidth > 0 && this.canvasHeight > 0) {
      this.store.updateDimensions(
        this.canvasWidth, this.canvasHeight, this.canvasGlobalX, this.canvasGlobalY,
      );
    }
  }

  aboutToDisappear(): void {
    this.gestureController.dispose();
    this.keyboardController.dispose();
    this.viewportInputController.dispose();
  }

  @Monitor('keyboardMoveStep', 'keyboardFastMoveMultiplier', 'deleteKeyCode', 'multiSelectionKeyCode')
  onKeyboardOptionsChange(): void {
    this.syncKeyboardOptions();
  }

  private syncKeyboardOptions(): void {
    const options = new KeyboardControllerOptions();
    options.moveStep = this.keyboardMoveStep;
    options.fastMoveMultiplier = this.keyboardFastMoveMultiplier;
    options.deleteKeyCode = this.deleteKeyCode;
    options.multiSelectionKeyCode = this.multiSelectionKeyCode;
    this.keyboardController.setOptions(options);
  }

  /** Pointer position relative to this component (vp). */
  private eventLocalPoint(event: GestureEvent): XYPosition {
    if (event.fingerList.length > 0) {
      return { x: event.fingerList[0].localX, y: event.fingerList[0].localY };
    }
    return { x: 0, y: 0 };
  }

  private handleKeyEvent(event: KeyEvent | undefined): void {
    if (event === undefined) {
      return;
    }
    const text = event.keyText;
    const isDown = event.type === KeyType.Down;
    if (isDown && (text === 'Escape' || text === 'Esc')) {
      this.gestureController.cancelPan();
      this.viewportInputController.end();
      this.store.cancelConnection();
      this.store.cancelSelection();
      this.store.clearSelection();
      event.stopPropagation();
      return;
    }
    if (this.keyboardController.handleKey(
      event.keyCode, text, isDown, this.modifierActive(event, 'Shift'),
    )) {
      event.stopPropagation();
      return;
    }
    if (!isDown) {
      return;
    }
    if (text === '+' || text === '=') {
      this.store.zoomIn();
      event.stopPropagation();
      return;
    }
    if (text === '-' || text === '_') {
      this.store.zoomOut();
      event.stopPropagation();
      return;
    }
    if (text === '0' && this.store.fitView()) {
      event.stopPropagation();
    }
  }

  private modifierActive(event: KeyEvent | AxisEvent, key: string): boolean {
    return event.getModifierKeyState?.([key]) ?? false;
  }

  private viewportInputOptions(): ViewportInputOptions {
    const options = new ViewportInputOptions();
    options.panOnTrackpad = this.panOnTrackpad;
    options.zoomOnScroll = this.zoomOnScroll;
    options.zoomOnTrackpadPinch = this.zoomOnTrackpadPinch;
    options.panOnScrollMode = this.panOnScrollMode;
    options.panOnScrollSpeed = this.panOnScrollSpeed;
    options.wheelZoomSpeed = this.wheelZoomSpeed;
    return options;
  }

  private handleAxisEvent(event: AxisEvent): void {
    if (event.action === AxisAction.END || event.action === AxisAction.CANCEL) {
      this.viewportInputController.end();
      return;
    }
    if (this.store.nodeInteractionRegistry.blocksViewportAxis(event.windowX, event.windowY)) {
      return;
    }
    if (event.action === AxisAction.BEGIN) {
      this.viewportInputController.setOptions(this.viewportInputOptions());
      this.viewportInputController.begin();
      return;
    }
    if (event.action !== AxisAction.UPDATE) {
      return;
    }
    const input = new ViewportAxisInput();
    input.pointer = { x: event.x, y: event.y };
    input.horizontal = event.getHorizontalAxisValue();
    input.vertical = event.getVerticalAxisValue();
    input.isMouseWheel = event.scrollStep !== undefined;
    input.shiftKey = this.modifierActive(event, 'Shift');
    if (event.hasAxis(AxisType.PINCH_AXIS)) {
      input.pinchScale = event.getPinchAxisScaleValue();
    }
    this.viewportInputController.update(input);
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
    const hitSlop = 16 / this.store.renderTransform.zoom;
    return this.store.visibleNodes.some((node: InternalNode) => {
      const left = node.positionAbsolute.x - hitSlop;
      const top = node.positionAbsolute.y - hitSlop;
      const right = node.positionAbsolute.x + node.dimensionWidth + hitSlop;
      const bottom = node.positionAbsolute.y + node.dimensionHeight + hitSlop;
      return point.x >= left && point.x <= right &&
        point.y >= top && point.y <= bottom;
    });
  }

  private pointerHitsEdge(point: XYPosition): boolean {
    const flowPoint = this.store.screenToFlowPosition(point);
    return getEdgeAtPoint(this.store.edgePaths, flowPoint) !== undefined;
  }

  private handlePaneTap(event: GestureEvent): void {
    if (!this.store.interactive || event.fingerList.length === 0 || this.pointerHitsNode(event)) {
      return;
    }
    const point = this.eventLocalPoint(event);
    if (this.pointerHitsEdge(point)) {
      return;
    }
    this.store.clickPane(point);
  }

  private handlePaneDoubleTap(event: GestureEvent): void {
    if (!this.zoomOnDoubleClick || !this.store.interactive ||
      event.fingerList.length === 0 || this.pointerHitsNode(event)) {
      return;
    }
    const point = this.eventLocalPoint(event);
    if (!this.pointerHitsEdge(point)) {
      this.store.zoomBy(1.2, point);
    }
  }

  build() {
    Stack() {
      if (this.showBackground) {
        Background({
          store: this.store,
          variant: this.backgroundVariant,
          gap: this.backgroundGap,
          gapX: this.backgroundGapX,
          gapY: this.backgroundGapY,
          offsetX: this.backgroundOffsetX,
          offsetY: this.backgroundOffsetY,
          backgroundFillColor: this.backgroundFillColor,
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
      this.canvasWidth = area.width as number;
      this.canvasHeight = area.height as number;
      this.canvasGlobalX = area.globalPosition.x as number;
      this.canvasGlobalY = area.globalPosition.y as number;
      this.store.updateDimensions(
        this.canvasWidth, this.canvasHeight, this.canvasGlobalX, this.canvasGlobalY,
      );
    })
    .focusable(this.store.keyboardAccessible)
    .focusOnTouch(true)
    .accessibilityText('流程画布')
    .onKeyEvent((event?: KeyEvent) => {
      this.handleKeyEvent(event);
    })
    .onAxisEvent((event: AxisEvent) => {
      this.handleAxisEvent(event);
    })
    .gesture(
      GestureGroup(
        GestureMode.Parallel,
        PanGesture({ fingers: 1, distance: 1 })
          .tag('hmflow-canvas-pan')
          .onActionStart((event: GestureEvent) => {
            this.gestureController.startPan(this.eventLocalPoint(event), this.selectMode);
          })
          .onActionUpdate((event: GestureEvent) => {
            this.gestureController.updatePan(
              { x: event.offsetX, y: event.offsetY },
              this.eventLocalPoint(event),
            );
          })
          .onActionEnd((_event: GestureEvent) => {
            this.gestureController.endPan(this.selectionMode);
          })
          .onActionCancel(() => {
            this.gestureController.cancelPan();
          }),
        PinchGesture({ fingers: 2 })
          .onActionStart((_event: GestureEvent) => {
            if (this.zoomOnPinch) {
              this.gestureController.startPinch();
            }
          })
          .onActionUpdate((event: GestureEvent) => {
            this.gestureController.updatePinch(event.scale, {
              x: event.pinchCenterX,
              y: event.pinchCenterY,
            });
          })
          .onActionEnd((_event: GestureEvent) => {
            this.gestureController.endPinch();
          })
          .onActionCancel(() => {
            this.gestureController.endPinch();
          }),
        GestureGroup(
          GestureMode.Exclusive,
          TapGesture({ count: 2 })
            .onAction((event: GestureEvent) => {
              this.handlePaneDoubleTap(event);
            }),
          TapGesture({ count: 1 })
            .onAction((event: GestureEvent) => {
              this.handlePaneTap(event);
            }),
        ),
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
