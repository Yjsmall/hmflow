/**
 * Ported from @xyflow/system: utils/graph.ts (MVP subset)
 *
 * fitViewport is split: the pure bounds->viewport math lives here
 * (calcFitViewport), applying it to the store is FlowStore.fitView's job.
 */

import {
  Box, CoordinateExtent, defaultNodeOrigin, FitViewOptions, NodeOrigin, Padding,
  PartialDimensions, Rect, Transform, Viewport, XYPosition,
} from '../types/general';
import {
  FlowEdge, FlowEdgeData,
} from '../types/edge';
import {
  FlowNode, FlowNodeData, InternalNode, NodeExtentType, NodeLookup,
} from '../types/node';
import {
  boxToRect, clampPosition, getBoundsOfBoxes, getRectsOverlappingArea,
  getViewportForBounds, internalNodeToBox,
} from './transform';

/** Ids of nodes reachable from `nodeId` via outgoing edges. */
export function getOutgoerIds(nodeId: string, edges: FlowEdge<FlowEdgeData>[]): Set<string> {
  const outgoerIds = new Set<string>();
  edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
    if (edge.source === nodeId) {
      outgoerIds.add(edge.target);
    }
  });
  return outgoerIds;
}

/** Ids of nodes that have an edge into `nodeId`. */
export function getIncomerIds(nodeId: string, edges: FlowEdge<FlowEdgeData>[]): Set<string> {
  const incomerIds = new Set<string>();
  edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
    if (edge.target === nodeId) {
      incomerIds.add(edge.source);
    }
  });
  return incomerIds;
}

/** Returns nodes connected from `node`, preserving the input node order. */
export function getOutgoers<N extends FlowNodeData, E extends FlowEdgeData>(
  node: FlowNode<N>,
  nodes: FlowNode<N>[],
  edges: FlowEdge<E>[],
): FlowNode<N>[] {
  const ids = new Set<string>();
  edges.forEach((edge: FlowEdge<E>) => {
    if (edge.source === node.id) {
      ids.add(edge.target);
    }
  });
  return nodes.filter((candidate: FlowNode<N>) => ids.has(candidate.id));
}

/** Returns nodes connected into `node`, preserving the input node order. */
export function getIncomers<N extends FlowNodeData, E extends FlowEdgeData>(
  node: FlowNode<N>,
  nodes: FlowNode<N>[],
  edges: FlowEdge<E>[],
): FlowNode<N>[] {
  const ids = new Set<string>();
  edges.forEach((edge: FlowEdge<E>) => {
    if (edge.target === node.id) {
      ids.add(edge.source);
    }
  });
  return nodes.filter((candidate: FlowNode<N>) => ids.has(candidate.id));
}

/** Node position adjusted by its origin (top-left based). */
export function getNodePositionWithOrigin(
  node: InternalNode,
  nodeOrigin: NodeOrigin = defaultNodeOrigin(),
): XYPosition {
  const originX = node.origin?.x ?? nodeOrigin.x;
  const originY = node.origin?.y ?? nodeOrigin.y;
  return {
    x: node.position.x - node.dimensionWidth * originX,
    y: node.position.y - node.dimensionHeight * originY,
  };
}

function assignAbsolutePosition(node: InternalNode, position: XYPosition): void {
  if (node.positionAbsolute.x !== position.x || node.positionAbsolute.y !== position.y) {
    node.positionAbsolute = position;
  }
}

function parentExtent(parent: InternalNode): CoordinateExtent {
  return {
    minX: 0,
    minY: 0,
    maxX: parent.dimensionWidth,
    maxY: parent.dimensionHeight,
  };
}

/**
 * Resolves one node's top-left absolute flow position.
 *
 * `position` stays parent-relative for child nodes. A missing parent, or a
 * parent cycle, is handled as a root node so malformed input cannot recurse
 * forever or leave stale coordinates behind.
 */
