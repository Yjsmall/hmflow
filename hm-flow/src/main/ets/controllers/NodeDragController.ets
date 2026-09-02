import {
  AutoPanResult, copyNode, FlowNode, FlowNodeData, FlowStore, InternalNode,
  NodeChange, NodeChangeType, NodeDragSnapshot, NodePositionChange, XYPosition,
} from 'hm-core';
import { AutoPanController } from './AutoPanController';
import { FrameScheduler, IntervalFrameScheduler } from './FrameScheduler';

/** Owns one node-drag transaction, including multi-drag and auto-pan. */
export class NodeDragController {
  private store: FlowStore;
  private readonly autoPan: AutoPanController;
  private dragItems: Map<string, NodeDragSnapshot> = new Map<string, NodeDragSnapshot>();
  private dragDelta: XYPosition = { x: 0, y: 0 };
  private autoPanFlowOffset: XYPosition = { x: 0, y: 0 };
  private primaryNodeId: string | undefined = undefined;
  private active: boolean = false;
  private draggingSelection: boolean = false;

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
    this.finish();
    this.store = store;
    this.autoPan.setStore(store);
  }

  start(nodeId: string, pointer: XYPosition): boolean {
    this.finish();
    const node = this.store.nodeLookup.get(nodeId);
    if (node === undefined || !node.draggable || !this.store.nodesDraggable ||
      !this.store.interactive) {
      return false;
    }

    if ((!this.store.selectNodesOnDrag || !node.selectable) &&
      !this.store.multiSelectionActive && !node.selected) {
      this.store.clearSelection();
    } else if (this.store.selectNodesOnDrag && node.selectable && !node.selected) {
      this.store.selectNode(node.id);
    }

    this.dragItems = this.store.snapshotDragItems(node.id);
    if (this.dragItems.size === 0) {
      return false;
    }
    this.dragDelta = { x: 0, y: 0 };
    this.autoPanFlowOffset = { x: 0, y: 0 };
    this.primaryNodeId = node.id;
    this.active = true;
    this.draggingSelection = this.dragItems.size > 1;
    this.dragItems.forEach((_item: NodeDragSnapshot, id: string) => {
      const draggedNode = this.store.nodeLookup.get(id);
      if (draggedNode !== undefined) {
        draggedNode.dragging = true;
      }
    });
    this.autoPan.start(pointer, this.store.autoPanOnNodeDrag, (movement: AutoPanResult) => {
      const zoom = this.store.getZoom();
      if (zoom <= 0) {
        return;
      }
      this.autoPanFlowOffset.x -= movement.x / zoom;
      this.autoPanFlowOffset.y -= movement.y / zoom;
      this.updateDraggedNodes();
      this.emitPositionChanges(true);
    });
    const draggedNodes = this.eventDraggedNodes();
    this.store.onNodeDragStart?.(this.eventNode(node), draggedNodes);
    if (this.draggingSelection) {
      this.store.onSelectionDragStart?.(draggedNodes);
    }
    return true;
  }

  update(pointer: XYPosition, screenOffset: XYPosition): boolean {
    if (!this.active) {
      return false;
    }
    const zoom = this.store.getZoom();
    if (zoom <= 0) {
      return false;
    }
    this.autoPan.updatePointer(pointer);
    this.dragDelta = { x: screenOffset.x / zoom, y: screenOffset.y / zoom };
    this.updateDraggedNodes();
    this.emitPositionChanges(true);
    const node = this.primaryNode();
    if (node !== undefined) {
      const draggedNodes = this.eventDraggedNodes();
      this.store.onNodeDrag?.(this.eventNode(node), draggedNodes);
      if (this.draggingSelection) {
        this.store.onSelectionDrag?.(draggedNodes);
      }
    }
    return true;
  }

  finish(): boolean {
    this.autoPan.stop();
    if (!this.active) {
      return false;
    }
    this.active = false;
    this.emitPositionChanges(false);
    const node = this.primaryNode();
    if (node !== undefined) {
      const draggedNodes = this.eventDraggedNodes();
      this.store.onNodeDragStop?.(this.eventNode(node), draggedNodes);
      if (this.draggingSelection) {
        this.store.onSelectionDragStop?.(draggedNodes);
      }
    }
    this.draggingSelection = false;
    this.primaryNodeId = undefined;
    this.dragItems.clear();
    return true;
  }

  dispose(): void {
    this.finish();
  }

  get isActive(): boolean {
    return this.active;
  }

  private primaryNode(): InternalNode | undefined {
    return this.primaryNodeId === undefined
      ? undefined
      : this.store.nodeLookup.get(this.primaryNodeId);
  }

  private updateDraggedNodes(): void {
    this.store.moveDragItemsBy(this.dragItems, {
      x: this.dragDelta.x + this.autoPanFlowOffset.x,
      y: this.dragDelta.y + this.autoPanFlowOffset.y,
    });
  }

  private eventNode(node: InternalNode): FlowNode<FlowNodeData> {
    const eventNode = copyNode(node.userNode);
    eventNode.position = { x: node.position.x, y: node.position.y };
    eventNode.selected = node.selected;
    eventNode.dragging = node.dragging;
    return eventNode;
  }

  private eventDraggedNodes(): FlowNode<FlowNodeData>[] {
    const nodes: FlowNode<FlowNodeData>[] = [];
    this.dragItems.forEach((_item: NodeDragSnapshot, id: string) => {
      const node = this.store.nodeLookup.get(id);
      if (node !== undefined) {
        nodes.push(this.eventNode(node));
      }
    });
    return nodes;
  }

  private emitPositionChanges(dragging: boolean): void {
    const changes: NodeChange<FlowNodeData>[] = [];
    this.dragItems.forEach((_item: NodeDragSnapshot, id: string) => {
      const moved = this.store.nodeLookup.get(id);
      if (moved !== undefined) {
        const change: NodePositionChange = {
          id,
          type: NodeChangeType.Position,
          position: { x: moved.position.x, y: moved.position.y },
          dragging,
        };
        changes.push(change);
      }
    });
    if (changes.length > 0) {
      this.store.applyNodeChangesToStore(changes);
    }
  }
}
