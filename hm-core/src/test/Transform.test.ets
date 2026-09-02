import { describe, it, expect } from '@ohos/hypium';
import {
  areSetsEqual, calcAutoPan, clampPosition, constrainViewport, getOverlappingArea,
  getRectsOverlappingArea, getViewportForBounds, nodeHasDimensions, pointToRendererPoint,
  rendererPointToPoint, snapPosition,
} from '../main/ets/utils/transform';
import { CoordinateExtent, Dimensions, Padding, Rect, Transform } from '../main/ets/types/general';
import { FlowNode, FlowNodeData } from '../main/ets/types/node';

/*
 * Golden values generated from the original @xyflow/system JS build
 * (packages/system/dist/esm) on 2026-08-31.
 */
export default function transformTest() {
  describe('transformTest', () => {
    it('pointToRendererPoint', 0, () => {
      const t: Transform = { x: 40, y: 60, zoom: 1.5 };
      const p = pointToRendererPoint({ x: 350, y: 120 }, t);
      expect(p.x).assertClose(206.66666666666666, 1e-9);
      expect(p.y).assertClose(40, 1e-9);
    });

    it('pointToRendererPoint_snap', 0, () => {
      const t: Transform = { x: 40, y: 60, zoom: 1.5 };
      const p = pointToRendererPoint({ x: 353.7, y: 121.2 }, t, true, { x: 10, y: 20 });
      expect(p.x).assertEqual(210);
      expect(p.y).assertEqual(40);
    });

    it('rendererPointToPoint_roundtrip', 0, () => {
      const t: Transform = { x: 40, y: 60, zoom: 1.5 };
      const p = rendererPointToPoint({ x: 206.6666667, y: 40 }, t);
      expect(p.x).assertClose(350.00000005, 1e-6);
      expect(p.y).assertClose(120, 1e-9);
    });

    it('snapPosition', 0, () => {
      const p = snapPosition({ x: 13.4, y: 27.6 }, { x: 10, y: 20 });
      expect(p.x).assertEqual(10);
      // 27.6 / 20 = 1.38 rounds down to 1
      expect(p.y).assertEqual(20);
    });

    it('calcAutoPan', 0, () => {
      const bounds: Dimensions = { width: 300, height: 200 };
      const center = calcAutoPan({ x: 150, y: 100 }, bounds);
      expect(center.x).assertEqual(0);
      expect(center.y).assertEqual(0);

      const topLeft = calcAutoPan({ x: 0, y: 20 }, bounds);
      expect(topLeft.x).assertClose(15, 1e-9);
      expect(topLeft.y).assertClose(7.5, 1e-9);

      const bottomRight = calcAutoPan({ x: 300, y: 200 }, bounds);
      expect(bottomRight.x).assertClose(-15, 1e-9);
      expect(bottomRight.y).assertClose(-15, 1e-9);
    });

    it('getViewportForBounds_1', 0, () => {
      // getViewportForBounds({x:0,y:0,width:100,height:100}, 1200, 800, 0.5, 2, 0.1)
      const vp = getViewportForBounds(
        { x: 0, y: 0, width: 100, height: 100 }, 1200, 800, 0.5, 2, { ratio: 0.1 },
      );
      expect(vp.x).assertClose(500, 1e-9);
      expect(vp.y).assertClose(300, 1e-9);
      expect(vp.zoom).assertClose(2, 1e-9);
    });

    it('getViewportForBounds_2', 0, () => {
      // getViewportForBounds({x:-50,y:20,width:400,height:250}, 390, 844, 0.2, 1.5, 0.2)
      const vp = getViewportForBounds(
        { x: -50, y: 20, width: 400, height: 250 }, 390, 844, 0.2, 1.5, { ratio: 0.2 },
      );
      expect(vp.x).assertClose(72.75000000000001, 1e-9);
      expect(vp.y).assertClose(303.825, 1e-9);
      expect(vp.zoom).assertClose(0.815, 1e-9);
    });

    it('getViewportForBounds_zoom_clamped', 0, () => {
      // getViewportForBounds({x:10,y:10,width:5000,height:3000}, 1200, 800, 0.5, 4, 0)
      const vp = getViewportForBounds(
        { x: 10, y: 10, width: 5000, height: 3000 }, 1200, 800, 0.5, 4,
      );
      expect(vp.x).assertClose(-655, 1e-9);
      expect(vp.y).assertClose(-355, 1e-9);
      expect(vp.zoom).assertClose(0.5, 1e-9);
    });

    it('getViewportForBounds_per_side_padding', 0, () => {
      // per-side padding form: x = left+right = 60, y = top+bottom = 40.
      // zoom = min((400-60)/100, (200-40)/100) = 1.6; the bottom deficit
      // (-10) shifts the viewport up to keep the bottom padding honest.
      const pad: Padding = { top: 10, right: 20, bottom: 30, left: 40 };
      const vp = getViewportForBounds(
        { x: 0, y: 0, width: 100, height: 100 }, 400, 200, 0.1, 10, pad,
      );
      expect(vp.x).assertClose(120, 1e-9);
      expect(vp.y).assertClose(10, 1e-9);
      expect(vp.zoom).assertClose(1.6, 1e-9);
    });

    it('clampPosition_with_and_without_dimensions', 0, () => {
      const extent: CoordinateExtent = { minX: 0, minY: 0, maxX: 600, maxY: 600 };
      const p = clampPosition({ x: 590, y: -10 }, extent);
      expect(p.x).assertClose(590, 1e-9);
      expect(p.y).assertClose(0, 1e-9);

      // node size shrinks the allowed area: maxX - width, maxY - height
      const sized = clampPosition(
        { x: 590, y: 590 }, extent, { width: 50, height: 20 },
      );
      expect(sized.x).assertClose(550, 1e-9);
      expect(sized.y).assertClose(580, 1e-9);
    });

    it('constrainViewport_clamps_and_centers_like_d3_zoom', 0, () => {
      const large: CoordinateExtent = { minX: 0, minY: 0, maxX: 1000, maxY: 800 };
      const topLeft = constrainViewport({ x: 100, y: 50, zoom: 1 }, 400, 200, large);
      expect(topLeft.x).assertEqual(0);
      expect(topLeft.y).assertEqual(0);
      const bottomRight = constrainViewport({ x: -900, y: -900, zoom: 1 }, 400, 200, large);
      expect(bottomRight.x).assertEqual(-600);
      expect(bottomRight.y).assertEqual(-600);

      const small: CoordinateExtent = { minX: 0, minY: 0, maxX: 100, maxY: 100 };
      const centered = constrainViewport({ x: -500, y: 500, zoom: 1 }, 400, 200, small);
      expect(centered.x).assertEqual(150);
      expect(centered.y).assertEqual(50);
    });

    it('overlapping_area_zero_and_ceil', 0, () => {
      const a: Rect = { x: 0, y: 0, width: 10.5, height: 10.5 };
      const b: Rect = { x: 5, y: 5, width: 10, height: 10 };
      // 5.5 * 5.5 = 30.25 -> ceil
      expect(getRectsOverlappingArea(a.x, a.y, a.width, a.height, b.x, b.y, b.width, b.height))
        .assertClose(31, 1e-9);
      expect(getOverlappingArea(a, b)).assertClose(31, 1e-9);

      const far: Rect = { x: 100, y: 100, width: 5, height: 5 };
      expect(getOverlappingArea(a, far)).assertClose(0, 1e-9);
    });

    it('areSetsEqual', 0, () => {
      const s1 = new Set<string>();
      s1.add('a');
      s1.add('b');
      const s2 = new Set<string>();
      s2.add('b');
      s2.add('a');
      expect(areSetsEqual(s1, s2)).assertTrue();

      const s3 = new Set<string>();
      s3.add('a');
      s3.add('c');
      expect(areSetsEqual(s1, s3)).assertFalse();

      const s4 = new Set<string>();
      s4.add('a');
      expect(areSetsEqual(s1, s4)).assertFalse();
    });

    it('nodeHasDimensions_priority_chain', 0, () => {
      const bare: FlowNode<FlowNodeData> = {
        id: 'n', position: { x: 0, y: 0 }, data: {} as FlowNodeData,
      };
      expect(nodeHasDimensions(bare)).assertFalse();

      const sized: FlowNode<FlowNodeData> = {
        id: 'n', position: { x: 0, y: 0 }, width: 10, height: 5, data: {} as FlowNodeData,
      };
      expect(nodeHasDimensions(sized)).assertTrue();

      const initial: FlowNode<FlowNodeData> = {
        id: 'n', position: { x: 0, y: 0 }, initialWidth: 10, initialHeight: 5,
        data: {} as FlowNodeData,
      };
      expect(nodeHasDimensions(initial)).assertTrue();
    });
  });
}
