import {
  defaultDeleteKeyCode, defaultMultiSelectionKeyCode, FlowKeyCode, FlowStore,
  matchesFlowKeyCode, XYPosition,
} from 'hm-core';

const MOVE_UP_KEYS: Array<string | number> = ['ArrowUp', 19, 2012];
const MOVE_DOWN_KEYS: Array<string | number> = ['ArrowDown', 20, 2013];
const MOVE_LEFT_KEYS: Array<string | number> = ['ArrowLeft', 21, 2014];
const MOVE_RIGHT_KEYS: Array<string | number> = ['ArrowRight', 22, 2015];

export class KeyboardControllerOptions {
  deleteKeyCode: FlowKeyCode | undefined = defaultDeleteKeyCode();
  multiSelectionKeyCode: FlowKeyCode | undefined = defaultMultiSelectionKeyCode();
  moveStep: number = 5;
  fastMoveMultiplier: number = 4;
}

/** Framework-neutral keyboard use case; GraphView only adapts ArkUI KeyEvent. */
export class KeyboardController {
  private store: FlowStore;
  private options: KeyboardControllerOptions = new KeyboardControllerOptions();

  constructor(store: FlowStore) {
    this.store = store;
  }

  setStore(store: FlowStore): void {
    if (this.store === store) {
      return;
    }
    this.store.multiSelectionActive = false;
    this.store = store;
    this.store.multiSelectionActive = false;
  }

  setOptions(options: KeyboardControllerOptions): void {
    this.options = options;
    this.store.multiSelectionActive = false;
  }

  handleKey(
    eventKeyCode: number,
    eventKeyText: string,
    isDown: boolean,
    fastMove: boolean = false,
  ): boolean {
    const multiSelectionKey = matchesFlowKeyCode(
      this.options.multiSelectionKeyCode, eventKeyCode, eventKeyText,
    );
    const enabled = this.store.keyboardAccessible && this.store.interactive &&
      !this.store.keyboardInputActive;
    if (multiSelectionKey) {
      this.store.multiSelectionActive = enabled && isDown;
      return false;
    }
    if (!enabled || !isDown) {
      if (!enabled) {
        this.store.multiSelectionActive = false;
      }
      return false;
    }

    if (matchesFlowKeyCode(this.options.deleteKeyCode, eventKeyCode, eventKeyText)) {
      const deleted = this.store.deleteSelected();
      return deleted[0] > 0 || deleted[1] > 0;
    }

    const movement = this.keyboardMovement(eventKeyCode, eventKeyText, fastMove);
    return movement !== undefined && this.store.moveSelectedBy(movement) > 0;
  }

  dispose(): void {
    this.store.multiSelectionActive = false;
  }

  private keyboardMovement(
    eventKeyCode: number,
    eventKeyText: string,
    fastMove: boolean,
  ): XYPosition | undefined {
    const multiplier = fastMove ? Math.max(this.options.fastMoveMultiplier, 0) : 1;
    const step = Math.max(this.options.moveStep, 0) * multiplier;
    if (matchesFlowKeyCode(MOVE_UP_KEYS, eventKeyCode, eventKeyText)) {
      return { x: 0, y: -step };
    }
    if (matchesFlowKeyCode(MOVE_DOWN_KEYS, eventKeyCode, eventKeyText)) {
      return { x: 0, y: step };
    }
    if (matchesFlowKeyCode(MOVE_LEFT_KEYS, eventKeyCode, eventKeyText)) {
      return { x: -step, y: 0 };
    }
    if (matchesFlowKeyCode(MOVE_RIGHT_KEYS, eventKeyCode, eventKeyText)) {
      return { x: step, y: 0 };
    }
    return undefined;
  }
}
