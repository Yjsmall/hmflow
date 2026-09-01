import { describe, it, expect } from '@ohos/hypium';
import {
  areConnectionMapsEqual, getConnectionStatus, getClosestHandle, getHandle,
  handleConnectionChange, isConnectionValid, FromHandleRef,
} from '../main/ets/utils/connections';
import { ConnectionMode, HandleConnection, Position } from '../main/ets/types/general';
import { HandleType } from '../main/ets/types/handle';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';
import { FlowStore } from '../main/ets/store/FlowStore';

interface TestNodeData extends FlowNodeData {
  label: string;
}

function makeStore(): FlowStore {
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' } as TestNodeData },
    { id: 'b', position: { x: 200, y: 100 }, data: { label: 'b' } as TestNodeData },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('a', 100, 40);
  store.updateNodeMeasured('b', 100, 40);
  store.registerHandle({
    nodeId: 'a', handleId: undefined, type: HandleType.Source, position: Position.Right,
    x: 99, y: 18, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });
  store.registerHandle({
    nodeId: 'b', handleId: undefined, type: HandleType.Target, position: Position.Left,
    x: 0, y: 18, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });
  return store;
}

function twoOverlappingHandles(): FlowStore {
  // node x has a source handle, node y a target handle, both centered at (50, 20)
  const store = new FlowStore();
  const nodes: FlowNode<FlowNodeData>[] = [
    { id: 'x', position: { x: 0, y: 0 }, data: { label: 'x' } as TestNodeData },
    { id: 'y', position: { x: 0, y: 0 }, data: { label: 'y' } as TestNodeData },
    { id: 'z', position: { x: 0, y: 0 }, data: { label: 'z' } as TestNodeData },
  ];
  store.setNodes(nodes);
  store.updateNodeMeasured('x', 100, 40);
  store.updateNodeMeasured('y', 100, 40);
  store.updateNodeMeasured('z', 100, 40);
  store.registerHandle({
    nodeId: 'x', handleId: undefined, type: HandleType.Source, position: Position.Right,
    x: 46, y: 16, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });
  store.registerHandle({
    nodeId: 'y', handleId: undefined, type: HandleType.Target, position: Position.Left,
    x: 46, y: 16, width: 8, height: 8,
    isConnectable: true, isConnectableStart: true, isConnectableEnd: true,
  });
  store.registerHandle({
    nodeId: 'z', handleId: undefined, type: HandleType.Target, position: Position.Left,
    x: 146, y: 16, width: 8, height: 8,
    isConnectable: false, isConnectableStart: true, isConnectableEnd: true,
  });
  return store;
}

/*
 * Branch tests for connection hit-testing / validation that only run against
 * the HandleRegistry-backed node lookup (no DOM in ArkTS).
 */
