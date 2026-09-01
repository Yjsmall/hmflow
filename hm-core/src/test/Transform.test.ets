import { describe, it, expect } from '@ohos/hypium';
import {
  calcAutoPan, pointToRendererPoint, rendererPointToPoint, getViewportForBounds, snapPosition,
} from '../main/ets/utils/transform';
import { Dimensions, Transform } from '../main/ets/types/general';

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
  });
}
