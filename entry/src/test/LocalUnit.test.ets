import { describe, expect, it } from '@ohos/hypium';
import {
  DefaultEdgeOptions, FlowNode, FlowNodeData, FlowStore, HandleType,
} from 'hm-core';
import {
  ControlsOrientation, FlowController, FlowControllerOptions,
} from 'hm-flow';

interface ConsumerNodeData extends FlowNodeData {
  label: string;
}

export default function localUnitTest() {
  describe('publicHarContractTest', () => {
    it('consumer_can_configure_store_through_public_exports', 0, () => {
      const store = new FlowStore();
      const controller = new FlowController(store);
      const options = new FlowControllerOptions();
      options.connectionRadius = 28;
      const edgeDefaults: DefaultEdgeOptions = {
        reconnectable: HandleType.Target,
        interactionWidth: 30,
      };
      options.defaultEdgeOptions = edgeDefaults;
      options.nodesDraggable = false;
      controller.syncOptions(options);

      const nodes: FlowNode<FlowNodeData>[] = [{
        id: 'consumer-node',
        position: { x: 10, y: 20 },
        width: 120,
        height: 40,
        data: { label: 'Consumer' } as ConsumerNodeData,
      }];
      controller.syncElements(nodes, []);

      expect(store.connectionRadius).assertEqual(28);
      expect(store.defaultEdgeOptions?.interactionWidth).assertEqual(30);
      expect(store.nodesDraggable).assertFalse();
      expect(ControlsOrientation.Horizontal).assertEqual('horizontal');
      expect(store.getNodes().length).assertEqual(1);
      expect(store.getNode('consumer-node')?.position.x).assertEqual(10);
    });
  });
}
