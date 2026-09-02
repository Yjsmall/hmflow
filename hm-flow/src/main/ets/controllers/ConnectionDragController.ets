import {
  Connection, FlowStore, HandleType, IsValidConnection, Position, XYPosition,
} from 'hm-core';
import { AutoPanController } from './AutoPanController';
import { FrameScheduler, IntervalFrameScheduler } from './FrameScheduler';

export interface ConnectionDragStart {
  nodeId: string;
  handleId?: string;
  type: HandleType;
  position: Position;
  anchor: XYPosition;
  isValidConnection?: IsValidConnection;
}

/** Owns one connection/reconnect drag, including edge auto-pan. */
export class ConnectionDragController {
  private store: FlowStore;
  private readonly autoPan: AutoPanController;
  private pointer: XYPosition = { x: 0, y: 0 };
  private active: boolean = false;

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
    this.cancel();
    this.store = store;
    this.autoPan.setStore(store);
  }

  startConnection(params: ConnectionDragStart, pointer: XYPosition): boolean {
    if (!this.store.interactive) {
      return false;
    }
    this.prepare(pointer);
    this.store.startConnection(
      params.nodeId,
      params.handleId,
      params.type,
      params.position,
      params.anchor,
      params.isValidConnection,
    );
    this.active = true;
    this.refreshConnection();
    this.startAutoPan();
    return true;
  }

  startReconnect(edgeId: string, endpoint: HandleType, pointer: XYPosition): boolean {
    if (!this.store.interactive) {
      return false;
    }
    this.prepare(pointer);
    if (!this.store.startReconnect(edgeId, endpoint)) {
      return false;
    }
    this.active = true;
    this.refreshConnection();
    this.startAutoPan();
    return true;
  }

  update(pointer: XYPosition): boolean {
    if (!this.active) {
      return false;
    }
    this.pointer = { x: pointer.x, y: pointer.y };
    this.autoPan.updatePointer(this.pointer);
    this.refreshConnection();
    return true;
  }

  finish(): Connection | undefined {
    if (!this.active) {
      return undefined;
    }
    this.autoPan.stop();
    this.refreshConnection();
    this.active = false;
    return this.store.endConnection();
  }

  cancel(): void {
    this.autoPan.stop();
    if (!this.active) {
      return;
    }
    this.active = false;
    this.store.cancelConnection();
  }

  dispose(): void {
    this.cancel();
  }

  get isActive(): boolean {
    return this.active;
  }

  private prepare(pointer: XYPosition): void {
    this.cancel();
    if (this.store.connection.inProgress) {
      this.store.cancelConnection();
    }
    this.pointer = { x: pointer.x, y: pointer.y };
  }

  private startAutoPan(): void {
    this.autoPan.start(this.pointer, this.store.autoPanOnConnect, () => {
      this.refreshConnection();
    });
  }

  private refreshConnection(): void {
    this.store.updateConnection(this.store.screenToFlowPosition(this.pointer));
  }
}
