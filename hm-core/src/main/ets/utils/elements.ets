function hasOwnKey<T extends Object>(element: T, key: string): boolean {
  return Object.keys(element).includes(key);
}

/** ArkTS runtime equivalent of xyflow's isNode type guard. */
export function isNode<T extends Object>(element: T | undefined): boolean {
  return element !== undefined && hasOwnKey(element, 'id') && hasOwnKey(element, 'position') &&
    !hasOwnKey(element, 'source') && !hasOwnKey(element, 'target');
}

/** ArkTS runtime equivalent of xyflow's isEdge type guard. */
export function isEdge<T extends Object>(element: T | undefined): boolean {
  return element !== undefined && hasOwnKey(element, 'id') && hasOwnKey(element, 'source') &&
    hasOwnKey(element, 'target');
}
