/**
 * Ported from @xyflow/system: utils/store.ts (updateConnectionLookup)
 * and @xyflow/react: utils/changes.ts (applyNodeChanges / applyEdgeChanges)
 *
 * ArkTS adaptations:
 * - Object spread ({ ...element }) is not supported in ArkTS -> explicit
 *   field-by-field copies in copyNode / copyEdge.
 * - String literal change tags -> NodeChangeType / EdgeChangeType enums.
 * - Sub-flow / parentId handling trimmed (MVP).
 */

import { ConnectionLookup, HandleConnection } from '../types/general';
import {
  EdgeAddChange, EdgeChange, EdgeChangeType, EdgeRemoveChange, EdgeReplaceChange,
  EdgeSelectionChange, NodeAddChange, NodeChange, NodeChangeType, NodeDimensionChange,
  NodePositionChange, NodeRemoveChange, NodeReplaceChange, NodeSelectionChange,
} from '../types/changes';
import { FlowEdge, FlowEdgeData } from '../types/edge';
import { FlowNode, FlowNodeData } from '../types/node';
import { HandleType } from '../types/handle';

/*
 * We add the connection to the connectionLookup at the following keys:
 * 1. nodeId, 2. nodeId-type, 3. nodeId-type-handleId
 */
function addConnectionToLookup(
  type: HandleType,
  connection: HandleConnection,
  connectionKey: string,
  connectionLookup: ConnectionLookup,
  nodeId: string,
  handleId: string | undefined,
): void {
  let key = nodeId;
  let nodeMap = connectionLookup.get(key);
  if (!nodeMap) {
    nodeMap = new Map<string, HandleConnection>();
  }
  nodeMap.set(connectionKey, connection);
  connectionLookup.set(key, nodeMap);

  key = `${nodeId}-${type}`;
  let typeMap = connectionLookup.get(key);
  if (!typeMap) {
    typeMap = new Map<string, HandleConnection>();
  }
  typeMap.set(connectionKey, connection);
  connectionLookup.set(key, typeMap);

  if (handleId !== undefined) {
    key = `${nodeId}-${type}-${handleId}`;
    let handleMap = connectionLookup.get(key);
    if (!handleMap) {
      handleMap = new Map<string, HandleConnection>();
    }
    handleMap.set(connectionKey, connection);
    connectionLookup.set(key, handleMap);
  }
}

/** Rebuilds the connection lookup and edge lookup from the edges array. */
export function updateConnectionLookup(
  connectionLookup: ConnectionLookup,
  edgeLookup: Map<string, FlowEdge<FlowEdgeData>>,
  edges: FlowEdge<FlowEdgeData>[],
): void {
  connectionLookup.clear();
  edgeLookup.clear();

  edges.forEach((edge: FlowEdge<FlowEdgeData>) => {
    const connection: HandleConnection = {
      edgeId: edge.id,
      source: edge.source,
      target: edge.target,
      sourceHandle: edge.sourceHandle,
      targetHandle: edge.targetHandle,
    };
    const sourceKey = `${edge.source}-${edge.sourceHandle ?? ''}--${edge.target}-${edge.targetHandle ?? ''}`;
    const targetKey = `${edge.target}-${edge.targetHandle ?? ''}--${edge.source}-${edge.sourceHandle ?? ''}`;

    addConnectionToLookup(
      HandleType.Source, connection, targetKey, connectionLookup, edge.source, edge.sourceHandle,
    );
    addConnectionToLookup(
      HandleType.Target, connection, sourceKey, connectionLookup, edge.target, edge.targetHandle,
    );

    edgeLookup.set(edge.id, edge);
  });
}