function resolveAbsolutePosition(
  node: InternalNode,
  nodeLookup: NodeLookup,
  nodeExtent: CoordinateExtent | undefined,
  nodeOrigin: NodeOrigin,
  resolved: Set<string>,
  resolving: Set<string>,
): boolean {
  if (resolved.has(node.id)) {
    return true;
  }
  if (resolving.has(node.id)) {
    return false;
  }

  resolving.add(node.id);
  const parent = node.parentId === undefined ? undefined : nodeLookup.get(node.parentId);
  const parentResolved = parent !== undefined && parent.id !== node.id
    ? resolveAbsolutePosition(parent, nodeLookup, nodeExtent, nodeOrigin, resolved, resolving)
    : false;
  const localPosition = getNodePositionWithOrigin(node, nodeOrigin);
  const dimensions: PartialDimensions = {
    width: node.dimensionWidth,
    height: node.dimensionHeight,
  };

  if (parent !== undefined && parentResolved) {
    const localExtent = node.extentType === NodeExtentType.Parent
      ? parentExtent(parent)
      : node.extent;
    const clampedLocal = localExtent === undefined
      ? localPosition
      : clampPosition(localPosition, localExtent, dimensions);
    const absolute: XYPosition = {
      x: parent.positionAbsolute.x + clampedLocal.x,
      y: parent.positionAbsolute.y + clampedLocal.y,
    };
    assignAbsolutePosition(
      node,
      nodeExtent === undefined ? absolute : clampPosition(absolute, nodeExtent, dimensions),
    );
  } else {
    const extent = node.extent ?? nodeExtent;
    assignAbsolutePosition(
      node,
      extent === undefined ? localPosition : clampPosition(localPosition, extent, dimensions),
    );
  }

  resolving.delete(node.id);
  resolved.add(node.id);
  return parent === undefined || parentResolved;
}

/**
 * Recomputes every node's absolute flow position from its parent chain.
 * Parents may appear after children in the user node array.
 */
export function updateAbsolutePositions(
  nodeLookup: NodeLookup,
  nodeExtent?: CoordinateExtent,
  nodeOrigin: NodeOrigin = defaultNodeOrigin(),
): void {
  const resolved = new Set<string>();
  const resolving = new Set<string>();
  nodeLookup.forEach((node: InternalNode) => {
    resolveAbsolutePosition(node, nodeLookup, nodeExtent, nodeOrigin, resolved, resolving);
  });
}

/**
 * Bounding box enclosing all nodes in the lookup that pass the filter.
 * Was `getInternalNodesBounds`.
 */
export function getInternalNodesBounds(
  nodeLookup: NodeLookup,
  filter?: (node: InternalNode) => boolean,
): Rect {
  let box: Box = {
    x: Number.POSITIVE_INFINITY,
    y: Number.POSITIVE_INFINITY,
    x2: Number.NEGATIVE_INFINITY,
    y2: Number.NEGATIVE_INFINITY,
  };
  let hasVisibleNodes = false;

  nodeLookup.forEach((node: InternalNode) => {
    if (filter === undefined || filter(node)) {
      box = getBoundsOfBoxes(box, internalNodeToBox(node));
      hasVisibleNodes = true;
    }
  });

  return hasVisibleNodes ? boxToRect(box) : { x: 0, y: 0, width: 0, height: 0 };
}

/**
 * Nodes (partially or fully) inside the given screen rect.
 * Was `getNodesInside(nodes, rect, [tx, ty, tScale], partially, excludeNonSelectable)`.
 * `forceInitialRender` makes unmeasured nodes count as visible (viewport
 * rendering); pass false for box selection so untouched nodes are not
 * swept into the selection.
 */
export function getNodesInside(
  nodeLookup: NodeLookup,
  rect: Rect,
  transform: Transform,
  partially: boolean = false,
  excludeNonSelectableNodes: boolean = false,
  forceInitialRender: boolean = true,
): InternalNode[] {
  // viewport rect in flow coordinates
  const paneX = (rect.x - transform.x) / transform.zoom;
  const paneY = (rect.y - transform.y) / transform.zoom;
  const paneWidth = rect.width / transform.zoom;
  const paneHeight = rect.height / transform.zoom;

  const visibleNodes: InternalNode[] = [];

  nodeLookup.forEach((node: InternalNode) => {
    if ((excludeNonSelectableNodes && !node.selectable) || node.hidden) {
      return;
    }

    const width = node.dimensionWidth;
    const height = node.dimensionHeight;
    const x = node.positionAbsolute.x;
    const y = node.positionAbsolute.y;

    const overlappingArea = getRectsOverlappingArea(
      paneX, paneY, paneWidth, paneHeight, x, y, width, height,
    );
    const area = width * height;

    const partiallyVisible = partially && overlappingArea > 0;
    // render unmeasured nodes at least once so they can be measured
    const initialRender = forceInitialRender && node.handleBounds === undefined;
    const isVisible = initialRender || partiallyVisible || overlappingArea >= area;

    if (isVisible || node.dragging) {
      visibleNodes.push(node);
    }
  });

  return visibleNodes;
}

