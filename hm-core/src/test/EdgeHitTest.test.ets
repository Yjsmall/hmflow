import { describe, expect, it } from '@ohos/hypium';
import { EdgePathItem } from '../main/ets/types/edge';
import { Position } from '../main/ets/types/general';
import { distanceToEdgePath, getEdgeAtPoint } from '../main/ets/utils/edgeHitTest';

function edgeItem(
  id: string,
  path: string,
  zIndex: number,
  selectable: boolean = true,
  interactionWidth: number = 20,
): EdgePathItem {
  return new EdgePathItem(
    id, path, 50, 0, false, false, selectable, false, interactionWidth,
    'source', 'target', undefined, undefined, 0, 0, 100, 0,
    Position.Right, Position.Left, undefined, undefined, undefined, undefined,
    undefined, undefined, zIndex,
  );
}

export default function edgeHitTestTest() {
  describe('edgeHitTestTest', () => {
    it('hits_straight_path_only_near_the_line', 0, () => {
      const path = 'M 100,50L 300,200';
      expect(distanceToEdgePath({ x: 200, y: 125 }, path)).assertClose(0, 1e-9);
      expect(distanceToEdgePath({ x: 200, y: 20 }, path)).assertLarger(80);
    });

    it('hits_cubic_bezier_near_its_midpoint', 0, () => {
      const path = 'M100,50 C100,125 300,125 300,200';
      expect(distanceToEdgePath({ x: 200, y: 125 }, path)).assertClose(0, 1e-9);
      expect(distanceToEdgePath({ x: 200, y: 30 }, path)).assertLarger(80);
    });

    it('hits_smoothstep_segments_and_rounded_corners', 0, () => {
      const path =
        'M100 50L100 70L 100,120Q 100,125 105,125L 295,125Q 300,125 300,130L300 180L300 200';
      expect(distanceToEdgePath({ x: 180, y: 125 }, path)).assertClose(0, 1e-9);
      expect(distanceToEdgePath({ x: 180, y: 60 }, path)).assertLarger(60);
    });

    it('selects_the_highest_z_index_before_the_closest_edge', 0, () => {
      const exact = edgeItem('exact', 'M 0,0 L 100,0', 1);
      const top = edgeItem('top', 'M 0,4 L 100,4', 10);

      const hit = getEdgeAtPoint([top, exact], { x: 50, y: 0 });

      expect(hit?.id).assertEqual('top');
    });

    it('selects_the_later_edge_when_z_indexes_match', 0, () => {
      const first = edgeItem('first', 'M 0,0 L 100,0', 3);
      const later = edgeItem('later', 'M 0,4 L 100,4', 3);

      const hit = getEdgeAtPoint([first, later], { x: 50, y: 0 });

      expect(hit?.id).assertEqual('later');
    });

    it('ignores_non_selectable_and_zero_width_edges', 0, () => {
      const locked = edgeItem('locked', 'M 0,0 L 100,0', 20, false);
      const disabled = edgeItem('disabled', 'M 0,0 L 100,0', 10, true, 0);

      expect(getEdgeAtPoint([locked, disabled], { x: 50, y: 0 })).assertUndefined();
    });

    it('returns_undefined_outside_every_interaction_width', 0, () => {
      const edge = edgeItem('edge', 'M 0,0 L 100,0', 0);

      expect(getEdgeAtPoint([edge], { x: 50, y: 11 })).assertUndefined();
    });
  });
}
