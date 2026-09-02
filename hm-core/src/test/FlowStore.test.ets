import { describe, it, expect } from '@ohos/hypium';
import { FlowStore } from '../main/ets/store/FlowStore';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { FlowEdge, FlowEdgeData, MarkerType } from '../main/ets/types/edge';
import { Connection, Position, Viewport } from '../main/ets/types/general';
import { HandleConnectionLike, HandleType } from '../main/ets/types/handle';
import { NodeChange, NodeChangeType, NodePositionChange } from '../main/ets/types/changes';
import { FlowDeleteResult, FlowSelection } from '../main/ets/types/events';

interface TestNodeData extends FlowNodeData {
  label: string;
}

interface TestEdgeData extends FlowEdgeData {
  operation: string;
}

function makeStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' } as TestNodeData },
    { id: 'b', position: { x: 200, y: 100 }, data: { label: 'b' } as TestNodeData },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('b', 100, 40);

  const edges: FlowEdge<FlowEdgeData>[] = [
    { id: 'e1', source: 'a', target: 'b' },
  ];
  store.setEdges(edges);

  store.registerHandle({
    nodeId: 'a', handleId: undefined, type: HandleType.Source, position: Position.Right,
    x: 99, y: 18, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });
  store.registerHandle({
    nodeId: 'b', handleId: undefined, type: HandleType.Target, position: Position.Left,
    x: 0, y: 18, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });

  return store;
}