/** Explicit copy (ArkTS has no object spread). */
export function copyNode<T extends FlowNodeData>(node: FlowNode<T>): FlowNode<T> {
  return {
    id: node.id,
    position: { x: node.position.x, y: node.position.y },
    data: node.data,
    type: node.type,
    sourcePosition: node.sourcePosition,
    targetPosition: node.targetPosition,
    hidden: node.hidden,
    selected: node.selected,
    dragging: node.dragging,
    draggable: node.draggable,
    selectable: node.selectable,
    connectable: node.connectable,
    resizable: node.resizable,
    deletable: node.deletable,
    width: node.width,
    height: node.height,
    initialWidth: node.initialWidth,
    initialHeight: node.initialHeight,
    parentId: node.parentId,
    zIndex: node.zIndex,
    extentType: node.extentType,
    extent: node.extent,
    expandParent: node.expandParent,
    origin: node.origin,
    handles: node.handles,
    measured: node.measured,
    ariaLabel: node.ariaLabel,
    focusable: node.focusable,
  };
}

/** Explicit copy (ArkTS has no object spread). */
export function copyEdge<T extends FlowEdgeData>(edge: FlowEdge<T>): FlowEdge<T> {
  return {
    id: edge.id,
    type: edge.type,
    source: edge.source,
    target: edge.target,
    sourceHandle: edge.sourceHandle,
    targetHandle: edge.targetHandle,
    animated: edge.animated,
    hidden: edge.hidden,
    deletable: edge.deletable,
    selectable: edge.selectable,
    reconnectable: edge.reconnectable,
    label: edge.label,
    labelStyle: edge.labelStyle,
    style: edge.style,
    pathOptions: edge.pathOptions,
    data: edge.data,
    selected: edge.selected,
    markerStart: edge.markerStart,
    markerEnd: edge.markerEnd,
    zIndex: edge.zIndex,
    interactionWidth: edge.interactionWidth,
    ariaLabel: edge.ariaLabel,
    focusable: edge.focusable,
  };
}

/**
 * Applies node changes triggered internally (dragging, measuring, ...).
 * Drop-in equivalent of @xyflow/react applyNodeChanges: returns a NEW array.
 */
export function applyNodeChanges<T extends FlowNodeData>(
  changes: NodeChange<T>[],
  nodes: FlowNode<T>[],
): FlowNode<T>[] {
  const updatedNodes: FlowNode<T>[] = [];
  const changesMap = new Map<string, NodeChange<T>[]>();
  const addItemChanges: NodeAddChange<T>[] = [];

  changes.forEach((change: NodeChange<T>) => {
    if (change.type === NodeChangeType.Add) {
      addItemChanges.push(change as NodeAddChange<T>);
      return;
    }

    // add/replace/remove carry an id; narrow once for the map operations
    const id = (change as NodeRemoveChange).id;
    if (change.type === NodeChangeType.Remove || change.type === NodeChangeType.Replace) {
      // remove/replace makes every other queued change for this node irrelevant
      changesMap.set(id, [change]);
    } else {
      const elementChanges = changesMap.get(id);
      if (elementChanges) {
        elementChanges.push(change);
      } else {
        changesMap.set(id, [change]);
      }
    }
  });

  nodes.forEach((node: FlowNode<T>) => {
    const nodeChanges = changesMap.get(node.id);

    if (!nodeChanges) {
      updatedNodes.push(node);
      return;
    }

    if (nodeChanges[0].type === NodeChangeType.Remove) {
      return;
    }

    if (nodeChanges[0].type === NodeChangeType.Replace) {
      updatedNodes.push(copyNode((nodeChanges[0] as NodeReplaceChange<T>).item));
      return;
    }

    // shallow-copy once, then apply sequential changes mutably to the copy
    const updatedNode = copyNode(node);

    nodeChanges.forEach((change: NodeChange<T>) => {
      switch (change.type) {
        case NodeChangeType.Select: {
          updatedNode.selected = (change as NodeSelectionChange).selected;
          break;
        }
        case NodeChangeType.Position: {
          const positionChange = change as NodePositionChange;
          if (positionChange.position !== undefined) {
            updatedNode.position = {
              x: positionChange.position.x,
              y: positionChange.position.y,
            };
          }
          if (positionChange.dragging !== undefined) {
            updatedNode.dragging = positionChange.dragging;
          }
          break;
        }
        case NodeChangeType.Dimensions: {
          const dimensionChange = change as NodeDimensionChange;
          if (dimensionChange.dimensions !== undefined) {
            updatedNode.measured = {
              width: dimensionChange.dimensions.width,
              height: dimensionChange.dimensions.height,
            };
            if (dimensionChange.setAttributes) {
              updatedNode.width = dimensionChange.dimensions.width;
              updatedNode.height = dimensionChange.dimensions.height;
            }
          }
          break;
        }
        default:
          break;
      }
    });

    updatedNodes.push(updatedNode);
  });

  // adds are applied after everything else so indices stay correct
  addItemChanges.forEach((change: NodeAddChange<T>) => {
    if (change.index !== undefined) {
      updatedNodes.splice(change.index, 0, copyNode(change.item));
    } else {
      updatedNodes.push(copyNode(change.item));
    }
  });

  return updatedNodes;
}

