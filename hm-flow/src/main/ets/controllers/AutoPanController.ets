import { AutoPanResult, calcAutoPan, Dimensions, FlowStore, XYPosition } from 'hm-core';
import { FrameScheduler, IntervalFrameScheduler } from './FrameScheduler';

export type OnAutoPan = (movement: AutoPanResult) => void;

/** Owns the auto-pan timer and its viewport lifecycle as one transaction. */
export class AutoPanController {
  private store: FlowStore;
  private readonly scheduler: FrameScheduler;
  private pointer: XYPosition = { x: 0, y: 0 };
  private taskId: number = -1;
  private viewportActive: boolean = false;
  private onPan: OnAutoPan | undefined = undefined;

  constructor(
    store: FlowStore,
    scheduler: FrameScheduler = new IntervalFrameScheduler(),
  ) {
    this.store = store;
    this.scheduler = scheduler;
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.stop();
    this.store = store;
  }

  start(pointer: XYPosition, enabled: boolean, onPan?: OnAutoPan): boolean {
    this.stop();
    this.pointer = { x: pointer.x, y: pointer.y };
    this.onPan = onPan;
    if (!enabled) {
      return false;
    }
    this.taskId = this.scheduler.start(() => this.runFrame(), 16);
    return true;
  }

  updatePointer(pointer: XYPosition): void {
    this.pointer = { x: pointer.x, y: pointer.y };
  }

  /** Public for deterministic schedulers and focused unit tests. */
  runFrame(): AutoPanResult {
    const noMovement: AutoPanResult = { x: 0, y: 0 };
    if (this.taskId < 0 || this.store.width <= 0 || this.store.height <= 0) {
      return noMovement;
    }
    const bounds: Dimensions = { width: this.store.width, height: this.store.height };
    const movement = calcAutoPan(
      this.pointer,
      bounds,
      this.store.autoPanSpeed,
      this.store.autoPanDistance,
    );
    if (movement.x === 0 && movement.y === 0) {
      return movement;
    }
    if (!this.store.canPanBy(movement)) {
      return noMovement;
    }
    if (!this.viewportActive) {
      this.viewportActive = true;
      this.store.beginViewportChange();
    }
    const before = this.store.getViewport();
    this.store.panBy(movement);
    const after = this.store.getViewport();
    const applied: AutoPanResult = {
      x: after.x - before.x,
      y: after.y - before.y,
    };
    this.onPan?.(applied);
    return applied;
  }

  stop(): void {
    if (this.taskId >= 0) {
      this.scheduler.stop(this.taskId);
      this.taskId = -1;
    }
    this.onPan = undefined;
    if (this.viewportActive) {
      this.viewportActive = false;
      this.store.endViewportChange();
    }
  }

  get running(): boolean {
    return this.taskId >= 0;
  }
}
