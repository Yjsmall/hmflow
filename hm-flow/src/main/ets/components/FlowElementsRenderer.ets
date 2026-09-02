import {
  EdgePathItem, FlowStore, getEdgeAtPoint, InternalNode, XYPosition,
} from 'hm-core';
import { EdgeItemRenderer, edgeRenderKey } from './EdgeRenderer';
import { NodeWrapper } from './NodeWrapper';

/**
 * Renders edge items and nodes as siblings so their computed z indexes share
 * one stacking context. Edges are declared first, therefore a node wins when
 * both have the same z index while nested edges can still sit above parents.
 */
@ComponentV2
export struct FlowElementsRenderer {
  @Param store: FlowStore = new FlowStore();
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};

  private contains(node: InternalNode, point: XYPosition): boolean {
    return point.x >= node.positionAbsolute.x &&
      point.x <= node.positionAbsolute.x + node.dimensionWidth &&
      point.y >= node.positionAbsolute.y &&
      point.y <= node.positionAbsolute.y + node.dimensionHeight;
  }

  private nodeCoversEdge(point: XYPosition, edge: EdgePathItem): boolean {
    return this.store.visibleNodes.some((node: InternalNode) =>
      node.z >= edge.zIndex && this.contains(node, point));
  }

  private handleTap(event: GestureEvent): void {
    if (!this.store.interactive || event.fingerList.length === 0) {
      return;
    }
    const finger = event.fingerList[0];
    const point = this.store.screenToFlowPosition({
      x: finger.globalX - this.store.canvasGlobalX,
      y: finger.globalY - this.store.canvasGlobalY,
    });
    const edge = getEdgeAtPoint(this.store.edgePaths, point);
    if (edge !== undefined && !this.nodeCoversEdge(point, edge)) {
      this.store.clickEdge(edge.id);
    }
  }

  build() {
    Stack() {
      ForEach(
        this.store.edgePaths,
        (item: EdgePathItem) => {
          EdgeItemRenderer({ store: this.store, item, edgeTypes: this.edgeTypes })
        },
        (item: EdgePathItem) => edgeRenderKey(item),
      )
      ForEach(
        this.store.visibleNodes,
        (node: InternalNode) => {
          NodeWrapper({ store: this.store, node, nodeTypes: this.nodeTypes })
        },
        (node: InternalNode) => node.id,
      )
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
    .gesture(
      TapGesture({ count: 1 })
        .onAction((event: GestureEvent) => {
          this.handleTap(event);
        })
    )
  }
}
