import { describe, expect, it } from '@ohos/hypium';
import { FlowStore } from '../main/ets/store/FlowStore';
import { HandleRegistry } from '../main/ets/store/HandleRegistry';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import { HandleType } from '../main/ets/types/handle';
import { Position } from '../main/ets/types/general';
import { updateAbsolutePositions } from '../main/ets/utils/graph';

interface TestNodeData extends FlowNodeData {
  label: string;
}

interface TestEdgeData extends FlowEdgeData {
  value: number;
}

function makeStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    {
      id: 'a', position: { x: 0, y: 0 }, width: 100, height: 40,
      data: { label: 'A' } as TestNodeData,
    },
    {
      id: 'hidden', position: { x: 1000, y: 1000 }, width: 200, height: 100,
      hidden: true, data: { label: 'hidden' } as TestNodeData,
    },
  ];
  const edges: FlowEdge<FlowEdgeData>[] = [{
    id: 'e', source: 'a', target: 'hidden', data: { value: 1 } as TestEdgeData,
  }];
  store.setNodes(nodes);
  store.setEdges(edges);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('hidden', 200, 100);
  store.updateDimensions(400, 200);
  return store;
}

export default function coreBoundaryTest() {
  describe('coreBoundaryTest', () => {
    it('render_transform_tracks_pan_zoom_pinch_and_fitview', 0, () => {
      const store = makeStore();
      store.panBy({ x: 10, y: -5 });
      expect(store.renderTransform.x).assertEqual(10);
      expect(store.renderTransform.y).assertEqual(-5);

      store.zoomTo(1.5);
      expect(store.renderTransform.zoom).assertClose(1.5, 1e-9);
      store.pinchTo(10, { x: 200, y: 100 }, store.viewport.transform);
      expect(store.renderTransform.zoom).assertEqual(store.maxZoom);

      expect(store.fitView({ nodeIds: ['a'] })).assertTrue();
      expect(store.renderTransform.x).assertEqual(store.viewport.x);
      expect(store.renderTransform.y).assertEqual(store.viewport.y);
      expect(store.renderTransform.zoom).assertEqual(store.viewport.zoom);
    });

    it('fitview_rejects_empty_selection_and_can_include_hidden_nodes', 0, () => {
      const store = makeStore();
      expect(store.fitView({ nodeIds: ['missing'] })).assertFalse();
      expect(store.fitView({ nodeIds: ['hidden'] })).assertFalse();
      expect(store.fitView({ nodeIds: ['hidden'], includeHiddenNodes: true })).assertTrue();
    });

    it('translate_extent_rejects_blocked_pan_and_constrains_all_transforms', 0, () => {
      const store = makeStore();
      store.translateExtent = { minX: 0, minY: 0, maxX: 500, maxY: 300 };
      let moves = 0;
      store.onMove = () => moves++;

      expect(store.setTransform({ x: 100, y: 100, zoom: 1 })).assertFalse();
      expect(store.viewport.x).assertEqual(0);
      expect(store.viewport.y).assertEqual(0);
      expect(store.panBy({ x: 10, y: 10 })).assertFalse();
      expect(moves).assertEqual(0);

      expect(store.panBy({ x: -300, y: -300 })).assertTrue();
      expect(store.viewport.x).assertEqual(-100);
      expect(store.viewport.y).assertEqual(-100);
      expect(moves).assertEqual(1);
    });

    it('public_getters_return_copies', 0, () => {
      const store = makeStore();
      const nodes = store.getNodes();
      const edges = store.getEdges();
      nodes[0].position.x = 999;
      const edgeData = edges[0].data as TestEdgeData;
      edgeData.value = 8;

      expect(store.getNode('a')?.position.x).assertEqual(0);
      // copyEdge protects the edge object; arbitrary user data intentionally remains shared.
      edges[0].source = 'changed';
      expect(store.getEdge('e')?.source).assertEqual('a');
      expect((store.getEdge('e')?.data as TestEdgeData).value).assertEqual(8);
    });

    it('click_protocol_updates_selection_before_emitting_snapshots', 0, () => {
      const store = makeStore();
      let nodeSelected = false;
      let edgeSelected = false;
      let paneX = 0;
      store.onNodeClick = (node) => nodeSelected = node.selected === true;
      store.onEdgeClick = (edge) => edgeSelected = edge.selected === true;
      store.onPaneClick = (position) => paneX = position.x;

      expect(store.clickNode('a')).assertTrue();
      expect(nodeSelected).assertTrue();
      expect(store.clickEdge('e')).assertTrue();
      expect(edgeSelected).assertTrue();
      store.setTransform({ x: 10, y: 0, zoom: 2 });
      expect(store.clickPane({ x: 50, y: 20 })).assertTrue();

      expect(store.getSelection().nodes.length).assertEqual(0);
      expect(store.getSelection().edges.length).assertEqual(0);
      expect(paneX).assertEqual(20);
    });

    it('handle_registry_supports_replace_remove_node_and_clear', 0, () => {
      const registry = new HandleRegistry();
      registry.upsert({
        nodeId: 'a', handleId: 'out', type: HandleType.Source, position: Position.Right,
        x: 10, y: 10, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      registry.upsert({
        nodeId: 'a', handleId: 'out', type: HandleType.Source, position: Position.Right,
        x: 20, y: 10, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      registry.upsert({
        nodeId: 'b', handleId: undefined, type: HandleType.Target, position: Position.Left,
        x: 0, y: 10, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });

      expect(registry.size).assertEqual(2);
      expect(registry.get('a', 'out', HandleType.Source)?.x).assertEqual(20);
      expect(registry.boundsOfNode('a').source.length).assertEqual(1);
      expect(registry.boundsOfNode('a').target.length).assertEqual(0);
      registry.removeAllOfNode('a');
      expect(registry.size).assertEqual(1);
      registry.clear();
      expect(registry.size).assertEqual(0);
    });

    it('cancel_operations_are_idempotent_without_active_transaction', 0, () => {
      const store = makeStore();
      let connectEnds = 0;
      let selectionEnds = 0;
      store.onConnectEnd = () => connectEnds++;
      store.onSelectionEnd = () => selectionEnds++;

      store.cancelConnection();
      store.cancelSelection();
      expect(connectEnds).assertEqual(0);
      expect(selectionEnds).assertEqual(0);

      store.startSelection({ x: 20, y: 20 });
      store.cancelSelection();
      expect(store.userSelectionRect).assertUndefined();
    });

    it('malformed_parent_cycles_resolve_without_recursion_or_nan', 0, () => {
      const store = new FlowStore();
      const nodes: FlowNode<FlowNodeData>[] = [
        {
          id: 'a', parentId: 'b', position: { x: 10, y: 20 }, width: 50, height: 30,
          data: { label: 'A' } as TestNodeData,
        },
        {
          id: 'b', parentId: 'a', position: { x: 5, y: 6 }, width: 50, height: 30,
          data: { label: 'B' } as TestNodeData,
        },
      ];
      store.setNodes(nodes);
      updateAbsolutePositions(store.nodeLookup);

      const a = store.getInternalNode('a');
      const b = store.getInternalNode('b');
      expect(Number.isFinite(a?.positionAbsolute.x ?? Number.NaN)).assertTrue();
      expect(Number.isFinite(a?.positionAbsolute.y ?? Number.NaN)).assertTrue();
      expect(Number.isFinite(b?.positionAbsolute.x ?? Number.NaN)).assertTrue();
      expect(Number.isFinite(b?.positionAbsolute.y ?? Number.NaN)).assertTrue();
    });
  });
}
