/**
 * hm-core: framework-agnostic core logic of HmFlow, ported from @xyflow/system.
 */

// types
export {
  Position, oppositePosition,
  XYPosition, XYZPosition, Dimensions, PartialDimensions, Rect, Box,
  Transform, CoordinateExtent, infiniteExtent, NodeOrigin, defaultNodeOrigin,
  SnapGrid, Viewport, Connection, HandleConnection, ConnectionMode, OnConnect,
  OnError, ConnectionLookup, SelectionMode, SelectionRect, Padding, FitViewOptions, FlowKeyCode,
} from './src/main/ets/types/general';

export {
  FlowNodeData, FlowNode, NodeExtentType, NodeMeasured, NodeHandle,
  NodeHandleBounds, NodeBounds, InternalNode, NodeLookup, NodeDragSnapshot,
} from './src/main/ets/types/node';

export {
  FlowEdgeData, FlowEdge, EdgePathItem, EdgeLookup, EdgePosition, EdgeMarker,
  EdgeMarkerType, DefaultEdgeOptions,
  MarkerType, ConnectionLineType, SmoothStepPathOptions, StepPathOptions,
  BezierPathOptions, EdgePathOptions, EdgeStyle, EdgeLabelStyle,
  OnReconnect, OnReconnectStart, OnReconnectEnd,
} from './src/main/ets/types/edge';

export {
  HandleType, Handle, HandleProps, HandleBounds, handleKey,
  OnConnectStartParams, IsValidConnection, HandleConnectionLike,
} from './src/main/ets/types/handle';

export {
  NodeChangeType, NodeDimensionChange, NodePositionChange, NodeSelectionChange,
  NodeRemoveChange, NodeAddChange, NodeReplaceChange, NodeChange,
  EdgeChangeType, EdgeSelectionChange, EdgeRemoveChange, EdgeAddChange,
  EdgeReplaceChange, EdgeChange, OnNodesChange, OnEdgesChange,
} from './src/main/ets/types/changes';

export {
  PanOnScrollMode, ViewportHelperFunctionOptions, SetCenterOptions,
  FitBoundsOptions, OnMove, OnMoveStart, OnMoveEnd, PanZoomStep,
} from './src/main/ets/types/panzoom';

export {
  FlowSelection, FlowDeleteResult, OnNodeDrag, OnNodeClick, OnEdgeClick, OnPaneClick,
  OnSelectionDrag, OnSelectionChange,
  OnSelectionStart, OnSelectionEnd, OnConnectStart, OnConnectEnd,
  OnNodesDelete, OnEdgesDelete, OnDelete, OnBeforeDelete, ReconnectEndpoint,
} from './src/main/ets/types/events';

export {
  FlowSnapshot, DeleteElementsOptions, FlowNodeUpdate, FlowEdgeUpdate,
} from './src/main/ets/types/instance';

// utils
export {
  AutoPanResult, calcAutoPan, clamp, clampPosition, constrainViewport,
  getBoundsOfBoxes, rectToBox, boxToRect,
  internalNodeToRect, internalNodeToBox, getBoundsOfRects,
  getRectsOverlappingArea, getOverlappingArea, isNumeric, snapPosition,
  pointToRendererPoint, rendererPointToPoint, getViewportForBounds,
  getNodeDimensions, nodeHasDimensions, getInternalNodeDimensions, areSetsEqual,
} from './src/main/ets/utils/transform';

export {
  calculateMultiDragSnapOffset, getDragSnapshotBounds, getMultiDragNodeExtent,
} from './src/main/ets/utils/drag';

export {
  getOutgoerIds, getIncomerIds, getOutgoers, getIncomers, getNodePositionWithOrigin,
  getInternalNodesBounds, getNodesInside, getConnectedEdges, getFitViewNodes,
  calcFitViewport, updateAbsolutePositions, calculateNodePosition, NodePositionResult,
  ExpandParentResult, expandParentForNode,
} from './src/main/ets/utils/graph';

export {
  EdgePathResult, EdgeCenterParams, ReconnectEdgeOptions, GetEdgeId,
  getEdgeCenter, isEdgeVisible, getElevatedEdgeZIndex,
  normalizeEdgeMarker, applyDefaultEdgeOptions,
  getEdgeId, addEdge, reconnectEdge,
} from './src/main/ets/utils/edges/edgeGeneral';

export {
  BezierCenterParams, GetBezierPathParams, getBezierEdgeCenter, getBezierPath,
} from './src/main/ets/utils/edges/bezier';
export {
  GetSimpleBezierPathParams, getSimpleBezierPath,
} from './src/main/ets/utils/edges/simplebezier';
export { GetStraightPathParams, getStraightPath } from './src/main/ets/utils/edges/straight';
export { GetSmoothStepPathParams, getSmoothStepPath } from './src/main/ets/utils/edges/smoothstep';

export {
  GetEdgePositionParams, getHandlePosition, getEdgePosition,
} from './src/main/ets/utils/edges/positions';

export { getEdgeMarkerCommands } from './src/main/ets/utils/edges/marker';

export {
  FromHandleRef, getClosestHandle, getHandle, isConnectionValid,
  areConnectionMapsEqual, handleConnectionChange, getConnectionStatus,
} from './src/main/ets/utils/connections';

export {
  updateConnectionLookup, copyNode, copyEdge,
  applyNodeChanges, applyEdgeChanges, createSelectionChange, getSelectionChanges,
} from './src/main/ets/utils/store';

export {
  defaultDeleteKeyCode, defaultMultiSelectionKeyCode,
  matchesFlowKeyCode, isFlowActivationKey,
} from './src/main/ets/utils/keyboard';

export { isNode, isEdge } from './src/main/ets/utils/elements';

export {
  MiniMapTransform, getViewportRect, getMiniMapTransform,
  flowPointToMiniMap, miniMapPointToFlow, flowRectToMiniMap,
} from './src/main/ets/utils/minimap';

export {
  ResizeDirection, CalculateNodeResizeParams, calculateNodeResize,
} from './src/main/ets/utils/resize';

export {
  distanceToEdgePath, getEdgeAtPoint,
} from './src/main/ets/utils/edgeHitTest';

// store
export {
  FlowStore, ViewportState, ConnectionState, FlowPerformanceStats,
} from './src/main/ets/store/FlowStore';
export { HandleRegistry } from './src/main/ets/store/HandleRegistry';
export {
  NodeInteractionBounds, NodeInteractionRegistry, NodeInteractionRole,
} from './src/main/ets/store/NodeInteractionRegistry';
