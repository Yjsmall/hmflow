import { describe, expect, it } from '@ohos/hypium';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import { Position } from '../main/ets/types/general';
import { Handle, HandleType } from '../main/ets/types/handle';
import { FlowNode, FlowNodeData, InternalNode } from '../main/ets/types/node';
import { FlowStore } from '../main/ets/store/FlowStore';

function largeStore(nodeCount: number): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [];
  const edges: FlowEdge<FlowEdgeData>[] = [];
  for (let index = 0; index < nodeCount; index++) {
    nodes.push({
      id: `n${index}`,
      position: { x: (index % 50) * 140, y: Math.floor(index / 50) * 80 },
      width: 100,
      height: 40,
      data: {},
    });
    if (index > 0) {
      edges.push({ id: `e${index - 1}-${index}`, source: `n${index - 1}`, target: `n${index}` });
    }
  }
  store.setNodes(nodes);
  store.nodeLookup.forEach((node: InternalNode) => {
    const source: Handle = {
      nodeId: node.id, x: 96, y: 16, width: 8, height: 8,
      type: HandleType.Source, position: Position.Right,
    };
    const target: Handle = {
      nodeId: node.id, x: -4, y: 16, width: 8, height: 8,
      type: HandleType.Target, position: Position.Left,
    };
    node.handleBounds = { source: [source], target: [target] };
  });
  store.setEdges(edges);
  return store;
}

export default function performanceTest() {
  describe('performanceTest', () => {
    it('caches_unchanged_paths_in_a_1000_node_graph', 0, () => {
      const store = largeStore(1000);
      store.resetPerformanceStats();
      expect(store.edgePaths.length).assertEqual(999);
      let stats = store.getPerformanceStats();
      expect(stats.edgePathCacheMisses).assertEqual(999);

      store.setEdges(store.edges);
      expect(store.edgePaths.length).assertEqual(999);
      stats = store.getPerformanceStats();
      expect(stats.edgePathCacheHits).assertEqual(999);

      store.resetPerformanceStats();
      store.updateNodePosition('n500', { x: 10, y: 900 });
      expect(store.edgePaths.length).assertEqual(999);
      stats = store.getPerformanceStats();
      expect(stats.edgePathCacheMisses).assertEqual(2);
      expect(stats.edgePathCacheHits).assertEqual(997);
    });

    it('reuses_node_z_order_across_viewport_changes', 0, () => {
      const store = largeStore(500);
      store.onlyRenderVisibleElements = true;
      store.updateDimensions(1200, 800);
      store.resetPerformanceStats();

      expect(store.visibleNodes.length > 0).assertTrue();
      store.setTransform({ x: -400, y: -200, zoom: 1 });
      expect(store.visibleNodes.length > 0).assertTrue();
      store.setTransform({ x: -800, y: -400, zoom: 1 });
      expect(store.visibleNodes.length > 0).assertTrue();

      expect(store.getPerformanceStats().nodeSorts).assertEqual(1);
    });
  });
}
