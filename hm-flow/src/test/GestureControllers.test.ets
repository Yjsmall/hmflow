import { describe, expect, it } from '@ohos/hypium';
import {
  FlowNode, FlowNodeData, FlowStore, NodeChange, NodeChangeType,
  HandleType, NodePositionChange, PanOnScrollMode, Position, SelectionMode,
} from 'hm-core';
import { AutoPanController } from '../main/ets/controllers/AutoPanController';
import { CanvasGestureController } from '../main/ets/controllers/CanvasGestureController';
import { ConnectionDragController } from '../main/ets/controllers/ConnectionDragController';
import { FrameScheduler } from '../main/ets/controllers/FrameScheduler';
import { NodeDragController } from '../main/ets/controllers/NodeDragController';
import {
  ViewportAxisInput, ViewportInputController, ViewportInputOptions,
} from '../main/ets/controllers/ViewportInputController';

interface TestNodeData extends FlowNodeData {
  label: string;
}

class TestFrameScheduler implements FrameScheduler {
  private nextId: number = 0;
  private tasks: Map<number, () => void> = new Map<number, () => void>();
  stopped: number = 0;

  start(callback: () => void, _intervalMs: number): number {
    const id = this.nextId;
    this.nextId++;
    this.tasks.set(id, callback);
    return id;
  }

  stop(taskId: number): void {
    if (this.tasks.delete(taskId)) {
      this.stopped++;
    }
  }

  runFrames(): void {
    this.tasks.forEach((callback: () => void) => callback());
  }

  get size(): number {
    return this.tasks.size;
  }
}

function makeStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    {
      id: 'a', position: { x: 10, y: 20 }, width: 100, height: 40,
      selected: true, data: { label: 'A' } as TestNodeData,
    },
    {
      id: 'b', position: { x: 180, y: 80 }, width: 100, height: 40,
      selected: true, data: { label: 'B' } as TestNodeData,
    },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('b', 100, 40);
  store.updateDimensions(300, 200);
  return store;
}

