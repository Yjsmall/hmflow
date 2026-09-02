import { describe, expect, it } from '@ohos/hypium';
import {
  ConnectionMode, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData, FlowStore,
  SelectionMode,
} from 'hm-core';
import {
  FlowController, FlowControllerEvents, FlowControllerOptions,
} from '../main/ets/controllers/FlowController';

interface TestNodeData extends FlowNodeData {
  label: string;
}

function testNodes(): FlowNode<FlowNodeData>[] {
  return [{
    id: 'a', position: { x: 10, y: 20 }, width: 100, height: 40,
    data: { label: 'A' } as TestNodeData,
  }];
}

function testEdges(): FlowEdge<FlowEdgeData>[] {
  return [{ id: 'e', source: 'a', target: 'a' }];
}

export default function flowControllerTest() {
  describe('flowControllerTest', () => {
    it('applies_effective_public_defaults', 0, () => {
      const store = new FlowStore();
      const controller = new FlowController(store);
      controller.syncOptions(new FlowControllerOptions());

      expect(store.connectionRadius).assertEqual(20);
      expect(store.fitViewOnInit).assertTrue();
      expect(store.elevateEdgesOnSelect).assertFalse();
      expect(store.onlyRenderVisibleElements).assertFalse();
      expect(store.connectionMode).assertEqual(ConnectionMode.Strict);
    });

    it('applies_all_mutable_store_options', 0, () => {
      const store = new FlowStore();
      const controller = new FlowController(store);
      const options = new FlowControllerOptions();
      options.minZoom = 0.2;
      options.maxZoom = 4;
      options.fitViewOnInit = false;
      options.selectionMode = SelectionMode.Full;
      options.snapToGrid = true;
      options.snapGrid = { x: 8, y: 12 };
      options.connectionMode = ConnectionMode.Loose;
      options.connectionRadius = 32;
      options.elevateNodesOnSelect = false;
      options.elevateEdgesOnSelect = true;
      options.autoPanOnNodeDrag = false;
      options.autoPanOnSelection = false;
      options.autoPanSpeed = 9;
      options.autoPanDistance = 28;
      options.onlyRenderVisibleElements = true;
      options.connectOnClick = false;
      options.edgesReconnectable = false;
      options.interactive = false;
      options.keyboardAccessible = false;
      controller.syncOptions(options);

      expect(store.minZoom).assertEqual(0.2);
      expect(store.maxZoom).assertEqual(4);
      expect(store.selectionMode).assertEqual(SelectionMode.Full);
      expect(store.snapGrid.x).assertEqual(8);
      expect(store.connectionMode).assertEqual(ConnectionMode.Loose);
      expect(store.elevateNodesOnSelect).assertFalse();
      expect(store.elevateEdgesOnSelect).assertTrue();
      expect(store.autoPanOnNodeDrag).assertFalse();
      expect(store.autoPanOnSelection).assertFalse();
      expect(store.autoPanSpeed).assertEqual(9);
      expect(store.onlyRenderVisibleElements).assertTrue();
      expect(store.connectOnClick).assertFalse();
      expect(store.edgesReconnectable).assertFalse();
      expect(store.interactive).assertFalse();
      expect(store.keyboardAccessible).assertFalse();
    });

    it('rebinds_elements_and_events_when_store_changes', 0, () => {
      const first = new FlowStore();
      const second = new FlowStore();
      const controller = new FlowController(first);
      controller.syncElements(testNodes(), testEdges());
      let calls = 0;
      const events = new FlowControllerEvents();
      events.onNodesChange = () => calls++;
      controller.bindEvents(events);

      first.onNodesChange?.([]);
      controller.setStore(second);

      expect(first.onNodesChange).assertUndefined();
      expect(second.getNodes().length).assertEqual(1);
      expect(second.getEdges().length).assertEqual(1);
      second.onNodesChange?.([]);
      expect(calls).assertEqual(2);
      expect(controller.currentStore === second).assertTrue();
    });

    it('replaces_and_disposes_callback_bridge', 0, () => {
      const store = new FlowStore();
      const controller = new FlowController(store);
      let firstCalls = 0;
      let secondCalls = 0;
      const first = new FlowControllerEvents();
      first.onEdgesChange = () => firstCalls++;
      controller.bindEvents(first);
      store.onEdgesChange?.([]);

      const second = new FlowControllerEvents();
      second.onEdgesChange = () => secondCalls++;
      controller.bindEvents(second);
      store.onEdgesChange?.([]);
      controller.dispose();

      expect(firstCalls).assertEqual(1);
      expect(secondCalls).assertEqual(1);
      expect(store.onEdgesChange).assertUndefined();
    });
  });
}
