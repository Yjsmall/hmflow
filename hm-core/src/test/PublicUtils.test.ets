import { describe, expect, it } from '@ohos/hypium';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { getBezierEdgeCenter } from '../main/ets/utils/edges/bezier';
import { isEdge, isNode } from '../main/ets/utils/elements';
import { getIncomers, getOutgoers } from '../main/ets/utils/graph';

interface PublicNodeData extends FlowNodeData {
  label: string;
}

function nodes(): FlowNode<FlowNodeData>[] {
  return [
    { id: 'a', position: { x: 0, y: 0 }, data: { label: 'A' } as PublicNodeData },
    { id: 'b', position: { x: 0, y: 0 }, data: { label: 'B' } as PublicNodeData },
    { id: 'c', position: { x: 0, y: 0 }, data: { label: 'C' } as PublicNodeData },
  ];
}

function edges(): FlowEdge<FlowEdgeData>[] {
  return [
    { id: 'ab', source: 'a', target: 'b' },
    { id: 'ac', source: 'a', target: 'c' },
    { id: 'ac-duplicate', source: 'a', target: 'c' },
    { id: 'ca', source: 'c', target: 'a' },
  ];
}

export default function publicUtilsTest() {
  describe('publicUtilsTest', () => {
    it('returns_connected_node_objects_in_node_order', 0, () => {
      const allNodes = nodes();
      const allEdges = edges();
      const outgoers = getOutgoers(allNodes[0], allNodes, allEdges);
      const incomers = getIncomers(allNodes[0], allNodes, allEdges);

      expect(outgoers.length).assertEqual(2);
      expect(outgoers[0].id).assertEqual('b');
      expect(outgoers[1].id).assertEqual('c');
      expect(incomers.length).assertEqual(1);
      expect(incomers[0].id).assertEqual('c');
    });

    it('returns_empty_connections_for_an_unlinked_node', 0, () => {
      const allNodes = nodes();
      expect(getOutgoers(allNodes[1], allNodes, []).length).assertEqual(0);
      expect(getIncomers(allNodes[1], allNodes, []).length).assertEqual(0);
    });

    it('distinguishes_public_node_and_edge_shapes', 0, () => {
      const node = nodes()[0];
      const edge = edges()[0];
      expect(isNode(node)).assertTrue();
      expect(isNode(edge)).assertFalse();
      expect(isEdge(edge)).assertTrue();
      expect(isEdge(node)).assertFalse();
      expect(isNode(undefined)).assertFalse();
      expect(isEdge(undefined)).assertFalse();
    });

    it('exposes_bezier_center_geometry', 0, () => {
      const center = getBezierEdgeCenter({
        sourceX: 0, sourceY: 0, targetX: 200, targetY: 100,
        sourceControlX: 100, sourceControlY: 0,
        targetControlX: 100, targetControlY: 100,
      });
      expect(center.labelX).assertClose(100, 1e-9);
      expect(center.labelY).assertClose(50, 1e-9);
      expect(center.offsetX).assertClose(100, 1e-9);
      expect(center.offsetY).assertClose(50, 1e-9);
    });
  });
}