export default function gestureControllersTest() {
  describe('gestureControllersTest', () => {
    it('auto_pan_owns_one_viewport_lifecycle', 0, () => {
      const store = makeStore();
      const scheduler = new TestFrameScheduler();
      const controller = new AutoPanController(store, scheduler);
      let starts = 0;
      let moves = 0;
      let ends = 0;
      store.onMoveStart = () => starts++;
      store.onMove = () => moves++;
      store.onMoveEnd = () => ends++;

      controller.start({ x: 300, y: 200 }, true);
      scheduler.runFrames();
      scheduler.runFrames();
      controller.stop();

      expect(store.viewport.x).assertEqual(-30);
      expect(store.viewport.y).assertEqual(-30);
      expect(starts).assertEqual(1);
      expect(moves).assertEqual(2);
      expect(ends).assertEqual(1);
      expect(scheduler.size).assertEqual(0);
    });

    it('canvas_controller_cleans_up_after_mid_gesture_disable', 0, () => {
      const store = makeStore();
      const scheduler = new TestFrameScheduler();
      const controller = new CanvasGestureController(store, scheduler);
      let ends = 0;
      store.onMoveEnd = () => ends++;

      expect(controller.startPan({ x: 100, y: 100 }, false)).assertTrue();
      controller.updatePan({ x: 25, y: -10 }, { x: 125, y: 90 });
      store.interactive = false;
      controller.endPan(SelectionMode.Partial);

      expect(store.viewport.x).assertEqual(25);
      expect(store.viewport.y).assertEqual(-10);
      expect(ends).assertEqual(1);
      expect(controller.startPinch()).assertFalse();
    });

    it('canvas_controller_respects_pan_on_drag_false', 0, () => {
      const store = makeStore();
      store.panOnDrag = false;
      const controller = new CanvasGestureController(store, new TestFrameScheduler());

      expect(controller.startPan({ x: 100, y: 100 }, false)).assertFalse();
      expect(controller.updatePan({ x: 20, y: 10 }, { x: 120, y: 110 })).assertFalse();
      expect(store.viewport.x).assertEqual(0);
    });

    it('auto_pan_reports_actual_movement_at_translate_extent', 0, () => {
      const store = makeStore();
      store.translateExtent = { minX: 0, minY: 0, maxX: 310, maxY: 200 };
      const scheduler = new TestFrameScheduler();
      const controller = new AutoPanController(store, scheduler);
      let appliedX = 0;

      controller.start({ x: 300, y: 100 }, true, (movement) => appliedX = movement.x);
      scheduler.runFrames();
      expect(store.viewport.x).assertEqual(-10);
      expect(appliedX).assertEqual(-10);
      scheduler.runFrames();
      expect(appliedX).assertEqual(-10);
      controller.stop();
    });

    it('canvas_controller_handles_reverse_selection_and_cancel', 0, () => {
      const store = makeStore();
      store.autoPanOnSelection = false;
      const controller = new CanvasGestureController(store, new TestFrameScheduler());

      controller.startPan({ x: 150, y: 100 }, true);
      controller.updatePan({ x: 0, y: 0 }, { x: 0, y: 0 });
      expect(store.userSelectionRect?.x).assertEqual(0);
      expect(store.userSelectionRect?.width).assertEqual(150);
      controller.cancelPan();
      expect(store.userSelectionRect).assertUndefined();
      expect(store.getSelection().nodes.length).assertEqual(1);
      expect(store.getSelection().nodes[0].id).assertEqual('a');
    });

    it('canvas_selection_recomputes_during_auto_pan', 0, () => {
      const store = makeStore();
      store.setSelection(new Set<string>());
      const scheduler = new TestFrameScheduler();
      const controller = new CanvasGestureController(store, scheduler);

      controller.startPan({ x: 0, y: 0 }, true);
      controller.updatePan({ x: 0, y: 0 }, { x: 295, y: 195 });
      const widthBeforePan = store.userSelectionRect?.width ?? 0;
      scheduler.runFrames();

      expect(store.viewport.x < 0).assertTrue();
      expect((store.userSelectionRect?.width ?? 0) > widthBeforePan).assertTrue();
      controller.endPan(SelectionMode.Partial);
    });

    it('canvas_controller_preserves_selection_when_drag_never_moves', 0, () => {
      const store = makeStore();
      const controller = new CanvasGestureController(store, new TestFrameScheduler());

      controller.startPan({ x: 150, y: 100 }, true);
      controller.cancelPan();

      expect(store.userSelectionRect).assertUndefined();
      expect(store.getSelection().nodes.length).assertEqual(2);
    });

    it('viewport_axis_pans_trackpad_in_one_lifecycle', 0, () => {
      const store = makeStore();
      const controller = new ViewportInputController(store);
      const options = new ViewportInputOptions();
      options.panOnScrollSpeed = 0.5;
      controller.setOptions(options);
      let starts = 0;
      let moves = 0;
      let ends = 0;
      store.onMoveStart = () => starts++;
      store.onMove = () => moves++;
      store.onMoveEnd = () => ends++;

      controller.begin();
      const first = new ViewportAxisInput();
      first.horizontal = 10;
      first.vertical = -20;
      expect(controller.update(first)).assertTrue();
      const second = new ViewportAxisInput();
      second.vertical = 6;
      expect(controller.update(second)).assertTrue();
      controller.end();

      expect(store.viewport.x).assertClose(-5, 1e-9);
      expect(store.viewport.y).assertClose(7, 1e-9);
      expect(starts).assertEqual(1);
      expect(moves).assertEqual(2);
      expect(ends).assertEqual(1);
    });

    it('viewport_axis_honors_pan_mode_and_shift_mapping', 0, () => {
      const store = makeStore();
      const controller = new ViewportInputController(store);
      const options = new ViewportInputOptions();
      options.panOnScrollMode = PanOnScrollMode.Horizontal;
      options.panOnScrollSpeed = 1;
      controller.setOptions(options);

      controller.begin();
      const input = new ViewportAxisInput();
      input.vertical = 12;
      input.shiftKey = true;
      expect(controller.update(input)).assertTrue();
      controller.end();

      expect(store.viewport.x).assertEqual(-12);
      expect(store.viewport.y).assertEqual(0);
    });

    it('viewport_axis_zooms_mouse_wheel_around_pointer', 0, () => {
      const store = makeStore();
      store.maxZoom = 4;
      const controller = new ViewportInputController(store);
      const input = new ViewportAxisInput();
      input.pointer = { x: 100, y: 80 };
      input.vertical = -100;
      input.isMouseWheel = true;

      controller.begin();
      expect(controller.update(input)).assertTrue();
      controller.end();

      const expectedZoom = Math.pow(2, 0.2);
      expect(store.viewport.zoom).assertClose(expectedZoom, 1e-9);
      expect(store.viewport.x).assertClose(100 - 100 * expectedZoom, 1e-9);
      expect(store.viewport.y).assertClose(80 - 80 * expectedZoom, 1e-9);
    });

    it('viewport_axis_uses_cumulative_touchpad_pinch_scale', 0, () => {
      const store = makeStore();
      store.maxZoom = 4;
      const controller = new ViewportInputController(store);
      controller.begin();
      const first = new ViewportAxisInput();
      first.pointer = { x: 150, y: 100 };
      first.pinchScale = 1.25;
      expect(controller.update(first)).assertTrue();
      const second = new ViewportAxisInput();
      second.pointer = { x: 150, y: 100 };
      second.pinchScale = 1.5;
      expect(controller.update(second)).assertTrue();
      controller.end();

      expect(store.viewport.zoom).assertClose(1.5, 1e-9);
      expect(store.viewport.x).assertClose(-75, 1e-9);
      expect(store.viewport.y).assertClose(-50, 1e-9);
    });

    it('viewport_axis_ignores_disabled_input_without_callbacks', 0, () => {
      const store = makeStore();
      const controller = new ViewportInputController(store);
      const options = new ViewportInputOptions();
      options.panOnTrackpad = false;
      options.zoomOnScroll = false;
      options.zoomOnTrackpadPinch = false;
      controller.setOptions(options);
      let starts = 0;
      store.onMoveStart = () => starts++;
      const input = new ViewportAxisInput();
      input.vertical = 20;

      controller.begin();
      expect(controller.update(input)).assertFalse();
      controller.end();

      expect(store.viewport.x).assertEqual(0);
      expect(store.viewport.y).assertEqual(0);
      expect(starts).assertEqual(0);
    });

    it('node_drag_emits_controlled_changes_each_frame_and_on_stop', 0, () => {
      const store = makeStore();
      store.autoPanOnNodeDrag = false;
      store.setTransform({ x: 0, y: 0, zoom: 2 });
      const controller = new NodeDragController(store, new TestFrameScheduler());
      const draggingStates: boolean[] = [];
      let stoppedNodesFinal = false;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        changes.forEach((change: NodeChange<FlowNodeData>) => {
          if (change.type === NodeChangeType.Position) {
            const position = change as NodePositionChange;
            draggingStates.push(position.dragging ?? false);
          }
        });
      };
      store.onNodeDragStop = (node, nodes) => {
        stoppedNodesFinal = node.dragging === false &&
          nodes.every((item: FlowNode<FlowNodeData>) => item.dragging === false);
      };
      let selectionStarts = 0;
      let selectionMoves = 0;
      let selectionStops = 0;
      store.onSelectionDragStart = () => selectionStarts++;
      store.onSelectionDrag = () => selectionMoves++;
      store.onSelectionDragStop = () => selectionStops++;

      expect(controller.start('a', { x: 50, y: 50 })).assertTrue();
      controller.update({ x: 70, y: 60 }, { x: 20, y: 10 });
      controller.finish();

      expect(store.getNode('a')?.position.x).assertEqual(20);
      expect(store.getNode('a')?.position.y).assertEqual(25);
      expect(store.getNode('b')?.position.x).assertEqual(190);
      expect(draggingStates.length).assertEqual(4);
      expect(draggingStates[0]).assertTrue();
      expect(draggingStates[1]).assertTrue();
      expect(draggingStates[2]).assertFalse();
      expect(draggingStates[3]).assertFalse();
      expect(stoppedNodesFinal).assertTrue();
      expect(selectionStarts).assertEqual(1);
      expect(selectionMoves).assertEqual(1);
      expect(selectionStops).assertEqual(1);
    });

    it('node_drag_respects_select_nodes_on_drag_false', 0, () => {
      const store = makeStore();
      store.autoPanOnNodeDrag = false;
      store.selectNodesOnDrag = false;
      store.setSelection(new Set<string>());
      const controller = new NodeDragController(store, new TestFrameScheduler());

      expect(controller.start('a', { x: 50, y: 50 })).assertTrue();
      controller.update({ x: 70, y: 50 }, { x: 20, y: 0 });
      controller.finish();

      expect(store.getSelection().nodes.length).assertEqual(0);
      expect(store.getNode('a')?.position.x).assertEqual(30);
      expect(store.getNode('b')?.position.x).assertEqual(180);
    });

    it('node_drag_adds_to_selection_while_multi_key_is_active', 0, () => {
      const store = makeStore();
      store.autoPanOnNodeDrag = false;
      const selected = new Set<string>();
      selected.add('a');
      store.setSelection(selected);
      store.multiSelectionActive = true;
      const controller = new NodeDragController(store, new TestFrameScheduler());

      expect(controller.start('b', { x: 200, y: 100 })).assertTrue();
      controller.update({ x: 210, y: 100 }, { x: 10, y: 0 });
      controller.finish();

      expect(store.getSelection().nodes.length).assertEqual(2);
      expect(store.getNode('a')?.position.x).assertEqual(20);
      expect(store.getNode('b')?.position.x).assertEqual(190);
    });

    it('node_drag_respects_global_nodes_draggable_false', 0, () => {
      const store = makeStore();
      store.nodesDraggable = false;
      const controller = new NodeDragController(store, new TestFrameScheduler());

      expect(controller.start('a', { x: 50, y: 50 })).assertFalse();
      expect(store.getNode('a')?.position.x).assertEqual(10);
    });

    it('connection_drag_auto_pan_keeps_pointer_in_flow_coordinates', 0, () => {
      const store = makeStore();
      const scheduler = new TestFrameScheduler();
      const controller = new ConnectionDragController(store, scheduler);

      expect(controller.startConnection({
        nodeId: 'a', type: HandleType.Source, position: Position.Right,
        anchor: { x: 110, y: 40 },
      }, { x: 300, y: 100 })).assertTrue();
      scheduler.runFrames();

      expect(store.viewport.x).assertEqual(-15);
      expect(store.connection.toX).assertEqual(315);
      expect(store.connection.toY).assertEqual(100);
      controller.cancel();
      expect(store.connection.inProgress).assertFalse();
      expect(scheduler.size).assertEqual(0);
    });

    it('auto_pan_drag_keeps_screen_position_and_fitview_render_state_in_sync', 0, () => {
      const store = makeStore();
      const scheduler = new TestFrameScheduler();
      const controller = new NodeDragController(store, scheduler);
      controller.start('a', { x: 300, y: 100 });
      scheduler.runFrames();

      const node = store.getNode('a');
      expect(store.viewport.x).assertEqual(-15);
      expect(node?.position.x).assertEqual(25);
      expect((node?.position.x ?? 0) * store.viewport.zoom + store.viewport.x).assertEqual(10);
      controller.finish();

      expect(store.fitView()).assertTrue();
      expect(store.renderTransform.x).assertEqual(store.viewport.x);
      expect(store.renderTransform.y).assertEqual(store.viewport.y);
      expect(store.renderTransform.zoom).assertEqual(store.viewport.zoom);
      expect(scheduler.size).assertEqual(0);
    });
  });
}
