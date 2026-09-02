import { describe, it, expect } from '@ohos/hypium';
import {
  addEdge, applyDefaultEdgeOptions, getEdgeCenter, getEdgeId, isEdgeVisible,
  normalizeEdgeMarker, reconnectEdge,
} from '../main/ets/utils/edges/edgeGeneral';
import { getEdgeMarkerCommands } from '../main/ets/utils/edges/marker';
import { getEdgePosition } from '../main/ets/utils/edges/positions';
import { getInternalNodeDimensions, internalNodeToBox, internalNodeToRect } from '../main/ets/utils/transform';
import { Connection, ConnectionMode, Position, Transform } from '../main/ets/types/general';
import { HandleType } from '../main/ets/types/handle';
import {
  EdgePathItem, FlowEdge, FlowEdgeData, MarkerType,
} from '../main/ets/types/edge';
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

function straightEdgeItem(): EdgePathItem {
  return new EdgePathItem(
    'marker', 'M0,0 L100,0', 50, 0, false, false, true, true, 20,
    'a', 'b', undefined, undefined, 0, 0, 100, 0,
    Position.Right, Position.Left, 'straight',
  );
}

/*
 * Branch tests for the edge utils that the golden-value suite cannot reach:
 * error paths, dedupe, visibility culling and the internal-node geometry helpers.
 */
