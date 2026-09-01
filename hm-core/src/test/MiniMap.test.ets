import { describe, it, expect } from '@ohos/hypium';
import {
  flowPointToMiniMap, flowRectToMiniMap, getMiniMapTransform,
  getViewportRect, miniMapPointToFlow,
} from '../main/ets/utils/minimap';

export default function miniMapTest() {
  describe('miniMapTest', () => {
    it('viewport_transform_to_flow_rect', 0, () => {
      const rect = getViewportRect({ x: 100, y: 50, zoom: 2 }, 390, 844);
      expect(rect.x).assertClose(-50, 1e-9);
      expect(rect.y).assertClose(-25, 1e-9);
      expect(rect.width).assertClose(195, 1e-9);
      expect(rect.height).assertClose(422, 1e-9);
    });

    it('fits_bounds_with_uniform_scale', 0, () => {
      const transform = getMiniMapTransform(
        { x: 0, y: 0, width: 200, height: 100 },
        180,
        120,
        10,
      );
      expect(transform.scale).assertClose(0.8, 1e-9);
      expect(transform.offsetX).assertClose(10, 1e-9);
      // 20vp top offset: 10 padding + 10 letterbox
      expect(transform.offsetY).assertClose(20, 1e-9);
    });

    it('point_mapping_roundtrip', 0, () => {
      const transform = getMiniMapTransform(
        { x: -100, y: 50, width: 400, height: 200 },
        200,
        120,
        10,
      );
      const mapped = flowPointToMiniMap({ x: 75, y: 125 }, transform);
      const restored = miniMapPointToFlow(mapped, transform);
      expect(restored.x).assertClose(75, 1e-9);
      expect(restored.y).assertClose(125, 1e-9);
    });

    it('maps_flow_rect', 0, () => {
      const transform = getMiniMapTransform(
        { x: 0, y: 0, width: 100, height: 100 },
        120,
        120,
        10,
      );
      const rect = flowRectToMiniMap({ x: 20, y: 30, width: 40, height: 10 }, transform);
      expect(rect.x).assertClose(30, 1e-9);
      expect(rect.y).assertClose(40, 1e-9);
      expect(rect.width).assertClose(40, 1e-9);
      expect(rect.height).assertClose(10, 1e-9);
    });
  });
}
