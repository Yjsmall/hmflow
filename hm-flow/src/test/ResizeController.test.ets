import { describe, expect, it } from '@ohos/hypium';
import {
  FlowNode, FlowNodeData, FlowStore, NodeChange, NodeChangeType,
  NodeDimensionChange, NodeExtentType, ResizeDirection,
} from 'hm-core';
import {
  ResizeController, ResizeControllerOptions,
} from '../main/ets/controllers/ResizeController';

interface ResizeTestData extends FlowNodeData {
  label: string;
}

function makeResizeStore(childExtent: boolean = false): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    {
      id: 'parent', position: { x: 100, y: 100 }, width: 200, height: 150,
      data: { label: 'Parent' } as ResizeTestData,
    },
    {
      id: 'child', position: { x: 30, y: 40 }, width: 50, height: 30,
      parentId: 'parent',
      extentType: childExtent ? NodeExtentType.Parent : NodeExtentType.None,
      data: { label: 'Child' } as ResizeTestData,
    },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('parent', 200, 150);
  store.updateNodeMeasured('child', 50, 30);
  store.updateDimensions(500, 400);
  return store;
}

export default function resizeControllerTest() {
  describe('resizeControllerTest', () => {
    it('child_resize_is_clamped_to_parent_extent', 0, () => {
      const store = makeResizeStore(true);
      const controller = new ResizeController(store);
      const resizingStates: boolean[] = [];
      let starts = 0;
      let resizes = 0;
      let ends = 0;
      store.onNodeResizeStart = () => starts++;
      store.onNodeResize = () => resizes++;
      store.onNodeResizeEnd = () => ends++;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        changes.forEach((change: NodeChange<FlowNodeData>) => {
          if (change.type === NodeChangeType.Dimensions) {
            resizingStates.push((change as NodeDimensionChange).resizing ?? false);
          }
        });
      };

      expect(controller.start('child', ResizeDirection.BottomRight)).assertTrue();
      expect(controller.update({ x: 300, y: 200 })).assertTrue();
      expect(store.nodeLookup.get('child')?.dimensionWidth).assertEqual(170);
      expect(store.nodeLookup.get('child')?.dimensionHeight).assertEqual(110);
      controller.finish();

      expect(starts).assertEqual(1);
      expect(resizes).assertEqual(1);
      expect(ends).assertEqual(1);
      expect(resizingStates.length).assertEqual(2);
      expect(resizingStates[0]).assertTrue();
      expect(resizingStates[1]).assertFalse();
    });

    it('top_left_parent_resize_preserves_child_absolute_position', 0, () => {
      const store = makeResizeStore();
      const controller = new ResizeController(store);
      let frameChanges = 0;
      store.onNodesChange = (changes: NodeChange<FlowNodeData>[]) => {
        frameChanges = changes.length;
      };

      controller.start('parent', ResizeDirection.TopLeft);
      controller.update({ x: 20, y: 10 });

      expect(store.nodeLookup.get('parent')?.position.x).assertEqual(120);
      expect(store.nodeLookup.get('parent')?.position.y).assertEqual(110);
      expect(store.nodeLookup.get('parent')?.dimensionWidth).assertEqual(180);
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(10);
      expect(store.nodeLookup.get('child')?.position.y).assertEqual(30);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(130);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(140);
      expect(frameChanges).assertEqual(3);
      controller.finish();
    });

    it('constrained_child_sets_parent_minimum_resize_extent', 0, () => {
      const store = makeResizeStore(true);
      const controller = new ResizeController(store);
      const options = new ResizeControllerOptions();
      options.minWidth = 10;
      options.minHeight = 10;

      controller.start('parent', ResizeDirection.TopLeft, options);
      controller.update({ x: 80, y: 80 });

      expect(store.nodeLookup.get('parent')?.position.x).assertEqual(130);
      expect(store.nodeLookup.get('parent')?.position.y).assertEqual(140);
      expect(store.nodeLookup.get('parent')?.dimensionWidth).assertEqual(170);
      expect(store.nodeLookup.get('parent')?.dimensionHeight).assertEqual(110);
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(0);
      expect(store.nodeLookup.get('child')?.position.y).assertEqual(0);
      expect(store.nodeLookup.get('child')?.positionAbsolute.x).assertEqual(130);
      expect(store.nodeLookup.get('child')?.positionAbsolute.y).assertEqual(140);
      controller.finish();
    });

    it('store_replacement_finishes_old_resize_transaction', 0, () => {
      const oldStore = makeResizeStore();
      const nextStore = makeResizeStore();
      const controller = new ResizeController(oldStore);
      let oldEnds = 0;
      oldStore.onNodeResizeEnd = () => oldEnds++;

      controller.start('parent', ResizeDirection.Right);
      controller.update({ x: 20, y: 0 });
      controller.setStore(nextStore);

      expect(oldEnds).assertEqual(1);
      expect(oldStore.nodeLookup.get('parent')?.resizing).assertFalse();
      expect(controller.isActive).assertFalse();
      expect(nextStore.nodeLookup.get('parent')?.dimensionWidth).assertEqual(200);
    });

    it('uses_flow_level_origin_when_node_has_no_override', 0, () => {
      const store = makeResizeStore();
      store.setNodeOrigin({ x: 0.5, y: 0.5 });
      const controller = new ResizeController(store);

      controller.start('parent', ResizeDirection.Right);
      controller.update({ x: 20, y: 0 });

      expect(store.nodeLookup.get('parent')?.position.x).assertEqual(110);
      expect(store.nodeLookup.get('parent')?.positionAbsolute.x).assertEqual(0);
      expect(store.nodeLookup.get('parent')?.dimensionWidth).assertEqual(220);
      expect(store.nodeLookup.get('child')?.position.x).assertEqual(30);
      controller.finish();
    });
  });
}
