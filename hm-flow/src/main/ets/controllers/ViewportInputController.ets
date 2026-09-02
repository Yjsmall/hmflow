import { FlowStore, PanOnScrollMode, Transform, XYPosition } from 'hm-core';

/** Tablet-oriented wheel and touchpad behavior exposed by GraphView/HmFlow. */
export class ViewportInputOptions {
  panOnTrackpad: boolean = true;
  zoomOnScroll: boolean = true;
  zoomOnTrackpadPinch: boolean = true;
  panOnScrollMode: PanOnScrollMode = PanOnScrollMode.Free;
  panOnScrollSpeed: number = 0.5;
  wheelZoomSpeed: number = 0.002;
}

/** Framework-neutral projection of an ArkUI AxisEvent update. */
export class ViewportAxisInput {
  pointer: XYPosition = { x: 0, y: 0 };
  horizontal: number = 0;
  vertical: number = 0;
  pinchScale: number | undefined = undefined;
  isMouseWheel: boolean = false;
  shiftKey: boolean = false;
}

/** Maps mouse-wheel and touchpad axis input to one viewport lifecycle. */
export class ViewportInputController {
  private store: FlowStore;
  private options: ViewportInputOptions = new ViewportInputOptions();
  private axisActive: boolean = false;
  private viewportChangeActive: boolean = false;
  private startTransform: Transform = { x: 0, y: 0, zoom: 1 };

  constructor(store: FlowStore) {
    this.store = store;
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.dispose();
    this.store = store;
  }

  setOptions(options: ViewportInputOptions): void {
    this.options = options;
  }

  begin(): void {
    this.end();
    this.axisActive = true;
    this.startTransform = this.store.viewport.transform;
  }

  private startViewportChange(): void {
    if (!this.viewportChangeActive) {
      this.store.beginViewportChange();
      this.viewportChangeActive = true;
    }
  }

  private updatePinch(input: ViewportAxisInput): boolean {
    if (!this.options.zoomOnTrackpadPinch || input.pinchScale === undefined ||
      input.pinchScale <= 0) {
      return false;
    }
    this.startViewportChange();
    this.store.pinchTo(input.pinchScale, input.pointer, this.startTransform);
    return true;
  }

  private updateWheelZoom(input: ViewportAxisInput): boolean {
    if (!input.isMouseWheel || !this.options.zoomOnScroll || input.vertical === 0) {
      return false;
    }
    const factor = Math.pow(2, -input.vertical * this.options.wheelZoomSpeed);
    if (factor === 1) {
      return false;
    }
    this.startViewportChange();
    this.store.zoomBy(factor, input.pointer);
    return true;
  }

  private panDelta(input: ViewportAxisInput): XYPosition {
    let horizontal = input.horizontal;
    let vertical = input.vertical;
    if (input.shiftKey && horizontal === 0) {
      horizontal = vertical;
      vertical = 0;
    }
    switch (this.options.panOnScrollMode) {
      case PanOnScrollMode.Vertical:
        horizontal = 0;
        break;
      case PanOnScrollMode.Horizontal:
        vertical = 0;
        break;
      default:
        break;
    }
    return {
      x: -horizontal * this.options.panOnScrollSpeed,
      y: -vertical * this.options.panOnScrollSpeed,
    };
  }

  private updateTrackpadPan(input: ViewportAxisInput): boolean {
    if (input.isMouseWheel || !this.options.panOnTrackpad) {
      return false;
    }
    const delta = this.panDelta(input);
    if ((delta.x === 0 && delta.y === 0) || !this.store.canPanBy(delta)) {
      return false;
    }
    this.startViewportChange();
    return this.store.panBy(delta);
  }

  update(input: ViewportAxisInput): boolean {
    if (!this.axisActive || !this.store.interactive) {
      return false;
    }
    if (this.updatePinch(input)) {
      return true;
    }
    if (this.updateWheelZoom(input)) {
      return true;
    }
    return this.updateTrackpadPan(input);
  }

  end(): void {
    if (this.viewportChangeActive) {
      this.store.endViewportChange();
    }
    this.axisActive = false;
    this.viewportChangeActive = false;
  }

  dispose(): void {
    this.end();
  }
}
