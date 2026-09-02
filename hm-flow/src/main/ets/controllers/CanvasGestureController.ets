import { FlowStore, SelectionMode, Transform, XYPosition } from 'hm-core';
import { AutoPanController } from './AutoPanController';
import { FrameScheduler, IntervalFrameScheduler } from './FrameScheduler';

enum CanvasPanMode {
  None,
  Viewport,
  Selection,
}

/** Converts canvas gesture events into deterministic store state transitions. */
export class CanvasGestureController {
  private store: FlowStore;
  private readonly autoPan: AutoPanController;
  private startTransform: Transform = { x: 0, y: 0, zoom: 1 };
  private panMode: CanvasPanMode = CanvasPanMode.None;
  private selectionMoved: boolean = false;
  private selectionPointer: XYPosition = { x: 0, y: 0 };
  private pinchActive: boolean = false;

  constructor(
    store: FlowStore,
    scheduler: FrameScheduler = new IntervalFrameScheduler(),
  ) {
    this.store = store;
    this.autoPan = new AutoPanController(store, scheduler);
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.dispose();
    this.store = store;
    this.autoPan.setStore(store);
  }

  startPan(pointer: XYPosition, selectMode: boolean): boolean {
    if (!this.store.interactive) {
      return false;
    }
    this.cancelPan();
    if (selectMode && this.store.elementsSelectable) {
      this.panMode = CanvasPanMode.Selection;
      this.selectionMoved = false;
      this.selectionPointer = { x: pointer.x, y: pointer.y };
      this.store.startSelection(pointer);
      this.autoPan.start(pointer, this.store.autoPanOnSelection, () => {
        this.store.updateSelection(this.selectionPointer);
      });
    } else {
      if (!this.store.panOnDrag) {
        return false;
      }
      this.panMode = CanvasPanMode.Viewport;
      this.startTransform = this.store.viewport.transform;
      this.store.beginViewportChange();
    }
    return true;
  }

  updatePan(offset: XYPosition, pointer: XYPosition): boolean {
    if (this.panMode === CanvasPanMode.Selection) {
      if (!this.selectionMoved) {
        this.selectionMoved = true;
      }
      this.selectionPointer = { x: pointer.x, y: pointer.y };
      this.autoPan.updatePointer(pointer);
      this.store.updateSelection(pointer);
      return true;
    }
    if (this.panMode === CanvasPanMode.Viewport) {
      this.store.setTransform({
        x: this.startTransform.x + offset.x,
        y: this.startTransform.y + offset.y,
        zoom: this.startTransform.zoom,
      });
      return true;
    }
    return false;
  }

  endPan(selectionMode: SelectionMode): void {
    if (this.panMode === CanvasPanMode.Selection) {
      this.autoPan.stop();
      this.store.endSelection(selectionMode === SelectionMode.Partial);
    } else if (this.panMode === CanvasPanMode.Viewport) {
      this.store.endViewportChange();
    }
    this.panMode = CanvasPanMode.None;
    this.selectionMoved = false;
  }

  cancelPan(): void {
    if (this.panMode === CanvasPanMode.Selection) {
      this.autoPan.stop();
      this.store.cancelSelection();
    } else if (this.panMode === CanvasPanMode.Viewport) {
      this.store.endViewportChange();
    }
    this.panMode = CanvasPanMode.None;
    this.selectionMoved = false;
  }

  startPinch(): boolean {
    if (!this.store.interactive) {
      return false;
    }
    this.cancelPan();
    this.startTransform = this.store.viewport.transform;
    this.pinchActive = true;
    this.store.beginViewportChange();
    return true;
  }

  updatePinch(scale: number, center: XYPosition): boolean {
    if (!this.pinchActive) {
      return false;
    }
    this.store.pinchTo(scale, center, this.startTransform);
    return true;
  }

  endPinch(): void {
    if (!this.pinchActive) {
      return;
    }
    this.pinchActive = false;
    this.store.endViewportChange();
  }

  dispose(): void {
    this.cancelPan();
    this.endPinch();
    this.autoPan.stop();
  }
}