export default function edgeGeneralTest() {
  describe('edgeGeneralTest', () => {
    it('getEdgeCenter_forward_and_reverse', 0, () => {
      const fwd = getEdgeCenter({ sourceX: 100, sourceY: 50, targetX: 300, targetY: 200 });
      expect(fwd.labelX).assertClose(200, 1e-9);
      expect(fwd.labelY).assertClose(125, 1e-9);
      expect(fwd.offsetX).assertClose(100, 1e-9);
      expect(fwd.offsetY).assertClose(75, 1e-9);

      // target above-left of source exercises the flip branches
      const rev = getEdgeCenter({ sourceX: 300, sourceY: 200, targetX: 100, targetY: 50 });
      expect(rev.labelX).assertClose(200, 1e-9);
      expect(rev.labelY).assertClose(125, 1e-9);
      expect(rev.offsetX).assertClose(100, 1e-9);
      expect(rev.offsetY).assertClose(75, 1e-9);
    });

    it('isEdgeVisible_true_false_and_degenerate', 0, () => {
      const store = makeStore();
      const a = store.nodeLookup.get('a');
      const b = store.nodeLookup.get('b');
      if (a === undefined || b === undefined) {
        expect('nodes').assertEqual('missing');
        return;
      }
      const identity: Transform = { x: 0, y: 0, zoom: 1 };
      expect(isEdgeVisible(a, b, 400, 300, identity)).assertTrue();

      const far: Transform = { x: -100000, y: -100000, zoom: 1 };
      expect(isEdgeVisible(a, b, 400, 300, far)).assertFalse();

      // a zero-area box (same node on both ends) is padded by 1 to stay visible
      expect(isEdgeVisible(a, a, 400, 300, identity)).assertTrue();
    });

    it('getEdgeId_with_and_without_handles', 0, () => {
      expect(getEdgeId({ source: 'a', target: 'b' })).assertEqual('xy-edge__a-b');
      expect(getEdgeId({ source: 'a', target: 'b', sourceHandle: 'out', targetHandle: 'in' }))
        .assertEqual('xy-edge__aout-bin');
    });

    it('normalizes_marker_shortcuts_and_reports_unknown_types', 0, () => {
      expect(normalizeEdgeMarker(MarkerType.Arrow)?.type).assertEqual(MarkerType.Arrow);
      expect(normalizeEdgeMarker({
        type: MarkerType.ArrowClosed,
        markerUnits: 'userSpaceOnUse',
        orient: 'auto',
      })?.markerUnits).assertEqual('userSpaceOnUse');

      let errorId = '';
      expect(normalizeEdgeMarker('missing', (id: string, message: string) => {
        errorId = id;
      })).assertUndefined();
      expect(errorId).assertEqual('009');
    });

    it('applies_edge_defaults_without_overriding_explicit_false', 0, () => {
      const edge = applyDefaultEdgeOptions({
        id: 'e', source: 'a', target: 'b', animated: false, label: '',
      }, {
        animated: true,
        selectable: false,
        label: 'default',
        markerEnd: MarkerType.ArrowClosed,
      });

      expect(edge.animated).assertFalse();
      expect(edge.selectable).assertFalse();
      expect(edge.label).assertEqual('');
      expect(normalizeEdgeMarker(edge.markerEnd)?.type).assertEqual(MarkerType.ArrowClosed);
    });

    it('builds_marker_geometry_with_units_and_orientation', 0, () => {
      const item = straightEdgeItem();
      const userSpace = getEdgeMarkerCommands(item, {
        type: MarkerType.ArrowClosed,
        width: 10,
        height: 10,
        markerUnits: 'userSpaceOnUse',
      }, true, 2);
      const strokeScaled = getEdgeMarkerCommands(item, {
        type: MarkerType.Arrow,
        width: 10,
        height: 10,
      }, true, 2);
      const auto = getEdgeMarkerCommands(item, {
        type: MarkerType.Arrow,
        width: 10,
        height: 10,
        markerUnits: 'userSpaceOnUse',
        orient: 'auto',
      }, true, 2);

      expect(userSpace).assertEqual('M 4,-3.2 L 0,0 L 4,3.2 Z');
      expect(strokeScaled).assertEqual('M 8,-6.4 L 0,0 L 8,6.4');
      expect(auto).assertEqual('M -4,3.2 L 0,0 L -4,-3.2');
    });

    it('addEdge_appends_dedupes_and_reports_error', 0, () => {
      const edges: FlowEdge<FlowEdgeData>[] = [{ id: 'e1', source: 'a', target: 'b' }];

      // concat semantics: a new array is returned, the input is untouched
      const appended = addEdge({ source: 'b', target: 'a' }, edges);
      expect(appended.length).assertEqual(2);
      expect(appended[1].id).assertEqual('xy-edge__b-a');
      expect(edges.length).assertEqual(1);

      // exact same connection (handles undefined on both sides) is a no-op
      // returning the same array reference, like the original addEdge
      const deduped = addEdge({ source: 'a', target: 'b' }, appended);
      expect(deduped.length).assertEqual(2);
      expect(deduped === appended).assertTrue();

      let errorId = '';
      const rejected = addEdge({ source: '', target: 'b' }, appended, (id: string, message: string) => {
        errorId = id;
      });
      expect(errorId).assertEqual('006');
      expect(rejected.length).assertEqual(2);
      expect(rejected === appended).assertTrue();
    });

    it('reconnectEdge_error007_keeps_id_and_custom_id', 0, () => {
      const oldEdge: FlowEdge<FlowEdgeData> = { id: 'old', source: 'a', target: 'b' };
      const connection: Connection = { source: 'c', target: 'd' };
      const other: FlowEdge<FlowEdgeData>[] = [{ id: 'other', source: 'x', target: 'y' }];

      // old edge missing from the list -> error 007, unchanged
      let errorId = '';
      const unchanged = reconnectEdge(oldEdge, connection, other, {
        onError: (id: string, message: string) => {
          errorId = id;
        },
      });
      expect(errorId).assertEqual('007');
      expect(unchanged.length).assertEqual(1);
      expect(unchanged[0].id).assertEqual('other');

      const list: FlowEdge<FlowEdgeData>[] = [{ id: 'old', source: 'a', target: 'b' }];
      const keptId = reconnectEdge(oldEdge, connection, list, { shouldReplaceId: false });
      expect(keptId.length).assertEqual(1);
      expect(keptId[0].id).assertEqual('old');
      expect(keptId[0].source).assertEqual('c');

      const custom = reconnectEdge(oldEdge, connection, list, {
        getEdgeId: (c: Connection) => `custom-${c.source}-${c.target}`,
      });
      expect(custom[0].id).assertEqual('custom-c-d');
    });

    it('getEdgePosition_anchors_strict', 0, () => {
      const store = makeStore();
      const a = store.nodeLookup.get('a');
      const b = store.nodeLookup.get('b');
      if (a === undefined || b === undefined) {
        expect('nodes').assertEqual('missing');
        return;
      }
      const result = getEdgePosition({
        id: 'e1', sourceNode: a, targetNode: b, connectionMode: ConnectionMode.Strict,
      });
      if (result === undefined) {
        expect('result').assertEqual('undefined');
        return;
      }
      // Right-side source anchor: x + width = 99 + 8, y center = 18 + 4
      expect(result.sourceX).assertClose(107, 1e-9);
      expect(result.sourceY).assertClose(22, 1e-9);
      // Left-side target anchor: x = 200, y center = 100 + 18 + 4
      expect(result.targetX).assertClose(200, 1e-9);
      expect(result.targetY).assertClose(122, 1e-9);
      expect(result.sourcePosition).assertEqual(Position.Right);
      expect(result.targetPosition).assertEqual(Position.Left);
    });

    it('getEdgePosition_error008_for_unknown_handle', 0, () => {
      const store = makeStore();
      const a = store.nodeLookup.get('a');
      const b = store.nodeLookup.get('b');
      if (a === undefined || b === undefined) {
        expect('nodes').assertEqual('missing');
        return;
      }
      let errorId = '';
      const result = getEdgePosition({
        id: 'e1', sourceNode: a, sourceHandle: 'nope', targetNode: b,
        connectionMode: ConnectionMode.Strict,
        onError: (id: string, message: string) => {
          errorId = id;
        },
      });
      expect(result).assertUndefined();
      expect(errorId).assertEqual('008');
    });

    it('getEdgePosition_undefined_for_unmeasured_node', 0, () => {
      const store = new FlowStore();
      const nodes: FlowNode<FlowNodeData>[] = [
        { id: 'a', position: { x: 0, y: 0 }, data: { label: 'a' } as TestNodeData },
        { id: 'b', position: { x: 200, y: 100 }, data: { label: 'b' } as TestNodeData },
      ];
      store.setNodes(nodes);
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
      const a = store.nodeLookup.get('a');
      const b = store.nodeLookup.get('b');
      if (a === undefined || b === undefined) {
        expect('nodes').assertEqual('missing');
        return;
      }
      let errorCount = 0;
      const result = getEdgePosition({
        id: 'e1', sourceNode: a, targetNode: b, connectionMode: ConnectionMode.Strict,
        onError: (id: string, message: string) => {
          errorCount++;
        },
      });
      // not yet measured -> silently not routable (no error), matches original
      expect(result).assertUndefined();
      expect(errorCount).assertEqual(0);
    });

    it('internal_node_geometry_helpers', 0, () => {
      const store = makeStore();
      const a = store.nodeLookup.get('a');
      if (a === undefined) {
        expect('node').assertEqual('missing');
        return;
      }
      const rect = internalNodeToRect(a);
      expect(rect.x).assertClose(0, 1e-9);
      expect(rect.y).assertClose(0, 1e-9);
      expect(rect.width).assertClose(100, 1e-9);
      expect(rect.height).assertClose(40, 1e-9);

      const box = internalNodeToBox(a);
      expect(box.x2).assertClose(100, 1e-9);
      expect(box.y2).assertClose(40, 1e-9);

      const dims = getInternalNodeDimensions(a);
      expect(dims.width).assertClose(100, 1e-9);
      expect(dims.height).assertClose(40, 1e-9);
    });
  });
}
