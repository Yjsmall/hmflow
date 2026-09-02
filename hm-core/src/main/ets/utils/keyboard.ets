import { FlowKeyCode } from '../types/general';

const DEFAULT_DELETE_KEYS: Array<string | number> = [
  'Backspace', 'Delete', 67, 112, 2055, 2071,
];
const DEFAULT_MULTI_SELECTION_KEYS: Array<string | number> = [
  'Control', 'Ctrl', 'Meta', 2072, 2073, 2076, 2077,
];
const ACTIVATION_KEYS: Array<string | number> = [
  'Enter', ' ', 23, 62, 66, 160, 2016, 2054,
];

/** Returns fresh defaults so component parameters cannot mutate shared state. */
export function defaultDeleteKeyCode(): FlowKeyCode {
  return DEFAULT_DELETE_KEYS.slice();
}

/** Ctrl and Meta both work across HarmonyOS desktop keyboard layouts. */
export function defaultMultiSelectionKeyCode(): FlowKeyCode {
  return DEFAULT_MULTI_SELECTION_KEYS.slice();
}

function matchesOneKey(
  key: string | number,
  eventKeyCode: number,
  eventKeyText: string,
): boolean {
  if (typeof key === 'number') {
    return key === eventKeyCode;
  }
  return key === eventKeyText;
}

/** Matches either ArkUI's numeric keyCode or semantic keyText. */
export function matchesFlowKeyCode(
  keys: FlowKeyCode | undefined,
  eventKeyCode: number,
  eventKeyText: string,
): boolean {
  if (keys === undefined) {
    return false;
  }
  if (!Array.isArray(keys)) {
    return matchesOneKey(keys, eventKeyCode, eventKeyText);
  }
  return keys.some((key: string | number) =>
    matchesOneKey(key, eventKeyCode, eventKeyText));
}

export function isFlowActivationKey(eventKeyCode: number, eventKeyText: string): boolean {
  return matchesFlowKeyCode(ACTIVATION_KEYS, eventKeyCode, eventKeyText);
}
