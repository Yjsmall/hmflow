import { describe, it, expect } from '@ohos/hypium';
import { FlowStore } from '../main/ets/store/FlowStore';
import {
  FlowNode, FlowNodeData, InternalNode, NodeExtentType,
} from '../main/ets/types/node';
import { Position } from '../main/ets/types/general';
import { HandleType } from '../main/ets/types/handle';
import { getInternalNodesBounds } from '../main/ets/utils/graph';

interface SubflowNodeData extends FlowNodeData {
  label: string;
}

function data(label: string): SubflowNodeData {
  return { label };
}

function nestedStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    {
      id: 'grandchild',
      parentId: 'child',
      position: { x: 5, y: 7 },
      width: 20,
      height: 10,
      data: data('grandchild'),
    },
    {
      id: 'child',
      parentId: 'parent',
      position: { x: 20, y: 30 },
      width: 50,
      height: 40,
      data: data('child'),
    },
    {
      id: 'parent',
      position: { x: 100, y: 50 },
      width: 100,
      height: 60,
      data: data('parent'),
    },
  ];
  store.setNodes(nodes);
  return store;
}

export default function subflowTest() {
  describe('subflowTest', () => {
    it('resolves_parent_chain_independent_of_array_order', 0, () => {
      const store = nestedStore();
      const parent = store.nodeLookup.get('parent');
      const child = store.nodeLookup.get('child');
      const grandchild = store.nodeLookup.get('grandchild');

      expect(parent?.positionAbsolute.x).assertEqual(100);
      expect(parent?.positionAbsolute.y).assertEqual(50);
      expect(child?.positionAbsolute.x).assertEqual(120);
      expect(child?.positionAbsolute.y).assertEqual(80);
      expect(grandchild?.positionAbsolute.x).assertEqual(125);
      expect(grandchild?.positionAbsolute.y).assertEqual(87);
    });

    it('moves_child_in_parent_relative_coordinates', 0, () => {
      const store = nestedStore();
      store.updateNodePosition('child', { x: 45, y: 55 });

      const child = store.nodeLookup.get('child');
      const grandchild = store.nodeLookup.get('grandchild');
      expect(child?.position.x).assertEqual(45);
      expect(child?.position.y).assertEqual(55);
      expect(child?.positionAbsolute.x).assertEqual(145);
      expect(child?.positionAbsolute.y).assertEqual(105);
      expect(grandchild?.positionAbsolute.x).assertEqual(150);
      expect(grandchild?.positionAbsolute.y).assertEqual(112);
    });

    it('moving_selected_parent_carries_children_once', 0, () => {
      const store = nestedStore();
      const parent = store.nodeLookup.get('parent');
      const child = store.nodeLookup.get('child');
      if (parent !== undefined && child !== undefined) {
        parent.selected = true;
        child.selected = true;
      }

      const starts = store.snapshotSelectedPositions();
      expect(starts.size).assertEqual(1);
      expect(starts.has('parent')).assertTrue();
      store.moveNodesBy(starts, { x: 10, y: 15 });

      expect(store.nodeLookup.get('parent')?.positionAbsolute.x).assertEqual(110);
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(20);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(130);
      expect(store.nodeLookup.get('grandchild')?.positionAbsolute.y).assertEqual(102);
    });

    it('keeps_descendants_above_elevated_parent', 0, () => {
      const store = nestedStore();
      store.toggleNodeSelected('parent');

      const parentZ = store.nodeLookup.get('parent')?.z ?? 0;
      const childZ = store.nodeLookup.get('child')?.z ?? 0;
      const grandchildZ = store.nodeLookup.get('grandchild')?.z ?? 0;
      expect(parentZ).assertEqual(1000);
      expect(childZ > parentZ).assertTrue();
      expect(grandchildZ > childZ).assertTrue();
    });

    it('uses_absolute_child_position_for_edges', 0, () => {
      const store = nestedStore();
      store.addNodeItems([{
        id: 'target',
        position: { x: 300, y: 100 },
        width: 80,
        height: 40,
        data: data('target'),
      }]);
      store.registerHandle({
        nodeId: 'child', handleId: undefined,
        type: HandleType.Source, position: Position.Right,
        x: 49, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.registerHandle({
        nodeId: 'target', handleId: undefined,
        type: HandleType.Target, position: Position.Left,
        x: 0, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.setEdges([{
        id: 'nested-edge',
        source: 'child',
        target: 'target',
      }]);

      const edge = store.edgePaths[0];
      expect(edge.sourceX).assertEqual(177);
      expect(edge.sourceY).assertEqual(102);
      expect(edge.targetX).assertEqual(300);
      expect(edge.targetY).assertEqual(122);
    });

    it('elevates_edges_connected_to_nested_nodes', 0, () => {
      const store = nestedStore();
      store.addNodeItems([{
        id: 'target',
        position: { x: 300, y: 100 },
        width: 80,
        height: 40,
        data: data('target'),
      }]);
      store.registerHandle({
        nodeId: 'child', handleId: undefined,
        type: HandleType.Source, position: Position.Right,
        x: 49, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.registerHandle({
        nodeId: 'target', handleId: undefined,
        type: HandleType.Target, position: Position.Left,
        x: 0, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.setEdges([{ id: 'nested-edge', source: 'child', target: 'target' }]);

      const childZ = store.nodeLookup.get('child')?.z ?? 0;
      expect(childZ > 0).assertTrue();
      expect(store.edgePaths[0].zIndex).assertEqual(childZ);
    });

    it('filters_edges_with_hidden_endpoints_without_cascading_parent_hidden', 0, () => {
      const store = nestedStore();
      store.addNodeItems([{
        id: 'target',
        position: { x: 300, y: 100 },
        width: 80,
        height: 40,
        data: data('target'),
      }]);
      store.registerHandle({
        nodeId: 'child', handleId: undefined,
        type: HandleType.Source, position: Position.Right,
        x: 49, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.registerHandle({
        nodeId: 'target', handleId: undefined,
        type: HandleType.Target, position: Position.Left,
        x: 0, y: 18, width: 8, height: 8,
        isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
      });
      store.setEdges([{ id: 'nested-edge', source: 'child', target: 'target' }]);

      store.updateNode('parent', { hidden: true });
      expect(store.nodeLookup.get('child')?.hidden).assertFalse();
      expect(store.visibleNodes.some((node: InternalNode) => node.id === 'child')).assertTrue();
      expect(store.edgePaths.length).assertEqual(1);

      store.updateNode('child', { hidden: true });
      expect(store.edgePaths.length).assertEqual(0);
    });

    it('uses_absolute_positions_for_flow_bounds', 0, () => {
      const store = nestedStore();
      store.updateNodePosition('child', { x: 200, y: 100 });
      const bounds = getInternalNodesBounds(store.nodeLookup);

      // Parent is 100..200 x 50..110; child is 300..350 x 150..190.
      // fitView and MiniMap both consume these absolute node rectangles.
      expect(bounds.x).assertEqual(100);
      expect(bounds.y).assertEqual(50);
      expect(bounds.width).assertEqual(250);
      expect(bounds.height).assertEqual(140);
    });

    it('applies_node_origin_before_parent_offset', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent',
          position: { x: 100, y: 100 },
          width: 100,
          height: 60,
          origin: { x: 0.5, y: 0.5 },
          data: data('parent'),
        },
        {
          id: 'child',
          parentId: 'parent',
          position: { x: 30, y: 20 },
          width: 20,
          height: 10,
          origin: { x: 0.5, y: 0.5 },
          data: data('child'),
        },
      ]);

      expect(store.nodeLookup.get('parent')?.positionAbsolute.x).assertEqual(50);
      expect(store.nodeLookup.get('parent')?.positionAbsolute.y).assertEqual(70);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(70);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(85);
    });

    it('applies_and_refreshes_flow_level_node_origin', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent', position: { x: 100, y: 100 }, width: 100, height: 60,
          data: data('parent'),
        },
        {
          id: 'child', parentId: 'parent', position: { x: 30, y: 20 },
          width: 20, height: 10, data: data('child'),
        },
        {
          id: 'explicit', position: { x: 100, y: 100 }, width: 20, height: 10,
          origin: { x: 0, y: 0 }, data: data('explicit'),
        },
      ]);

      store.setNodeOrigin({ x: 0.5, y: 0.5 });
      expect(store.nodeLookup.get('parent')?.positionAbsolute.x).assertEqual(50);
      expect(store.nodeLookup.get('parent')?.positionAbsolute.y).assertEqual(70);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(70);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(85);
      expect(store.nodeLookup.get('explicit')?.positionAbsolute.x).assertEqual(100);

      store.updateNodePosition('child', { x: 40, y: 30 });
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(40);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(80);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(95);
    });

    it('reapplies_node_extent_to_existing_origin_adjusted_nodes', 0, () => {
      const store = new FlowStore();
      store.setNodeOrigin({ x: 0.5, y: 0.5 });
      store.setNodes([{
        id: 'node', position: { x: 100, y: 100 }, width: 20, height: 10,
        data: data('node'),
      }]);
      expect(store.nodeLookup.get('node')?.positionAbsolute.x).assertEqual(90);

      store.setNodeExtent({ minX: 0, minY: 0, maxX: 50, maxY: 50 });
      expect(store.nodeLookup.get('node')?.positionAbsolute.x).assertEqual(30);
      expect(store.nodeLookup.get('node')?.positionAbsolute.y).assertEqual(40);

      store.setNodeExtent(undefined);
      expect(store.nodeLookup.get('node')?.positionAbsolute.x).assertEqual(90);
      expect(store.nodeLookup.get('node')?.positionAbsolute.y).assertEqual(95);
    });

    it('clamps_child_to_parent_extent', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent',
          position: { x: 100, y: 50 },
          width: 100,
          height: 60,
          data: data('parent'),
        },
        {
          id: 'child',
          parentId: 'parent',
          position: { x: 20, y: 20 },
          width: 20,
          height: 10,
          extentType: NodeExtentType.Parent,
          data: data('child'),
        },
      ]);

      store.updateNodePosition('child', { x: -30, y: -40 });
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(0);
      expect(store.nodeLookup.get('child')?.position.y).assertEqual(0);

      store.updateNodePosition('child', { x: 200, y: 100 });
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(80);
      expect(store.nodeLookup.get('child')?.position.y).assertEqual(50);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(180);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(100);
    });

    it('expand_parent_grows_right_and_bottom', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent',
          position: { x: 100, y: 50 },
          width: 100,
          height: 60,
          data: data('parent'),
        },
        {
          id: 'child',
          parentId: 'parent',
          position: { x: 20, y: 20 },
          width: 20,
          height: 10,
          extentType: NodeExtentType.Parent,
          expandParent: true,
          data: data('child'),
        },
      ]);

      store.updateNodePosition('child', { x: 90, y: 55 });

      expect(store.nodeLookup.get('parent')?.dimensionWidth).assertEqual(110);
      expect(store.nodeLookup.get('parent')?.dimensionHeight).assertEqual(65);
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(90);
      expect(store.nodeLookup.get('child')?.position.y).assertEqual(55);
    });

    it('expand_parent_left_top_preserves_siblings', 0, () => {
      const store = new FlowStore();
      store.setNodes([
        {
          id: 'parent',
          position: { x: 100, y: 50 },
          width: 100,
          height: 60,
          data: data('parent'),
        },
        {
          id: 'moving',
          parentId: 'parent',
          position: { x: 20, y: 20 },
          width: 20,
          height: 10,
          extentType: NodeExtentType.Parent,
          expandParent: true,
          data: data('moving'),
        },
        {
          id: 'sibling',
          parentId: 'parent',
          position: { x: 50, y: 20 },
          width: 20,
          height: 10,
          data: data('sibling'),
        },
      ]);
      const siblingBeforeX = store.nodeLookup.get('sibling')?.positionAbsolute.x;
      const siblingBeforeY = store.nodeLookup.get('sibling')?.positionAbsolute.y;

      store.updateNodePosition('moving', { x: -10, y: -5 });

      expect(store.nodeLookup.get('parent')?.position.x).assertEqual(90);
      expect(store.nodeLookup.get('parent')?.position.y).assertEqual(45);
      expect(store.nodeLookup.get('parent')?.dimensionWidth).assertEqual(110);
      expect(store.nodeLookup.get('parent')?.dimensionHeight).assertEqual(65);
      expect(store.nodeLookup.get('moving')?.position.x).assertEqual(0);
      expect(store.nodeLookup.get('moving')?.position.y).assertEqual(0);
      expect(store.nodeLookup.get('sibling')?.positionAbsolute.x).assertEqual(siblingBeforeX);
      expect(store.nodeLookup.get('sibling')?.positionAbsolute.y).assertEqual(siblingBeforeY);
    });

    it('expand_parent_does_not_mutate_controlled_nodes', 0, () => {
      const store = new FlowStore();
      const parent: FlowNode<FlowNodeData> = {
        id: 'parent',
        position: { x: 100, y: 50 },
        width: 100,
        height: 60,
        data: data('parent'),
      };
      const child: FlowNode<FlowNodeData> = {
        id: 'child',
        parentId: 'parent',
        position: { x: 20, y: 20 },
        width: 20,
        height: 10,
        expandParent: true,
        data: data('child'),
      };
      store.setNodes([parent, child]);

      store.updateNodePosition('child', { x: -10, y: -5 });

      expect(parent.position.x).assertEqual(100);
      expect(parent.position.y).assertEqual(50);
      expect(parent.width).assertEqual(100);
      expect(parent.height).assertEqual(60);
      expect(parent.measured).assertUndefined();
      expect(child.position.x).assertEqual(20);
      expect(child.position.y).assertEqual(20);
      expect(store.getNode('parent')?.position.x).assertEqual(90);
      expect(store.getNode('child')?.position.x).assertEqual(0);
    });
  });
}
