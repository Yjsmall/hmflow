import { describe, it, expect } from '@ohos/hypium';
import { FlowStore } from '../main/ets/store/FlowStore';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import {
  EdgeChange, EdgeChangeType, EdgeSelectionChange,
  NodeChange, NodeChangeType, NodeSelectionChange,
} from '../main/ets/types/changes';
import { SelectionMode } from '../main/ets/types/general';
import { FlowSelection } from '../main/ets/types/events';

interface TestNodeData extends FlowNodeData {
  label: string;
}

function makeSelectionStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' } as TestNodeData },
    { id: 'b', position: { x: 200, y: 100 }, data: { label: 'b' } as TestNodeData },
    { id: 'c', position: { x: 400, y: 300 }, data: { label: 'c' } as TestNodeData },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('b', 100, 40);
  store.updateNodeMeasured('c', 100, 40);

  const edges: FlowEdge<FlowEdgeData>[] = [
    { id: 'e-ab', source: 'a', target: 'b' },
    { id: 'e-bc', source: 'b', target: 'c' },
  ];
  store.setEdges(edges);

  // identity transform, canvas 800x600
  store.updateDimensions(800, 600);
  return store;
}

export default function selectionTest() {
  describe('selectionTest', () => {
    it('box_selection_selects_inside_nodes', 0, () => {
      const store = makeSelectionStore();
      // rect covering a and b but not c (identity transform)
      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 250, y: 150 });
      expect(store.userSelectionRect?.width).assertEqual(260);
      store.endSelection();

      expect(store.userSelectionRect).assertUndefined();
      expect(store.nodeLookup.get('a')?.selected).assertTrue();
      expect(store.nodeLookup.get('b')?.selected).assertTrue();
      expect(store.nodeLookup.get('c')?.selected).assertFalse();
      expect(store.edgeLookup.get('e-ab')?.selected).assertTrue();
      expect(store.edgeLookup.get('e-bc')?.selected).assertTrue();
    });

    it('box_selection_updates_nodes_and_edges_before_pointer_up', 0, () => {
      const store = makeSelectionStore();
      let selectionChanges = 0;
      let nodeChanges = 0;
      let edgeChanges = 0;
      store.onSelectionChange = () => selectionChanges++;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => nodeChanges += changes.length;
      store.onEdgesChange = (changes: EdgeChange<FlowEdgeData>[]) => edgeChanges += changes.length;

      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 150, y: 100 });

      expect(store.nodeLookup.get('a')?.selected).assertTrue();
      expect(store.edgeLookup.get('e-ab')?.selected).assertTrue();
      expect(store.edgeLookup.get('e-bc')?.selected ?? false).assertFalse();
      expect(nodeChanges).assertEqual(1);
      expect(edgeChanges).assertEqual(1);
      expect(selectionChanges).assertEqual(1);
      store.endSelection();
      expect(selectionChanges).assertEqual(1);
    });

    it('box_selection_replaces_live_selection_as_rect_moves', 0, () => {
      const store = makeSelectionStore();
      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 150, y: 100 });
      expect(store.nodeLookup.get('a')?.selected).assertTrue();

      store.updateSelection({ x: -5, y: -5 });
      expect(store.nodeLookup.get('a')?.selected).assertFalse();
      expect(store.edgeLookup.get('e-ab')?.selected).assertFalse();
    });

    it('box_selection_skips_non_selectable_connected_edges', 0, () => {
      const store = makeSelectionStore();
      store.setEdges([
        { id: 'locked', source: 'a', target: 'b', selectable: false },
        { id: 'open', source: 'a', target: 'c' },
      ]);

      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 150, y: 100 });

      expect(store.edgeLookup.get('locked')?.selected ?? false).assertFalse();
      expect(store.edgeLookup.get('open')?.selected).assertTrue();
    });

    it('box_selection_emits_select_changes', 0, () => {
      const store = makeSelectionStore();
      const received: string[] = [];
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        changes.forEach((change: NodeChange<FlowNodeData>) => {
          if (change.type === NodeChangeType.Select) {
            const selectChange = change as NodeSelectionChange;
            received.push(`${selectChange.id}:${selectChange.selected}`);
          }
        });
      };

      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 150, y: 100 });
      store.endSelection();

      // only a becomes selected; no change for b/c
      expect(received.length).assertEqual(1);
      expect(received[0]).assertEqual('a:true');
    });

    it('full_selection_requires_complete_containment', 0, () => {
      const store = makeSelectionStore();
      store.selectionMode = SelectionMode.Full;
      // Intersects the right half of a, but does not fully contain it.
      store.startSelection({ x: 50, y: -10 });
      store.updateSelection({ x: 150, y: 50 });
      store.endSelection();
      expect(store.nodeLookup.get('a')?.selected).assertFalse();

      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 110, y: 50 });
      store.endSelection();
      expect(store.nodeLookup.get('a')?.selected).assertTrue();
    });

    it('toggle_node_selected', 0, () => {
      const store = makeSelectionStore();
      store.toggleNodeSelected('a');
      expect(store.nodeLookup.get('a')?.selected).assertTrue();
      store.toggleNodeSelected('a');
      expect(store.nodeLookup.get('a')?.selected).assertFalse();
    });

    it('toggle_edge_selected', 0, () => {
      const store = makeSelectionStore();
      let selected: boolean = false;
      store.onEdgesChange = (changes: EdgeChange<FlowEdgeData>[]) => {
        if (changes[0].type === EdgeChangeType.Select) {
          selected = (changes[0] as EdgeSelectionChange).selected;
        }
      };

      store.toggleEdgeSelected('e-ab');
      expect(store.edgeLookup.get('e-ab')?.selected).assertTrue();
      expect(store.selectedEdges.length).assertEqual(1);
      expect(selected).assertTrue();

      store.toggleEdgeSelected('e-ab');
      expect(store.edgeLookup.get('e-ab')?.selected).assertFalse();
      expect(store.selectedEdges.length).assertEqual(0);
    });

    it('selection_events_and_getSelection_return_snapshots', 0, () => {
      const store = makeSelectionStore();
      let callbackNodeIsSnapshot = false;
      let callbackEdgeIsSnapshot = false;
      store.onSelectionChange = (selection: FlowSelection) => {
        if (selection.nodes.length > 0) {
          callbackNodeIsSnapshot = selection.nodes[0] !== store.nodeLookup.get('a')?.userNode;
          selection.nodes[0].selected = false;
        }
        if (selection.edges.length > 0) {
          callbackEdgeIsSnapshot = selection.edges[0] !== store.edgeLookup.get('e-ab');
          selection.edges[0].selected = false;
        }
      };

      store.toggleNodeSelected('a');
      store.toggleEdgeSelected('e-ab');

      expect(callbackNodeIsSnapshot).assertTrue();
      expect(callbackEdgeIsSnapshot).assertTrue();
      expect(store.nodeLookup.get('a')?.selected).assertTrue();
      expect(store.edgeLookup.get('e-ab')?.selected).assertTrue();

      const selection = store.getSelection();
      selection.nodes[0].position.x = 999;
      selection.edges[0].selected = false;
      expect(store.getNode('a')?.position.x).assertEqual(0);
      expect(store.getEdge('e-ab')?.selected).assertTrue();
    });

    it('toggle_edge_respects_selectable_false', 0, () => {
      const store = makeSelectionStore();
      store.setEdges([
        { id: 'locked', source: 'a', target: 'b', selectable: false },
      ]);
      store.toggleEdgeSelected('locked');
      expect(store.edgeLookup.get('locked')?.selected).assertUndefined();
    });

    it('global_elements_selectable_disables_user_selection', 0, () => {
      const store = makeSelectionStore();
      store.elementsSelectable = false;
      store.toggleNodeSelected('a');
      store.toggleEdgeSelected('e-ab');
      store.startSelection({ x: -10, y: -10 });
      store.updateSelection({ x: 250, y: 150 });

      expect(store.getSelection().nodes.length).assertEqual(0);
      expect(store.getSelection().edges.length).assertEqual(0);
      expect(store.userSelectionRect).assertUndefined();
    });

    it('delete_selected_edge', 0, () => {
      const store = makeSelectionStore();
      store.toggleEdgeSelected('e-ab');
      const counts = store.deleteSelected();
      expect(counts[0]).assertEqual(0);
      expect(counts[1]).assertEqual(1);
      expect(store.edgeLookup.has('e-ab')).assertFalse();
      expect(store.edgeLookup.has('e-bc')).assertTrue();
    });

    it('move_selected_nodes_by_delta', 0, () => {
      const store = makeSelectionStore();
      store.setSelection(new Set<string>(['a', 'b']));

      const snapshot = store.snapshotSelectedPositions();
      expect(snapshot.size).assertEqual(2);

      store.moveNodesBy(snapshot, { x: 10, y: 20 });
      expect(store.nodeLookup.get('a')?.position.x).assertEqual(10);
      expect(store.nodeLookup.get('a')?.position.y).assertEqual(20);
      expect(store.nodeLookup.get('b')?.position.x).assertEqual(210);
      expect(store.nodeLookup.get('b')?.position.y).assertEqual(120);
      // c untouched
      expect(store.nodeLookup.get('c')?.position.x).assertEqual(400);
    });

    it('move_nodes_snaps_to_grid', 0, () => {
      const store = makeSelectionStore();
      store.snapToGrid = true;
      store.snapGrid = { x: 20, y: 20 };
      store.setSelection(new Set<string>(['a']));
      const snapshot = store.snapshotSelectedPositions();
      store.moveNodesBy(snapshot, { x: 13, y: 27 });
      expect(store.nodeLookup.get('a')?.position.x).assertEqual(20);
      expect(store.nodeLookup.get('a')?.position.y).assertEqual(20);
    });

    it('multi_drag_uses_one_snap_offset_for_the_selection', 0, () => {
      const store = makeSelectionStore();
      store.setNodes([
        { id: 'a', position: { x: 10, y: 10 }, data: { label: 'a' } as TestNodeData },
        { id: 'b', position: { x: 83, y: 47 }, data: { label: 'b' } as TestNodeData },
      ]);
      store.updateNodeMeasured('a', 20, 20);
      store.updateNodeMeasured('b', 20, 20);
      store.snapToGrid = true;
      store.snapGrid = { x: 20, y: 20 };
      store.setSelection(new Set<string>(['a', 'b']));

      const snapshots = store.snapshotDragItems();
      store.moveDragItemsBy(snapshots, { x: 13, y: 27 });

      expect(store.nodeLookup.get('a')?.position.x).assertEqual(20);
      expect(store.nodeLookup.get('a')?.position.y).assertEqual(40);
      expect(store.nodeLookup.get('b')?.position.x).assertEqual(93);
      expect(store.nodeLookup.get('b')?.position.y).assertEqual(77);
      expect((store.nodeLookup.get('b')?.position.x ?? 0) -
        (store.nodeLookup.get('a')?.position.x ?? 0)).assertEqual(73);
    });

    it('multi_drag_clamps_the_whole_selection_to_node_extent', 0, () => {
      const store = makeSelectionStore();
      store.setNodes([
        { id: 'a', position: { x: 10, y: 10 }, data: { label: 'a' } as TestNodeData },
        { id: 'b', position: { x: 70, y: 30 }, data: { label: 'b' } as TestNodeData },
      ]);
      store.updateNodeMeasured('a', 40, 20);
      store.updateNodeMeasured('b', 40, 20);
      store.nodeExtent = { minX: 0, minY: 0, maxX: 120, maxY: 80 };
      store.setSelection(new Set<string>(['a', 'b']));

      const snapshots = store.snapshotDragItems();
      store.moveDragItemsBy(snapshots, { x: 40, y: 50 });

      expect(store.nodeLookup.get('a')?.position.x).assertEqual(20);
      expect(store.nodeLookup.get('a')?.position.y).assertEqual(40);
      expect(store.nodeLookup.get('b')?.position.x).assertEqual(80);
      expect(store.nodeLookup.get('b')?.position.y).assertEqual(60);
      expect((store.nodeLookup.get('b')?.position.x ?? 0) -
        (store.nodeLookup.get('a')?.position.x ?? 0)).assertEqual(60);
    });

    it('selected_nodes_are_elevated_and_sorted', 0, () => {
      const store = makeSelectionStore();
      const nodes: FlowNode<FlowNodeData>[] = [
        {
          id: 'a', position: { x: 0, y: 0 },
          data: { label: 'a' } as TestNodeData, zIndex: 10,
        },
        {
          id: 'b', position: { x: 200, y: 100 },
          data: { label: 'b' } as TestNodeData, zIndex: 20,
        },
      ];
      store.setNodes(nodes);
      store.setSelection(new Set<string>(['a']));
      expect(store.nodeLookup.get('a')?.z).assertEqual(1010);
      expect(store.visibleNodes[store.visibleNodes.length - 1].id).assertEqual('a');

      store.setElevateNodesOnSelect(false);
      expect(store.nodeLookup.get('a')?.z).assertEqual(10);
      expect(store.visibleNodes[store.visibleNodes.length - 1].id).assertEqual('b');
    });

    it('delete_selected_removes_nodes_and_connected_edges', 0, () => {
      const store = makeSelectionStore();
      store.setSelection(new Set<string>(['b']));

      const counts = store.deleteSelected();
      // node b removed; e-ab and e-bc both touch b -> removed
      expect(counts[0]).assertEqual(1);
      expect(counts[1]).assertEqual(2);
      expect(store.nodeLookup.has('b')).assertFalse();
      expect(store.edges.length).assertEqual(0);
      expect(store.edgeLookup.has('e-ab')).assertFalse();
    });

    it('delete_selected_respects_deletable_false', 0, () => {
      const store = makeSelectionStore();
      const nodes: FlowNode<FlowNodeData>[] = [
        { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' } as TestNodeData, deletable: false },
        { id: 'b', position: { x: 200, y: 100 }, data: { label: 'b' } as TestNodeData },
        { id: 'c', position: { x: 400, y: 300 }, data: { label: 'c' } as TestNodeData },
      ];
      store.setNodes(nodes);
      store.setSelection(new Set<string>(['a', 'b']));

      const counts = store.deleteSelected();
      // a is not deletable; only b (and its edges) go away
      expect(counts[0]).assertEqual(1);
      expect(store.nodeLookup.has('a')).assertTrue();
      expect(store.nodeLookup.has('b')).assertFalse();
    });

    it('delete_selected_stops_at_non_deletable_descendant', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent', position: { x: 0, y: 0 }, selected: true,
          data: { label: 'parent' } as TestNodeData,
        },
        {
          id: 'locked-child', parentId: 'parent', position: { x: 10, y: 10 },
          deletable: false, data: { label: 'locked-child' } as TestNodeData,
        },
        {
          id: 'grandchild', parentId: 'locked-child', position: { x: 5, y: 5 },
          data: { label: 'grandchild' } as TestNodeData,
        },
      ]);

      const counts = store.deleteSelected();

      expect(counts[0]).assertEqual(1);
      expect(store.getNode('parent')).assertUndefined();
      expect(store.getNode('locked-child') !== undefined).assertTrue();
      expect(store.getNode('grandchild') !== undefined).assertTrue();
    });
  });
}