export default function flowStoreTest() {
  describe('flowStoreTest', () => {
    it('setNodes_builds_lookup', 0, () => {
      const store = makeStore();
      expect(store.nodeLookup.size).assertEqual(2);
      expect(store.nodeList.length).assertEqual(2);
      expect(store.nodeLookup.get('a')?.measured.width).assertEqual(100);
    });

    it('setNodes_reuses_internal_nodes', 0, () => {
      const store = makeStore();
      const before = store.nodeLookup.get('a');
      const nodes: FlowNode<FlowNodeData>[] = [
        { id: 'a', position: { x: 50, y: 50 }, data: { label: 'a2' } as TestNodeData },
      ];
      store.setNodes(nodes);
      const after = store.nodeLookup.get('a');
      // same instance reused: measured size survives the sync
      expect(before === after).assertTrue();
      expect(after?.measured.width).assertEqual(100);
      expect(after?.position.x).assertEqual(50);
      // removed node dropped
      expect(store.nodeLookup.has('b')).assertFalse();
    });

    it('updateNodeMeasured_ignores_degenerate_size', 0, () => {
      const store = makeStore();
      // A node clipped out of the viewport reports 0x0 via onAreaChange.
      // The last good measurement must survive: fitView, MiniMap bounds and
      // edge routing all drop zero-sized nodes (regression: real-device bug
      // where a node dragged off-screen vanished from fitView).
      store.updateNodeMeasured('a', 0, 0);
      expect(store.nodeLookup.get('a')?.measured.width).assertEqual(100);
      expect(store.nodeLookup.get('a')?.measured.height).assertEqual(40);
    });

    it('applyNodeChanges_position', 0, () => {
      const store = makeStore();
      const change: NodePositionChange = {
        id: 'a', type: NodeChangeType.Position, position: { x: 30, y: 40 }, dragging: true,
      };
      const changes: NodeChange<FlowNodeData>[] = [change];
      store.applyNodeChangesToStore(changes);

      const node = store.nodeLookup.get('a');
      expect(node?.position.x).assertEqual(30);
      expect(node?.position.y).assertEqual(40);
      expect(node?.positionAbsolute.x).assertEqual(30);
      expect(node?.dragging).assertTrue();
    });

    it('live_resize_and_commit', 0, () => {
      const store = makeStore();
      store.updateNodeRect('a', { x: 10, y: 20, width: 160, height: 70 });
      expect(store.nodeLookup.get('a')?.position.x).assertEqual(10);
      expect(store.nodeLookup.get('a')?.dimensionWidth).assertEqual(160);
      expect(store.nodeLookup.get('a')?.dimensionHeight).assertEqual(70);

      let changeCount = 0;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        changeCount = changes.length;
      };
      store.commitNodeResize('a', { x: 15, y: 25, width: 180, height: 80 });
      expect(changeCount).assertEqual(2);
      expect(store.nodeLookup.get('a')?.position.y).assertEqual(25);
      expect(store.nodeLookup.get('a')?.width).assertEqual(180);
      expect(store.nodeLookup.get('a')?.height).assertEqual(80);
      expect(store.getNode('a')?.width).assertEqual(180);
    });

    it('internal_updates_do_not_mutate_controlled_node', 0, () => {
      const store = new FlowStore();
      const controlledNode: FlowNode<FlowNodeData> = {
        id: 'controlled',
        position: { x: 10, y: 20 },
        width: 100,
        height: 40,
        selected: true,
        data: { label: 'controlled' } as TestNodeData,
      };
      store.setNodes([controlledNode]);

      store.commitNodeResize('controlled', { x: 30, y: 40, width: 160, height: 70 });
      store.moveSelectedBy({ x: 5, y: -5 });

      expect(controlledNode.position.x).assertEqual(10);
      expect(controlledNode.position.y).assertEqual(20);
      expect(controlledNode.width).assertEqual(100);
      expect(controlledNode.height).assertEqual(40);
      expect(controlledNode.measured).assertUndefined();
      expect(store.getNode('controlled')?.position.x).assertEqual(35);
      expect(store.getNode('controlled')?.position.y).assertEqual(35);
      expect(store.getNode('controlled')?.width).assertEqual(160);
    });

    it('addNodeItems_preserves_internal_node_state', 0, () => {
      const store = makeStore();
      store.updateNodePosition('a', { x: 45, y: 55 });
      store.addNodeItems([{
        id: 'c', position: { x: 400, y: 0 }, data: { label: 'c' } as TestNodeData,
      }]);

      expect(store.getNode('a')?.position.x).assertEqual(45);
      expect(store.getNode('a')?.position.y).assertEqual(55);
      expect(store.getNode('c') !== undefined).assertTrue();
    });

    it('zoomBy_keeps_center_stationary', 0, () => {
      const store = makeStore();
      store.setTransform({ x: 100, y: 50, zoom: 1 });
      store.zoomBy(2, { x: 390, y: 422 });

      // k' = 2; x' = 390 - (390 - 100) * 2 = -190; y' = 422 - (422 - 50) * 2 = -322
      expect(store.viewport.zoom).assertClose(2, 1e-9);
      expect(store.viewport.x).assertClose(-190, 1e-9);
      expect(store.viewport.y).assertClose(-322, 1e-9);
    });

    it('zoomBy_clamps_to_maxZoom', 0, () => {
      const store = makeStore();
      store.setTransform({ x: 0, y: 0, zoom: 1 });
      store.zoomBy(10, { x: 0, y: 0 });
      expect(store.viewport.zoom).assertClose(2, 1e-9);
    });

    it('fitView_centers_nodes', 0, () => {
      const store = makeStore();
      store.updateDimensions(390, 844);
      const ok = store.fitView();
      expect(ok).assertTrue();
      // bounds: x 0..300, y 0..140 -> viewport must be zoom-clamped and centered
      expect(store.viewport.zoom >= 0.5 && store.viewport.zoom <= 2).assertTrue();
      // center of bounds (150, 70) maps to canvas center (195, 422)
      const z = store.viewport.zoom;
      expect(store.viewport.x + 150 * z).assertClose(195, 1e-6);
      expect(store.viewport.y + 70 * z).assertClose(422, 1e-6);
    });

    it('viewport_helper_api', 0, () => {
      const store = makeStore();
      store.updateDimensions(390, 844);

      const centered = store.setCenter(150, 70, { zoom: 1 });
      expect(centered).assertTrue();
      expect(store.viewport.x).assertClose(45, 1e-9);
      expect(store.viewport.y).assertClose(352, 1e-9);

      const viewport = store.getViewport();
      expect(viewport.x).assertClose(45, 1e-9);
      expect(viewport.y).assertClose(352, 1e-9);
      expect(viewport.zoom).assertClose(1, 1e-9);

      store.panBy({ x: 5, y: -2 });
      expect(store.viewport.x).assertClose(50, 1e-9);
      expect(store.viewport.y).assertClose(350, 1e-9);
    });

    it('viewport_change_lifecycle', 0, () => {
      const store = makeStore();
      let starts = 0;
      let moves = 0;
      let ends = 0;
      store.onMoveStart = (_viewport: Viewport) => starts++;
      store.onMove = (_viewport: Viewport) => moves++;
      store.onMoveEnd = (_viewport: Viewport) => ends++;

      store.beginViewportChange();
      store.panBy({ x: 10, y: 20 });
      store.panBy({ x: 5, y: -5 });
      store.endViewportChange();

      expect(starts).assertEqual(1);
      expect(moves).assertEqual(2);
      expect(ends).assertEqual(1);
      expect(store.viewport.x).assertEqual(15);
      expect(store.viewport.y).assertEqual(15);
    });

    it('instance_query_update_and_coordinate_api', 0, () => {
      const store = makeStore();
      store.setTransform({ x: 10, y: 20, zoom: 2 });
      const screen = store.flowToScreenPosition({ x: 15, y: 25 });
      expect(screen.x).assertEqual(40);
      expect(screen.y).assertEqual(70);
      const flow = store.screenToFlowPosition(screen);
      expect(flow.x).assertEqual(15);
      expect(flow.y).assertEqual(25);

      expect(store.getNode('a')?.id).assertEqual('a');
      expect(store.getEdge('e1')?.id).assertEqual('e1');
      expect(store.getNodeConnections('a').length).assertEqual(1);
      expect(store.getNodesBounds(['a', 'b']).width).assertEqual(300);
      expect(store.getIntersectingNodes(
        { x: 50, y: 10, width: 170, height: 120 },
      ).length).assertEqual(2);
      expect(store.isNodeIntersecting(
        'a', { x: 10, y: 10, width: 20, height: 20 },
      )).assertTrue();

      expect(store.updateNode('a', {
        position: { x: 30, y: 40 },
        hidden: true,
      })).assertTrue();
      expect(store.getNode('a')?.position.x).assertEqual(30);
      expect(store.getNode('a')?.hidden).assertTrue();
      expect(store.updateEdge('e1', {
        label: 'updated',
        animated: true,
      })).assertTrue();
      expect(store.getEdge('e1')?.label).assertEqual('updated');
      expect(store.toObject().viewport.zoom).assertEqual(2);
    });

    it('fitBounds_centers_rect', 0, () => {
      const store = makeStore();
      store.updateDimensions(390, 844);
      const ok = store.fitBounds(
        { x: 0, y: 0, width: 300, height: 140 },
        { padding: 0.1 },
      );
      expect(ok).assertTrue();
      const viewport = store.getViewport();
      expect(viewport.x + 150 * viewport.zoom).assertClose(195, 1e-6);
      expect(viewport.y + 70 * viewport.zoom).assertClose(422, 1e-6);
    });

    it('edgePaths_resolves_bezier', 0, () => {
      const store = makeStore();
      const paths = store.edgePaths;
      expect(paths.length).assertEqual(1);
      // source handle right side of a: (0+99+8, 0+18+4) = (107, 22)
      // target handle left side of b: (200+0, 100+18+4) = (200, 122)
      expect(paths[0].d.startsWith('M107,22')).assertTrue();
      expect(paths[0].d.endsWith('200,122')).assertTrue();
    });

    it('edgePaths_follows_node_drag', 0, () => {
      const store = makeStore();
      store.updateNodePosition('a', { x: 10, y: 20 });
      const paths = store.edgePaths;
      // source anchor moved by the same delta
      expect(paths[0].d.startsWith('M117,42')).assertTrue();
    });

    it('visible_nodes_are_not_culled_by_default', 0, () => {
      const store = makeStore();
      store.updateDimensions(120, 80);
      expect(store.visibleNodes.length).assertEqual(2);

      store.onlyRenderVisibleElements = true;
      expect(store.visibleNodes.length).assertEqual(1);
      expect(store.visibleNodes[0].id).assertEqual('a');
    });

    it('culled_node_keeps_edge_handle_bounds', 0, () => {
      const store = makeStore();
      store.updateDimensions(120, 80);
      store.onlyRenderVisibleElements = true;
      expect(store.visibleNodes.some((node) => node.id === 'b')).assertFalse();

      // Mirrors HandleComponent.aboutToDisappear after b leaves the viewport.
      store.unregisterHandle('b', undefined, HandleType.Target);

      expect(store.handleRegistry.get('b', undefined, HandleType.Target)).assertUndefined();
      expect(store.nodeLookup.get('b')?.handleBounds?.target?.length).assertEqual(1);
      expect(store.edgePaths.length).assertEqual(1);
    });

    it('visible_node_unregister_removes_edge_handle_bounds', 0, () => {
      const store = makeStore();
      store.updateDimensions(120, 80);
      store.onlyRenderVisibleElements = true;

      store.unregisterHandle('a', undefined, HandleType.Source);

      expect(store.nodeLookup.get('a')?.handleBounds?.source?.length).assertEqual(0);
      expect(store.edgePaths.length).assertEqual(0);
    });

    it('edgePaths_carries_render_metadata', 0, () => {
      const store = makeStore();
      store.setEdges([{
        id: 'decorated',
        source: 'a',
        target: 'b',
        type: 'custom',
        label: 'A to B',
        interactionWidth: 32,
        data: { operation: 'transform' } as TestEdgeData,
        markerStart: { type: MarkerType.Arrow },
        markerEnd: { type: MarkerType.ArrowClosed, color: '#ff0000' },
      }]);

      const item = store.edgePaths[0];
      expect(item.label).assertEqual('A to B');
      expect(item.type).assertEqual('custom');
      expect(item.interactionWidth).assertEqual(32);
      expect(item.selectable).assertTrue();
      expect(item.reconnectable).assertTrue();
      expect(item.source).assertEqual('a');
      expect(item.target).assertEqual('b');
      expect((item.data as TestEdgeData).operation).assertEqual('transform');
      expect(item.markerStart?.type).assertEqual(MarkerType.Arrow);
      expect(item.markerEnd?.color).assertEqual('#ff0000');
      expect(item.sourceX).assertClose(107, 1e-9);
      expect(item.targetY).assertClose(122, 1e-9);
    });

    it('default_edge_options_drive_render_and_interaction', 0, () => {
      const store = makeStore();
      store.setDefaultEdgeOptions({
        animated: true,
        selectable: false,
        deletable: false,
        reconnectable: false,
        interactionWidth: 30,
        markerEnd: MarkerType.ArrowClosed,
      });

      const item = store.edgePaths[0];
      expect(item.animated).assertTrue();
      expect(item.selectable).assertFalse();
      expect(item.reconnectable).assertFalse();
      expect(item.interactionWidth).assertEqual(30);
      expect(item.markerEnd?.type).assertEqual(MarkerType.ArrowClosed);
      store.toggleEdgeSelected('e1');
      expect(store.getEdge('e1')?.selected ?? false).assertFalse();
      expect(store.deleteElements({ edgeIds: ['e1'] }).edges.length).assertEqual(0);
    });

    it('explicit_edge_values_override_defaults_and_defaults_refresh', 0, () => {
      const store = makeStore();
      store.setDefaultEdgeOptions({ hidden: true, animated: true, selectable: false });
      expect(store.edgePaths.length).assertEqual(0);

      store.setDefaultEdgeOptions({ hidden: false, animated: true, selectable: false });
      store.setEdges([{
        id: 'e1', source: 'a', target: 'b', animated: false, selectable: true,
        markerEnd: { type: MarkerType.Arrow, width: 18 },
      }]);
      const item = store.edgePaths[0];
      expect(item.animated).assertFalse();
      expect(item.selectable).assertTrue();
      expect(item.markerEnd?.width).assertEqual(18);
    });

    it('applies_default_edge_options_without_overriding_edge_values', 0, () => {
      const store = makeStore();
      store.defaultEdgeOptions = {
        type: 'straight', interactionWidth: 32, selectable: false,
        reconnectable: HandleType.Target,
      };
      store.setEdges([
        { id: 'defaulted', source: 'a', target: 'b' },
        { id: 'override', source: 'a', target: 'b', type: 'smoothstep', selectable: true },
      ]);

      expect(store.getEdge('defaulted')?.type).assertEqual('straight');
      expect(store.getEdge('defaulted')?.interactionWidth).assertEqual(32);
      expect(store.getEdge('defaulted')?.selectable).assertFalse();
      expect(store.getEdge('override')?.type).assertEqual('smoothstep');
      expect(store.getEdge('override')?.selectable).assertTrue();
      const defaulted = store.edgePaths.find((item) => item.id === 'defaulted');
      expect(defaulted?.sourceReconnectable).assertFalse();
      expect(defaulted?.targetReconnectable).assertTrue();
    });

    it('applies_global_node_origin_when_node_omits_origin', 0, () => {
      const store = new FlowStore();
      store.nodeOrigin = { x: 0.5, y: 0.5 };
      store.setNodes([{
        id: 'centered', position: { x: 100, y: 80 }, width: 40, height: 20,
        data: { label: 'centered' } as TestNodeData,
      }]);

      expect(store.nodeLookup.get('centered')?.positionAbsolute.x).assertEqual(80);
      expect(store.nodeLookup.get('centered')?.positionAbsolute.y).assertEqual(70);
    });

    it('edgePaths_applies_path_style_and_z_options', 0, () => {
      const store = makeStore();
      store.setEdges([
        {
          id: 'front',
          source: 'a',
          target: 'b',
          type: 'smoothstep',
          pathOptions: { offset: 5, borderRadius: 2 },
          style: {
            strokeColor: '#123456',
            strokeWidth: 4,
            selectedStrokeColor: '#ff0000',
          },
          labelStyle: { fontSize: 14, fontColor: '#654321' },
          zIndex: 10,
        },
        {
          id: 'back',
          source: 'a',
          target: 'b',
          type: 'smoothstep',
          pathOptions: { offset: 30, borderRadius: 2 },
          zIndex: -5,
        },
      ]);
      const paths = store.edgePaths;
      expect(paths[0].id).assertEqual('back');
      expect(paths[1].id).assertEqual('front');
      expect(paths[1].d === paths[0].d).assertFalse();
      expect(paths[1].style?.strokeColor).assertEqual('#123456');
      expect(paths[1].style?.strokeWidth).assertEqual(4);
      expect(paths[1].labelStyle?.fontSize).assertEqual(14);
      expect(paths[1].zIndex).assertEqual(10);
    });

    it('edgePaths_resolves_simplebezier', 0, () => {
      const store = makeStore();
      store.setEdges([{
        id: 'simple', source: 'a', target: 'b', type: 'simplebezier',
      }]);
      expect(store.edgePaths[0].d)
        .assertEqual('M107,22 C153.5,22 153.5,122 200,122');
    });

    it('edgePaths_resolves_multiple_positioned_handles', 0, () => {
      const store = makeStore();
      store.registerHandle({
        nodeId: 'b', handleId: 'upper', type: HandleType.Target, position: Position.Left,
        x: -4, y: 3, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.setEdges([{
        id: 'upper-edge', source: 'a', target: 'b', targetHandle: 'upper',
      }]);

      expect(store.edgePaths[0].targetX).assertClose(196, 1e-9);
      expect(store.edgePaths[0].targetY).assertClose(107, 1e-9);
    });

    it('handle_level_connection_options_are_respected', 0, () => {
      const store = makeStore();
      store.registerHandle({
        nodeId: 'b', handleId: 'blocked', type: HandleType.Target, position: Position.Left,
        x: -4, y: 0, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: false,
      });
      store.registerHandle({
        nodeId: 'b', handleId: 'rejected', type: HandleType.Target, position: Position.Left,
        x: -4, y: 32, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
        isValidConnection: (_connection: HandleConnectionLike): boolean => false,
      });

      store.startConnection('a', undefined, HandleType.Source, Position.Right, { x: 107, y: 22 });
      store.updateConnection({ x: 200, y: 104 });
      expect(store.connection.toHandle?.id === 'blocked').assertFalse();

      store.updateConnection({ x: 200, y: 136 });
      expect(store.connection.toHandle?.id).assertEqual('rejected');
      expect(store.connection.isValid).assertFalse();
    });

    it('click_connection_completes_at_exact_handle', 0, () => {
      const store = makeStore();
      let received: string = '';
      let starts = 0;
      let ends = 0;
      store.onConnect = (connection: Connection) => {
        received = `${connection.source}->${connection.target}`;
      };
      store.onConnectStart = () => starts++;
      store.onConnectEnd = (connection: Connection | undefined) => {
        if (connection !== undefined) {
          ends++;
        }
      };

      store.startConnection('a', undefined, HandleType.Source, Position.Right, { x: 107, y: 22 });
      const result = store.endConnectionAtHandle('b', undefined, HandleType.Target);

      expect(result?.source).assertEqual('a');
      expect(result?.target).assertEqual('b');
      expect(received).assertEqual('a->b');
      expect(starts).assertEqual(1);
      expect(ends).assertEqual(1);
      expect(store.connection.inProgress).assertFalse();
    });

    it('selection_and_delete_lifecycle', 0, () => {
      const store = makeStore();
      let selectionCount = 0;
      let deletedNodes = 0;
      let deletedEdges = 0;
      store.onSelectionChange = (selection: FlowSelection) => {
        selectionCount = selection.nodes.length + selection.edges.length;
      };
      store.toggleNodeSelected('a');
      expect(selectionCount).assertEqual(1);

      store.onBeforeDelete = (_result: FlowDeleteResult): boolean => false;
      expect(store.deleteSelected()[0]).assertEqual(0);
      expect(store.nodeLookup.has('a')).assertTrue();

      store.onBeforeDelete = (_result: FlowDeleteResult): boolean => true;
      store.onNodesDelete = (nodes: FlowNode<FlowNodeData>[]) => {
        deletedNodes = nodes.length;
      };
      store.onEdgesDelete = (edges: FlowEdge<FlowEdgeData>[]) => {
        deletedEdges = edges.length;
      };
      const deleted = store.deleteSelected();
      expect(deleted[0]).assertEqual(1);
      expect(deleted[1]).assertEqual(1);
      expect(deletedNodes).assertEqual(1);
      expect(deletedEdges).assertEqual(1);
      expect(selectionCount).assertEqual(0);
    });

    it('keyboard_style_selection_move', 0, () => {
      const store = makeStore();
      let changed = 0;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        changed = changes.length;
      };
      store.toggleNodeSelected('a');
      expect(store.moveSelectedBy({ x: 5, y: -5 })).assertEqual(1);
      expect(store.getNode('a')?.position.x).assertEqual(5);
      expect(store.getNode('a')?.position.y).assertEqual(-5);
      expect(changed).assertEqual(1);
    });

    it('click_selection_is_exclusive_until_multi_selection_is_active', 0, () => {
      const store = makeStore();
      store.clickNode('a');
      store.clickNode('a');
      expect(store.getNode('a')?.selected).assertTrue();

      store.multiSelectionActive = true;
      store.clickNode('b');
      expect(store.getSelection().nodes.length).assertEqual(2);
      store.clickNode('a');
      expect(store.getNode('a')?.selected).assertFalse();
      expect(store.getNode('b')?.selected).assertTrue();

      store.multiSelectionActive = false;
      store.clickEdge('e1');
      expect(store.getSelection().nodes.length).assertEqual(0);
      expect(store.getEdge('e1')?.selected).assertTrue();
      store.clickEdge('e1');
      expect(store.getEdge('e1')?.selected).assertTrue();
      store.multiSelectionActive = true;
      store.clickEdge('e1');
      expect(store.getEdge('e1')?.selected).assertFalse();
    });

    it('deleteElements_deletes_requested_items', 0, () => {
      const store = makeStore();
      const result = store.deleteElements({ nodeIds: ['a'] });
      expect(result.nodes.length).assertEqual(1);
      expect(result.nodes[0].id).assertEqual('a');
      expect(result.edges.length).assertEqual(1);
      expect(store.getNode('a')).assertUndefined();
      expect(store.getEdge('e1')).assertUndefined();
    });

    it('deleteElements_recursively_deletes_descendants_and_edges', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'grandchild', parentId: 'child', position: { x: 5, y: 5 },
          data: { label: 'grandchild' } as TestNodeData,
        },
        {
          id: 'child', parentId: 'parent', position: { x: 10, y: 10 },
          data: { label: 'child' } as TestNodeData,
        },
        {
          id: 'parent', position: { x: 0, y: 0 },
          data: { label: 'parent' } as TestNodeData,
        },
        {
          id: 'outside', position: { x: 300, y: 0 },
          data: { label: 'outside' } as TestNodeData,
        },
      ]);
      store.setEdges([
        { id: 'child-edge', source: 'child', target: 'outside' },
        { id: 'grandchild-edge', source: 'grandchild', target: 'outside' },
        { id: 'locked-edge', source: 'parent', target: 'outside', deletable: false },
      ]);

      const result = store.deleteElements({ nodeIds: ['parent'] });

      expect(result.nodes.length).assertEqual(3);
      expect(result.edges.length).assertEqual(2);
      expect(store.getNode('parent')).assertUndefined();
      expect(store.getNode('child')).assertUndefined();
      expect(store.getNode('grandchild')).assertUndefined();
      expect(store.getNode('outside') !== undefined).assertTrue();
      expect(store.getEdge('locked-edge') !== undefined).assertTrue();
    });

    it('reconnects_edge_source_from_opposite_endpoint', 0, () => {
      const store = makeStore();
      store.addNodeItems([{
        id: 'c',
        position: { x: 400, y: 0 },
        data: { label: 'c' } as TestNodeData,
      }]);
      store.updateNodeMeasured('c', 100, 40);
      store.registerHandle({
        nodeId: 'c', handleId: undefined,
        type: HandleType.Source, position: Position.Right,
        x: 99, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      let callbackCalled = false;
      store.onReconnect = (_oldEdge: FlowEdge<FlowEdgeData>, connection: Connection) => {
        callbackCalled = connection.source === 'c' && connection.target === 'b';
      };

      expect(store.startReconnect('e1', HandleType.Source)).assertTrue();
      store.updateConnection({ x: 507, y: 22 });
      expect(store.connection.isValid).assertTrue();
      const result = store.endConnection();

      expect(result?.source).assertEqual('c');
      expect(store.edges[0].id).assertEqual('e1');
      expect(store.edges[0].source).assertEqual('c');
      expect(store.edges[0].target).assertEqual('b');
      expect(callbackCalled).assertTrue();
    });

    it('reconnect_respects_reconnectable_false', 0, () => {
      const store = makeStore();
      store.setEdges([{
        id: 'locked', source: 'a', target: 'b', reconnectable: false,
      }]);
      expect(store.startReconnect('locked', HandleType.Target)).assertFalse();
      expect(store.connection.inProgress).assertFalse();
    });

    it('reconnect_respects_endpoint_specific_reconnectable', 0, () => {
      const store = makeStore();
      store.setEdges([{
        id: 'source-only', source: 'a', target: 'b', reconnectable: HandleType.Source,
      }]);
      expect(store.startReconnect('source-only', HandleType.Target)).assertFalse();
      expect(store.startReconnect('source-only', HandleType.Source)).assertTrue();
      store.cancelConnection();
    });

    it('connection_lifecycle', 0, () => {
      const store = makeStore();
      let received: string = '';
      store.onConnect = (connection) => {
        received = `${connection.source}->${connection.target}`;
      };

      // start dragging from a's source handle (anchor 107,22)
      store.startConnection('a', undefined, HandleType.Source, Position.Right, { x: 107, y: 22 });
      expect(store.connection.inProgress).assertTrue();

      // move pointer onto b's target handle (200,122)
      store.updateConnection({ x: 200, y: 122 });
      expect(store.connection.isValid).assertTrue();
      expect(store.connection.toHandle?.nodeId).assertEqual('b');

      const connection = store.endConnection();
      expect(connection?.source).assertEqual('a');
      expect(connection?.target).assertEqual('b');
      expect(received).assertEqual('a->b');
      expect(store.connection.inProgress).assertFalse();
    });

    it('connection_cancel_when_no_handle', 0, () => {
      const store = makeStore();
      store.startConnection('a', undefined, HandleType.Source, Position.Right, { x: 107, y: 22 });
      // pointer far away from any handle
      store.updateConnection({ x: 5000, y: 5000 });
      expect(store.connection.isValid).assertUndefined();
      const connection = store.endConnection();
      expect(connection).assertUndefined();
    });
  });
}
