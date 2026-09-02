import { describe, expect, it } from '@ohos/hypium';
import {
  NodeInteractionBounds, NodeInteractionRegistry, NodeInteractionRole,
} from '../main/ets/store/NodeInteractionRegistry';
import { FlowStore } from '../main/ets/store/FlowStore';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';

function bounds(
  regionId: string,
  role: NodeInteractionRole,
  x: number = 10,
  y: number = 20,
  blockWheel: boolean = true,
): NodeInteractionBounds {
  return {
    nodeId: 'node', regionId, role, x, y, width: 100, height: 40, blockWheel,
  };
}

export default function nodeInteractionRegistryTest() {
  describe('nodeInteractionRegistryTest', () => {
    it('protected_region_blocks_node_drag_and_tap', 0, () => {
      const registry = new NodeInteractionRegistry();
      registry.upsert(bounds('input', NodeInteractionRole.Protected));

      expect(registry.allowsNodeDrag('node', 30, 30)).assertFalse();
      expect(registry.blocksNodeTap('node', 30, 30)).assertTrue();
      expect(registry.allowsNodeDrag('node', 200, 30)).assertTrue();
    });

    it('drag_handle_makes_node_drag_handle_only', 0, () => {
      const registry = new NodeInteractionRegistry();
      registry.upsert(bounds('header', NodeInteractionRole.DragHandle));

      expect(registry.allowsNodeDrag('node', 30, 30)).assertTrue();
      expect(registry.allowsNodeDrag('node', 200, 30)).assertFalse();
      expect(registry.blocksNodeTap('node', 30, 30)).assertFalse();
    });

    it('protected_region_wins_over_overlapping_drag_handle', 0, () => {
      const registry = new NodeInteractionRegistry();
      registry.upsert(bounds('header', NodeInteractionRole.DragHandle));
      registry.upsert(bounds('button', NodeInteractionRole.Protected, 20, 25));

      expect(registry.allowsNodeDrag('node', 30, 30)).assertFalse();
      expect(registry.blocksViewportAxis(30, 30)).assertTrue();
      registry.remove('node', 'button');
      expect(registry.allowsNodeDrag('node', 30, 30)).assertTrue();
    });

    it('store_removes_interaction_regions_with_node', 0, () => {
      const store = new FlowStore();
      const nodes: FlowNode<FlowNodeData>[] = [{
        id: 'node', position: { x: 0, y: 0 }, data: {},
      }];
      store.setNodes(nodes);
      store.registerNodeInteraction(bounds('input', NodeInteractionRole.Protected));
      expect(store.nodeInteractionRegistry.size).assertEqual(1);

      store.setNodes([]);
      expect(store.nodeInteractionRegistry.size).assertEqual(0);
    });
  });
}