/** Edges that touch any of the given node ids. */
export function getConnectedEdges<T extends FlowEdgeData>(
  nodeIds: Set<string>,
  edges: FlowEdge<T>[],
): FlowEdge<T>[] {
  return edges.filter((edge: FlowEdge<T>) => nodeIds.has(edge.source) || nodeIds.has(edge.target));
}

/** Nodes eligible for fitView (was getFitViewNodes). */
export function getFitViewNodes(nodeLookup: NodeLookup, options?: FitViewOptions): NodeLookup {
  const fitViewNodes: NodeLookup = new Map<string, InternalNode>();
  const optionNodeIds = options?.nodeIds ? new Set<string>(options.nodeIds) : undefined;

  nodeLookup.forEach((node: InternalNode) => {
    let isVisible: boolean;

    if (options?.includeHiddenNodes) {
      isVisible = node.dimensionWidth > 0 && node.dimensionHeight > 0;
    } else {
      isVisible = node.measured.width !== undefined && node.measured.width > 0 &&
        node.measured.height !== undefined && node.measured.height > 0 && !node.hidden;
    }

    if (isVisible && (optionNodeIds === undefined || optionNodeIds.has(node.id))) {
      fitViewNodes.set(node.id, node);
    }
  });

  return fitViewNodes;
}

/**
 * Pure fitView math (was fitViewport minus panZoom.setViewport).
 * Returns the viewport to apply, or undefined when there is nothing to fit.
 */
export function calcFitViewport(
  nodeLookup: NodeLookup,
  width: number,
  height: number,
  minZoom: number,
  maxZoom: number,
  options?: FitViewOptions,
): Viewport | undefined {
  if (nodeLookup.size === 0 || width <= 0 || height <= 0) {
    return undefined;
  }

  const nodesToFit = getFitViewNodes(nodeLookup, options);
  if (nodesToFit.size === 0) {
    return undefined;
  }

  const bounds = getInternalNodesBounds(nodesToFit);
  const padding: Padding = options?.padding ?? { ratio: 0.1 };

  return getViewportForBounds(
    bounds,
    width,
    height,
    options?.minZoom ?? minZoom,
    options?.maxZoom ?? maxZoom,
    padding,
  );
}

export interface NodePositionResult {
  position: XYPosition;
  positionAbsolute: XYPosition;
}

export interface ExpandParentResult {
  position: XYPosition;
  changedNodeIds: string[];
}

function expandParentRecursive(
  node: InternalNode,
  nextPosition: XYPosition,
  nodeLookup: NodeLookup,
  changedIds: Set<string>,
  expanding: Set<string>,
  nodeOrigin: NodeOrigin,
): XYPosition {
  if (!node.expandParent || node.parentId === undefined || expanding.has(node.id)) {
    return nextPosition;
  }
  const parent = nodeLookup.get(node.parentId);
  if (parent === undefined || parent.id === node.id) {
    return nextPosition;
  }

  expanding.add(node.id);
  const childOriginX = node.origin?.x ?? nodeOrigin.x;
  const childOriginY = node.origin?.y ?? nodeOrigin.y;
  const childLeft = nextPosition.x - node.dimensionWidth * childOriginX;
  const childTop = nextPosition.y - node.dimensionHeight * childOriginY;
  const leftGrowth = Math.min(childLeft, 0);
  const topGrowth = Math.min(childTop, 0);
  const right = Math.max(parent.dimensionWidth, childLeft + node.dimensionWidth);
  const bottom = Math.max(parent.dimensionHeight, childTop + node.dimensionHeight);
  const nextWidth = right - leftGrowth;
  const nextHeight = bottom - topGrowth;
  let adjustedPosition: XYPosition = {
    x: nextPosition.x - leftGrowth,
    y: nextPosition.y - topGrowth,
  };

  if (leftGrowth !== 0 || topGrowth !== 0 ||
    nextWidth !== parent.dimensionWidth || nextHeight !== parent.dimensionHeight) {
    const oldWidth = parent.dimensionWidth;
    const oldHeight = parent.dimensionHeight;
    const parentOriginX = parent.origin?.x ?? nodeOrigin.x;
    const parentOriginY = parent.origin?.y ?? nodeOrigin.y;
    parent.position = {
      x: parent.position.x + leftGrowth + (nextWidth - oldWidth) * parentOriginX,
      y: parent.position.y + topGrowth + (nextHeight - oldHeight) * parentOriginY,
    };
    parent.width = nextWidth;
    parent.height = nextHeight;
    parent.measured = { width: nextWidth, height: nextHeight };
    changedIds.add(parent.id);

    if (leftGrowth !== 0 || topGrowth !== 0) {
      nodeLookup.forEach((sibling: InternalNode) => {
        if (sibling.parentId === parent.id && sibling.id !== node.id) {
          sibling.position = {
            x: sibling.position.x - leftGrowth,
            y: sibling.position.y - topGrowth,
          };
          changedIds.add(sibling.id);
        }
      });
    }

    const expandedParentPosition = expandParentRecursive(
      parent, parent.position, nodeLookup, changedIds, expanding, nodeOrigin,
    );
    if (expandedParentPosition.x !== parent.position.x ||
      expandedParentPosition.y !== parent.position.y) {
      parent.position = expandedParentPosition;
      changedIds.add(parent.id);
    }
  }

  expanding.delete(node.id);
  return adjustedPosition;
}

