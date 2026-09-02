import { describe, expect, it } from '@ohos/hypium';
import {
  FlowEdge, FlowEdgeData, FlowNode, FlowNodeData, FlowStore, matchesFlowKeyCode,
} from 'hm-core';
import {
  KeyboardController, KeyboardControllerOptions,
} from '../main/ets/controllers/KeyboardController';

interface KeyboardNodeData extends FlowNodeData {
  label: string;
}

function keyboardStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    {
      id: 'a', position: { x: 0, y: 0 }, width: 100, height: 40,
      selected: true, data: { label: 'A' } as KeyboardNodeData,
    },
    {
      id: 'b', position: { x: 150, y: 0 }, width: 100, height: 40,
      data: { label: 'B' } as KeyboardNodeData,
    },
  ];
  const edges: FlowEdge<FlowEdgeData>[] = [{ id: 'e', source: 'a', target: 'b' }];
  store.setNodes(nodes);
  store.setEdges(edges);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('b', 100, 40);
  return store;
}

export default function keyboardControllerTest() {
  describe('keyboardControllerTest', () => {
    it('matches_semantic_and_harmony_key_codes', 0, () => {
      expect(matchesFlowKeyCode('Backspace', 0, 'Backspace')).assertTrue();
      expect(matchesFlowKeyCode([2055, 2071], 2071, '')).assertTrue();
      expect(matchesFlowKeyCode(undefined, 2055, 'Backspace')).assertFalse();
    });

    it('uses_configured_delete_key', 0, () => {
      const store = keyboardStore();
      const controller = new KeyboardController(store);
      const options = new KeyboardControllerOptions();
      options.deleteKeyCode = 'x';
      controller.setOptions(options);

      expect(controller.handleKey(2071, 'Delete', true)).assertFalse();
      expect(store.getNode('a') !== undefined).assertTrue();
      expect(controller.handleKey(2000, 'x', true)).assertTrue();
      expect(store.getNode('a')).assertUndefined();
    });

    it('moves_with_current_harmony_key_codes_and_honors_input_focus', 0, () => {
      const store = keyboardStore();
      const controller = new KeyboardController(store);
      const options = new KeyboardControllerOptions();
      options.moveStep = 8;
      controller.setOptions(options);

      expect(controller.handleKey(2015, '', true)).assertTrue();
      expect(store.getNode('a')?.position.x).assertEqual(8);
      store.keyboardInputActive = true;
      expect(controller.handleKey(2013, '', true)).assertFalse();
      expect(controller.handleKey(2055, '', true)).assertFalse();
      expect(store.getNode('a')?.position.y).assertEqual(0);
      expect(store.getNode('a') !== undefined).assertTrue();
    });

    it('applies_fast_move_multiplier_when_requested', 0, () => {
      const store = keyboardStore();
      const controller = new KeyboardController(store);
      const options = new KeyboardControllerOptions();
      options.moveStep = 5;
      options.fastMoveMultiplier = 3;
      controller.setOptions(options);

      expect(controller.handleKey(2015, '', true, true)).assertTrue();
      expect(store.getNode('a')?.position.x).assertEqual(15);
    });

    it('tracks_modifier_down_up_and_drives_additive_selection', 0, () => {
      const store = keyboardStore();
      const controller = new KeyboardController(store);
      controller.setOptions(new KeyboardControllerOptions());

      expect(controller.handleKey(2072, '', true)).assertFalse();
      expect(store.multiSelectionActive).assertTrue();
      store.selectNode('b');
      expect(store.getSelection().nodes.length).assertEqual(2);
      store.selectNode('a');
      expect(store.getSelection().nodes.length).assertEqual(1);
      expect(store.getNode('b')?.selected).assertTrue();

      controller.handleKey(2072, '', false);
      expect(store.multiSelectionActive).assertFalse();
      store.selectEdge('e');
      expect(store.getSelection().nodes.length).assertEqual(0);
      expect(store.getSelection().edges.length).assertEqual(1);
      controller.dispose();
      expect(store.multiSelectionActive).assertFalse();
    });
  });
}