/**
 * Applies edge changes. Drop-in equivalent of @xyflow/react applyEdgeChanges.
 */
export function applyEdgeChanges<T extends FlowEdgeData>(
  changes: EdgeChange<T>[],
  edges: FlowEdge<T>[],
): FlowEdge<T>[] {
  const updatedEdges: FlowEdge<T>[] = [];
  const changesMap = new Map<string, EdgeChange<T>[]>();
  const addItemChanges: EdgeAddChange<T>[] = [];

  changes.forEach((change: EdgeChange<T>) => {
    if (change.type === EdgeChangeType.Add) {
      addItemChanges.push(change as EdgeAddChange<T>);
      return;
    }

    const id = (change as EdgeRemoveChange).id;
    if (change.type === EdgeChangeType.Remove || change.type === EdgeChangeType.Replace) {
      changesMap.set(id, [change]);
    } else {
      const elementChanges = changesMap.get(id);
      if (elementChanges) {
        elementChanges.push(change);
      } else {
        changesMap.set(id, [change]);
      }
    }
  });

  edges.forEach((edge: FlowEdge<T>) => {
    const edgeChanges = changesMap.get(edge.id);

    if (!edgeChanges) {
      updatedEdges.push(edge);
      return;
    }

    if (edgeChanges[0].type === EdgeChangeType.Remove) {
      return;
    }

    if (edgeChanges[0].type === EdgeChangeType.Replace) {
      updatedEdges.push(copyEdge((edgeChanges[0] as EdgeReplaceChange<T>).item));
      return;
    }

    const updatedEdge = copyEdge(edge);

    edgeChanges.forEach((change: EdgeChange<T>) => {
      if (change.type === EdgeChangeType.Select) {
        updatedEdge.selected = (change as EdgeSelectionChange).selected;
      }
    });

    updatedEdges.push(updatedEdge);
  });

  addItemChanges.forEach((change: EdgeAddChange<T>) => {
    if (change.index !== undefined) {
      updatedEdges.splice(change.index, 0, copyEdge(change.item));
    } else {
      updatedEdges.push(copyEdge(change.item));
    }
  });

  return updatedEdges;
}

export function createSelectionChange(id: string, selected: boolean): NodeSelectionChange {
  return { id, type: NodeChangeType.Select, selected };
}

/**
 * Computes select/deselect changes for all items in the lookup.
 * When `mutateItem` is true the item's selected flag is updated in place too
 * (mirrors the drag-selection hack in the source).
 */
export function getSelectionChanges(
  items: Map<string, FlowNode<FlowNodeData>>,
  selectedIds: Set<string>,
  mutateItem: boolean = false,
): NodeSelectionChange[] {
  const changes: NodeSelectionChange[] = [];

  items.forEach((item: FlowNode<FlowNodeData>, id: string) => {
    const willBeSelected = selectedIds.has(id);

    // don't set all items to selected=false on the first selection
    if (!(item.selected === undefined && !willBeSelected) && item.selected !== willBeSelected) {
      if (mutateItem) {
        item.selected = willBeSelected;
      }
      changes.push(createSelectionChange(item.id, willBeSelected));
    }
  });

  return changes;
}