/**
 * Expands parent bounds before applying a child drag. Left/top growth shifts
 * siblings so their absolute positions stay unchanged.
 */
export function expandParentForNode(
  nodeId: string,
  nextPosition: XYPosition,
  nodeLookup: NodeLookup,
  nodeExtent?: CoordinateExtent,
  nodeOrigin: NodeOrigin = defaultNodeOrigin(),
): ExpandParentResult {
  const node = nodeLookup.get(nodeId);
  const changedIds = new Set<string>();
  if (node === undefined || !node.expandParent) {
    return { position: nextPosition, changedNodeIds: [] };
  }
  const position = expandParentRecursive(
    node, nextPosition, nodeLookup, changedIds, new Set<string>(), nodeOrigin,
  );
  updateAbsolutePositions(nodeLookup, nodeExtent, nodeOrigin);
  return {
    position,
    changedNodeIds: Array.from(changedIds),
  };
}

/**
 * Calculates the next user position and top-left absolute position of a node,
 * taking its parent, origin and coordinate extent into account.
 */
export function calculateNodePosition(
  nodeId: string,
  nextPosition: XYPosition,
  nodeLookup: NodeLookup,
  nodeExtent?: CoordinateExtent,
  nodeOrigin: NodeOrigin = defaultNodeOrigin(),
): NodePositionResult | undefined {
  const node = nodeLookup.get(nodeId);
  if (!node) {
    return undefined;
  }

  const originX = node.origin?.x ?? nodeOrigin.x;
  const originY = node.origin?.y ?? nodeOrigin.y;
  const nodeWidth = node.dimensionWidth;
  const nodeHeight = node.dimensionHeight;
  const dimensions: PartialDimensions = {
    width: nodeWidth,
    height: nodeHeight,
  };
  const localTopLeft: XYPosition = {
    x: nextPosition.x - nodeWidth * originX,
    y: nextPosition.y - nodeHeight * originY,
  };
  const parent = node.parentId === undefined ? undefined : nodeLookup.get(node.parentId);
  let positionAbsolute: XYPosition;

  if (parent !== undefined && parent.id !== node.id) {
    const localExtent = node.extentType === NodeExtentType.Parent
      ? parentExtent(parent)
      : node.extent;
    const clampedLocal = localExtent === undefined
      ? localTopLeft
      : clampPosition(localTopLeft, localExtent, dimensions);
    const absolute: XYPosition = {
      x: parent.positionAbsolute.x + clampedLocal.x,
      y: parent.positionAbsolute.y + clampedLocal.y,
    };
    positionAbsolute = nodeExtent === undefined
      ? absolute
      : clampPosition(absolute, nodeExtent, dimensions);
  } else {
    const extent: CoordinateExtent | undefined = node.extent ?? nodeExtent;
    positionAbsolute = extent === undefined
      ? localTopLeft
      : clampPosition(localTopLeft, extent, dimensions);
  }

  const parentX = parent !== undefined && parent.id !== node.id
    ? parent.positionAbsolute.x
    : 0;
  const parentY = parent !== undefined && parent.id !== node.id
    ? parent.positionAbsolute.y
    : 0;

  return {
    position: {
      x: positionAbsolute.x - parentX + nodeWidth * originX,
      y: positionAbsolute.y - parentY + nodeHeight * originY,
    },
    positionAbsolute,
  };
}
