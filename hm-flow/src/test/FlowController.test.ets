import { describe, expect, it } from '@ohos/hypium';
import {
  ConnectionLineType, ConnectionMode, FlowEdge, FlowEdgeData, FlowNode, FlowNodeData,
  FlowStore, MarkerType, SelectionMode,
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
      expect(store.translateExtent.minX).assertEqual(Number.NEGATIVE_INFINITY);
      expect(store.autoPanOnConnect).assertTrue();
      expect(store.nodeDragThreshold).assertEqual(1);
      expect(store.nodeOrigin.x).assertEqual(0);
      expect(store.reconnectRadius).assertEqual(10);
      expect(store.nodesDraggable).assertTrue();
      expect(store.nodesConnectable).assertTrue();
      expect(store.elementsSelectable).assertTrue();
      expect(store.panOnDrag).assertTrue();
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
      options.nodeExtent = { minX: 0, minY: 0, maxX: 400, maxY: 250 };
      options.connectionMode = ConnectionMode.Loose;
      options.connectionRadius = 32;
      options.reconnectRadius = 16;
      options.defaultEdgeOptions = {
        type: 'straight', interactionWidth: 28, animated: true,
        markerEnd: MarkerType.ArrowClosed,
      };
      options.nodeOrigin = { x: 0.5, y: 0.5 };
      options.elevateNodesOnSelect = false;
      options.elevateEdgesOnSelect = true;
      options.autoPanOnNodeDrag = false;
      options.autoPanOnConnect = false;
      options.autoPanOnSelection = false;
      options.autoPanSpeed = 9;
      options.autoPanDistance = 28;
      options.onlyRenderVisibleElements = true;
      options.connectOnClick = false;
      options.selectNodesOnDrag = false;
      options.nodeDragThreshold = 6;
      options.connectionDragThreshold = 4;
      options.connectionLineType = ConnectionLineType.Straight;
      options.edgesReconnectable = false;
      options.interactive = false;
      options.keyboardAccessible = false;
      options.keyboardInputActive = true;
      options.nodesDraggable = false;
      options.nodesConnectable = false;
      options.elementsSelectable = false;
      options.panOnDrag = false;
      options.translateExtent = { minX: 0, minY: 0, maxX: 500, maxY: 300 };
      options.defaultViewport = { x: -20, y: -30, zoom: 1.5 };
      controller.syncOptions(options);

      expect(store.minZoom).assertEqual(0.2);
      expect(store.maxZoom).assertEqual(4);
      expect(store.selectionMode).assertEqual(SelectionMode.Full);
      expect(store.snapGrid.x).assertEqual(8);
      expect(store.nodeExtent?.maxY).assertEqual(250);
      expect(store.connectionMode).assertEqual(ConnectionMode.Loose);
      expect(store.elevateNodesOnSelect).assertFalse();
      expect(store.elevateEdgesOnSelect).assertTrue();
      expect(store.autoPanOnNodeDrag).assertFalse();
      expect(store.autoPanOnConnect).assertFalse();
      expect(store.autoPanOnSelection).assertFalse();
      expect(store.autoPanSpeed).assertEqual(9);
      expect(store.onlyRenderVisibleElements).assertTrue();
      expect(store.connectOnClick).assertFalse();
      expect(store.selectNodesOnDrag).assertFalse();
      expect(store.nodeDragThreshold).assertEqual(6);
      expect(store.connectionDragThreshold).assertEqual(4);
      expect(store.connectionLineType).assertEqual(ConnectionLineType.Straight);
      expect(store.edgesReconnectable).assertFalse();
      expect(store.interactive).assertFalse();
      expect(store.keyboardAccessible).assertFalse();
      expect(store.keyboardInputActive).assertTrue();
      expect(store.reconnectRadius).assertEqual(16);
      expect(store.defaultEdgeOptions?.type).assertEqual('straight');
      expect(store.nodeOrigin.x).assertEqual(0.5);
      expect(store.nodesDraggable).assertFalse();
      expect(store.nodesConnectable).assertFalse();
      expect(store.elementsSelectable).assertFalse();
      expect(store.panOnDrag).assertFalse();
      expect(store.translateExtent.maxX).assertEqual(500);
      expect(store.nodeOrigin.x).assertEqual(0.5);
      expect(store.defaultEdgeOptions?.animated).assertTrue();
    });

    it('initializes_default_viewport_once_and_syncs_controlled_viewport', 0, () => {
      const store = new FlowStore();
      const controller = new FlowController(store);
      const options = new FlowControllerOptions();
      options.fitViewOnInit = false;
      options.defaultViewport = { x: 15, y: 25, zoom: 1.25 };
      controller.syncOptions(options);
      expect(store.getViewport().x).assertEqual(15);
      expect(store.getViewport().zoom).assertEqual(1.25);

      store.panBy({ x: 10, y: 0 });
      controller.syncOptions(options);
      expect(store.getViewport().x).assertEqual(25);

      options.viewport = { x: -40, y: -30, zoom: 1.5 };
      controller.syncOptions(options);
      expect(store.getViewport().x).assertEqual(-40);
      expect(store.getViewport().y).assertEqual(-30);
      expect(store.getViewport().zoom).assertEqual(1.5);
    });

    it('rebinds_elements_and_events_when_store_changes', 0, () => {
      const first = new FlowStore();
      const second = new FlowStore();
      const controller = new FlowController(first);
      controller.syncElements(testNodes(), testEdges());
      let calls = 0;
      const events = new FlowControllerEvents();
      events.onNodesChange = () => calls++;
      events.onViewportChange = () => calls++;
      controller.bindEvents(events);

      first.onNodesChange?.([]);
      first.onViewportChange?.({ x: 0, y: 0, zoom: 1 });
      controller.setStore(second);

      expect(first.onNodesChange).assertUndefined();
      expect(second.getNodes().length).assertEqual(1);
      expect(second.getEdges().length).assertEqual(1);
      second.onNodesChange?.([]);
      second.onViewportChange?.({ x: 0, y: 0, zoom: 1 });
      expect(calls).assertEqual(4);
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