export default function connectionsTest() {
  describe('connectionsTest', () => {
    it('getClosestHandle_finds_target_center', 0, () => {
      const store = makeStore();
      const from: FromHandleRef = { nodeId: 'a', type: HandleType.Source };
      const handle = getClosestHandle({ x: 204, y: 122 }, 20, store.nodeLookup, from);
      if (handle === undefined) {
        expect('handle').assertEqual('undefined');
        return;
      }
      expect(handle.nodeId).assertEqual('b');
      expect(handle.type).assertEqual(HandleType.Target);
      expect(handle.x).assertClose(204, 1e-9);
      expect(handle.y).assertClose(122, 1e-9);
    });

    it('getClosestHandle_undefined_outside_radius', 0, () => {
      const store = makeStore();
      const from: FromHandleRef = { nodeId: 'a', type: HandleType.Source };
      const handle = getClosestHandle({ x: 600, y: 600 }, 20, store.nodeLookup, from);
      expect(handle).assertUndefined();
    });

    it('getClosestHandle_skips_from_handle', 0, () => {
      const store = makeStore();
      // pointer sits exactly on the source handle the drag started from
      const from: FromHandleRef = { nodeId: 'a', type: HandleType.Source };
      const handle = getClosestHandle({ x: 103, y: 22 }, 20, store.nodeLookup, from);
      expect(handle).assertUndefined();
    });

    it('getClosestHandle_prefers_opposite_type_on_tie', 0, () => {
      const store = twoOverlappingHandles();
      // from a (distant) source handle: x's source and y's target are both at
      // distance 0 — the target (opposite type) must win
      const from: FromHandleRef = { nodeId: 'w', type: HandleType.Source };
      const handle = getClosestHandle({ x: 50, y: 20 }, 20, store.nodeLookup, from);
      if (handle === undefined) {
        expect('handle').assertEqual('undefined');
        return;
      }
      expect(handle.type).assertEqual(HandleType.Target);
      expect(handle.nodeId).assertEqual('y');
    });

    it('getClosestHandle_skips_not_connectable', 0, () => {
      const store = twoOverlappingHandles();
      const from: FromHandleRef = { nodeId: 'x', type: HandleType.Source };
      // z's handle sits alone at (150, 20) but isConnectable: false
      const handle = getClosestHandle({ x: 150, y: 20 }, 20, store.nodeLookup, from);
      expect(handle).assertUndefined();
    });

    it('getHandle_strict_loose_and_absolute', 0, () => {
      const store = makeStore();
      const lookup = store.nodeLookup;

      const source = getHandle('a', HandleType.Source, undefined, lookup, ConnectionMode.Strict);
      if (source === undefined) {
        expect('source').assertEqual('undefined');
        return;
      }
      expect(source.nodeId).assertEqual('a');
      expect(source.type).assertEqual(HandleType.Source);

      // node a has no target handle in strict mode
      expect(getHandle('a', HandleType.Target, undefined, lookup, ConnectionMode.Strict)).assertUndefined();
      // node b has no source handle, but loose mode falls through to its target
      const loose = getHandle('b', HandleType.Source, undefined, lookup, ConnectionMode.Loose);
      if (loose === undefined) {
        expect('loose').assertEqual('undefined');
        return;
      }
      expect(loose.type).assertEqual(HandleType.Target);

      // withAbsolutePosition resolves the handle center in flow coordinates
      const abs = getHandle('a', HandleType.Source, undefined, lookup, ConnectionMode.Strict, true);
      if (abs === undefined) {
        expect('abs').assertEqual('undefined');
        return;
      }
      expect(abs.x).assertClose(103, 1e-9);
      expect(abs.y).assertClose(22, 1e-9);

      expect(getHandle('zzz', HandleType.Source, undefined, lookup, ConnectionMode.Strict)).assertUndefined();
      expect(getHandle('a', HandleType.Source, 'nope', lookup, ConnectionMode.Strict)).assertUndefined();
    });

    it('isConnectionValid_three_states', 0, () => {
      expect(isConnectionValid(true, true)).assertTrue();
      expect(isConnectionValid(true, false)).assertFalse();
      const unknown = isConnectionValid(false, false);
      expect(unknown === undefined).assertTrue();
    });

    it('areConnectionMapsEqual_key_semantics', 0, () => {
      const conn: HandleConnection = { source: 'a', target: 'b', edgeId: 'e1' };
      const conn2: HandleConnection = { source: 'c', target: 'd', edgeId: 'e2' };

      expect(areConnectionMapsEqual(undefined, undefined)).assertTrue();
      expect(areConnectionMapsEqual(undefined, new Map<string, HandleConnection>())).assertFalse();

      const a = new Map<string, HandleConnection>();
      a.set('k1', conn);
      a.set('k2', conn2);
      const b = new Map<string, HandleConnection>();
      b.set('k1', conn2); // same key, different value -> still equal
      b.set('k2', conn);
      expect(areConnectionMapsEqual(a, b)).assertTrue();

      const c = new Map<string, HandleConnection>();
      c.set('k1', conn);
      expect(areConnectionMapsEqual(a, c)).assertFalse();
    });

    it('handleConnectionChange_reports_removals', 0, () => {
      const conn: HandleConnection = { source: 'a', target: 'b', edgeId: 'e1' };
      const conn2: HandleConnection = { source: 'c', target: 'd', edgeId: 'e2' };
      const before = new Map<string, HandleConnection>();
      before.set('k1', conn);
      before.set('k2', conn2);
      const after = new Map<string, HandleConnection>();
      after.set('k2', conn2);

      let diffCount = -1;
      let firstEdgeId = '';
      handleConnectionChange(before, after, (diff: HandleConnection[]) => {
        diffCount = diff.length;
        firstEdgeId = diff[0].edgeId;
      });
      expect(diffCount).assertEqual(1);
      expect(firstEdgeId).assertEqual('e1');

      // no callback -> no-op, no crash
      handleConnectionChange(before, after);
    });

    it('getConnectionStatus_mapping', 0, () => {
      const inProgress = getConnectionStatus(undefined);
      expect(inProgress === undefined).assertTrue();
      expect(getConnectionStatus(true)).assertEqual('valid');
      expect(getConnectionStatus(false)).assertEqual('invalid');
    });
  });
}
