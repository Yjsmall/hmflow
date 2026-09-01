import { describe, it, expect } from '@ohos/hypium';
import {
  NodeAddChange, NodeChange, NodeChangeType, NodePositionChange, NodeRemoveChange,
  NodeSelectionChange,
} from '../main/ets/types/changes';
import {
  EdgeAddChange, EdgeChange, EdgeChangeType, EdgeRemoveChange, EdgeSelectionChange,
} from '../main/ets/types/changes';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import { applyEdgeChanges, applyNodeChanges } from '../main/ets/utils/store';

interface TestNodeData extends FlowNodeData {
  label: string;
}

/*
 * Golden values from the original @xyflow/react applyNodeChanges/applyEdgeChanges
 * (packages/react/dist/esm) on 2026-08-31.
 */
export default function changesTest() {
  describe('changesTest', () => {
    it('applyNodeChanges_mixed', 0, () => {
      const nodes: FlowNode<TestNodeData>[] = [
        { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' }, selected: false },
        { id: 'b', position: { x: 100, y: 100 }, data: { label: 'b' } },
        { id: 'c', position: { x: 200, y: 200 }, data: { label: 'c' } },
      ];

      const positionChange: NodePositionChange = {
        id: 'a', type: NodeChangeType.Position, position: { x: 10, y: 20 }, dragging: true,
      };
      const selectChange: NodeSelectionChange = {
        id: 'b', type: NodeChangeType.Select, selected: true,
      };
      const removeChange: NodeRemoveChange = {
        id: 'c', type: NodeChangeType.Remove,
      };
      const addChange: NodeAddChange<TestNodeData> = {
        item: { id: 'd', position: { x: 5, y: 5 }, data: { label: 'd' } },
        type: NodeChangeType.Add,
        index: 1,
      };
      const changes: NodeChange<TestNodeData>[] =
        [positionChange, selectChange, removeChange, addChange];

      const result = applyNodeChanges(changes, nodes);

      expect(result.length).assertEqual(3);
      // node a: position + dragging applied, selected untouched
      expect(result[0].id).assertEqual('a');
      expect(result[0].position.x).assertEqual(10);
      expect(result[0].position.y).assertEqual(20);
      expect(result[0].dragging).assertEqual(true);
      expect(result[0].selected).assertEqual(false);
      // node d: added at index 1
      expect(result[1].id).assertEqual('d');
      expect(result[1].position.x).assertEqual(5);
      // node b: selected applied; node c removed
      expect(result[2].id).assertEqual('b');
      expect(result[2].selected).assertEqual(true);
    });

    it('applyEdgeChanges_mixed', 0, () => {
      const edges: FlowEdge<FlowEdgeData>[] = [
        { id: 'e1', source: 'a', target: 'b' },
        { id: 'e2', source: 'b', target: 'c' },
      ];

      const selectChange: EdgeSelectionChange = {
        id: 'e1', type: EdgeChangeType.Select, selected: true,
      };
      const removeChange: EdgeRemoveChange = {
        id: 'e2', type: EdgeChangeType.Remove,
      };
      const addChange: EdgeAddChange<FlowEdgeData> = {
        item: { id: 'e3', source: 'a', target: 'c' },
        type: EdgeChangeType.Add,
      };
      const changes: EdgeChange<FlowEdgeData>[] = [selectChange, removeChange, addChange];

      const result = applyEdgeChanges(changes, edges);

      expect(result.length).assertEqual(2);
      expect(result[0].id).assertEqual('e1');
      expect(result[0].selected).assertEqual(true);
      expect(result[1].id).assertEqual('e3');
      expect(result[1].source).assertEqual('a');
      expect(result[1].target).assertEqual('c');
    });
  });
}
