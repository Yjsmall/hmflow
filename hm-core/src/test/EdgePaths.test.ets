import { describe, it, expect } from '@ohos/hypium';
import { Position } from '../main/ets/types/general';
import { getBezierPath } from '../main/ets/utils/edges/bezier';
import { getSimpleBezierPath } from '../main/ets/utils/edges/simplebezier';
import { reconnectEdge } from '../main/ets/utils/edges/edgeGeneral';
import { FlowEdge, FlowEdgeData } from '../main/ets/types/edge';
import { Connection } from '../main/ets/types/general';
import { getSmoothStepPath } from '../main/ets/utils/edges/smoothstep';
import { getStraightPath } from '../main/ets/utils/edges/straight';

/*
 * Golden path strings generated from the original @xyflow/system JS build
 * (packages/system/dist/esm) on 2026-08-31. Exact string equality is required
 * so the ArkUI Path.commands() output matches the SVG original pixel-perfectly.
 */
export default function edgePathsTest() {
  describe('edgePathsTest', () => {
    it('bezier_default', 0, () => {
      const r = getBezierPath({ sourceX: 100, sourceY: 50, targetX: 300, targetY: 200 });
      expect(r.d).assertEqual('M100,50 C100,125 300,125 300,200');
      expect(r.labelX).assertClose(200, 1e-9);
      expect(r.labelY).assertClose(125, 1e-9);
      expect(r.offsetX).assertClose(100, 1e-9);
      expect(r.offsetY).assertClose(75, 1e-9);
    });

    it('bezier_horizontal', 0, () => {
      const r = getBezierPath({
        sourceX: 0, sourceY: 20, targetX: 150, targetY: 100,
        sourcePosition: Position.Right, targetPosition: Position.Left,
      });
      expect(r.d).assertEqual('M0,20 C75,20 75,100 150,100');
      expect(r.labelX).assertClose(75, 1e-9);
      expect(r.labelY).assertClose(60, 1e-9);
    });

    it('bezier_negative_distance', 0, () => {
      const r = getBezierPath({ sourceX: 50, sourceY: 300, targetX: 50, targetY: 100, curvature: 0.5 });
      expect(r.d).assertEqual('M50,300 C50,476.7766952966369 50,-76.77669529663689 50,100');
      expect(r.labelX).assertClose(50, 1e-9);
      expect(r.labelY).assertClose(200, 1e-9);
      expect(r.offsetX).assertClose(0, 1e-9);
      expect(r.offsetY).assertClose(100, 1e-9);
    });

    it('simplebezier_default', 0, () => {
      const r = getSimpleBezierPath({
        sourceX: 100, sourceY: 50, targetX: 300, targetY: 200,
      });
      expect(r.d).assertEqual('M100,50 C100,125 300,125 300,200');
      expect(r.labelX).assertClose(200, 1e-9);
      expect(r.labelY).assertClose(125, 1e-9);
    });

    it('simplebezier_mixed_positions', 0, () => {
      const r = getSimpleBezierPath({
        sourceX: 100, sourceY: 50, targetX: 300, targetY: 200,
        sourcePosition: Position.Right, targetPosition: Position.Top,
      });
      expect(r.d).assertEqual('M100,50 C200,50 300,125 300,200');
      expect(r.labelX).assertClose(237.5, 1e-9);
      expect(r.labelY).assertClose(96.875, 1e-9);
      expect(r.offsetX).assertClose(137.5, 1e-9);
      expect(r.offsetY).assertClose(46.875, 1e-9);
    });

    it('reconnectEdge_preserves_metadata', 0, () => {
      const oldEdge: FlowEdge<FlowEdgeData> = {
        id: 'old',
        source: 'a',
        target: 'b',
        label: 'job',
        animated: true,
        reconnectable: true,
      };
      const connection: Connection = {
        source: 'c', target: 'b', sourceHandle: 'out', targetHandle: 'in',
      };
      const next = reconnectEdge(oldEdge, connection, [oldEdge]);
      expect(next.length).assertEqual(1);
      expect(next[0].id).assertEqual('xy-edge__cout-bin');
      expect(next[0].source).assertEqual('c');
      expect(next[0].sourceHandle).assertEqual('out');
      expect(next[0].label).assertEqual('job');
      expect(next[0].animated).assertTrue();
    });

    it('smoothstep_default', 0, () => {
      const r = getSmoothStepPath({ sourceX: 100, sourceY: 50, targetX: 300, targetY: 200 });
      expect(r.d).assertEqual('M100 50L100 70L 100,120Q 100,125 105,125L 295,125Q 300,125 300,130L300 180L300 200');
      expect(r.labelX).assertClose(200, 1e-9);
      expect(r.labelY).assertClose(125, 1e-9);
    });

    it('smoothstep_horizontal', 0, () => {
      const r = getSmoothStepPath({
        sourceX: 0, sourceY: 20, targetX: 150, targetY: 100,
        sourcePosition: Position.Right, targetPosition: Position.Left,
      });
      expect(r.d).assertEqual('M0 20L20 20L 70,20Q 75,20 75,25L 75,95Q 75,100 80,100L130 100L150 100');
    });

    it('smoothstep_same_side', 0, () => {
      const r = getSmoothStepPath({
        sourceX: 100, sourceY: 100, targetX: 200, targetY: 100,
        sourcePosition: Position.Right, targetPosition: Position.Right,
      });
      expect(r.d).assertEqual('M100 100L120 100L220 100L200 100');
      expect(r.labelX).assertClose(170, 1e-9);
      expect(r.labelY).assertClose(100, 1e-9);
    });

    it('smoothstep_step_position', 0, () => {
      const r = getSmoothStepPath({
        sourceX: 50, sourceY: 50, targetX: 200, targetY: 150,
        borderRadius: 0, offset: 16, stepPosition: 0.3,
      });
      expect(r.d).assertEqual('M50 50L50 66L 50,86.4Q 50,86.4 50,86.4L 200,86.4Q 200,86.4 200,86.4L200 134L200 150');
      expect(r.labelY).assertClose(86.4, 1e-9);
    });

    it('straight', 0, () => {
      const r = getStraightPath({ sourceX: 100, sourceY: 50, targetX: 300, targetY: 200 });
      expect(r.d).assertEqual('M 100,50L 300,200');
      expect(r.labelX).assertClose(200, 1e-9);
      expect(r.labelY).assertClose(125, 1e-9);
    });
  });
}
