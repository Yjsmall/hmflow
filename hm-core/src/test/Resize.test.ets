import { describe, it, expect } from '@ohos/hypium';
import {
  CalculateNodeResizeParams, calculateNodeResize, ResizeDirection,
} from '../main/ets/utils/resize';

export default function resizeTest() {
  describe('resizeTest', () => {
    it('resizes_right_edge', 0, () => {
      const params: CalculateNodeResizeParams = {
        startRect: { x: 10, y: 20, width: 100, height: 50 },
        direction: ResizeDirection.Right,
        delta: { x: 30, y: 0 },
      };
      const rect = calculateNodeResize(params);
      expect(rect.x).assertEqual(10);
      expect(rect.width).assertEqual(130);
      expect(rect.height).assertEqual(50);
    });

    it('resizes_top_left_and_keeps_opposite_corner', 0, () => {
      const params: CalculateNodeResizeParams = {
        startRect: { x: 10, y: 20, width: 100, height: 50 },
        direction: ResizeDirection.TopLeft,
        delta: { x: 20, y: 10 },
      };
      const rect = calculateNodeResize(params);
      expect(rect.x).assertEqual(30);
      expect(rect.y).assertEqual(30);
      expect(rect.width).assertEqual(80);
      expect(rect.height).assertEqual(40);
      expect(rect.x + rect.width).assertEqual(110);
      expect(rect.y + rect.height).assertEqual(70);
    });

    it('clamps_minimum_size', 0, () => {
      const params: CalculateNodeResizeParams = {
        startRect: { x: 0, y: 0, width: 100, height: 50 },
        direction: ResizeDirection.Left,
        delta: { x: 200, y: 0 },
        minWidth: 20,
      };
      const rect = calculateNodeResize(params);
      expect(rect.x).assertEqual(80);
      expect(rect.width).assertEqual(20);
    });

    it('keeps_aspect_ratio_from_corner', 0, () => {
      const params: CalculateNodeResizeParams = {
        startRect: { x: 0, y: 0, width: 100, height: 50 },
        direction: ResizeDirection.BottomRight,
        delta: { x: 40, y: 5 },
        keepAspectRatio: true,
      };
      const rect = calculateNodeResize(params);
      expect(rect.width).assertClose(140, 1e-9);
      expect(rect.height).assertClose(70, 1e-9);
    });

    it('keeps_smaller_corner_shrink_when_aspect_ratio_is_locked', 0, () => {
      const rect = calculateNodeResize({
        startRect: { x: 0, y: 0, width: 100, height: 50 },
        direction: ResizeDirection.BottomRight,
        delta: { x: -20, y: -30 },
        keepAspectRatio: true,
      });
      expect(rect.width).assertClose(80, 1e-9);
      expect(rect.height).assertClose(40, 1e-9);
    });

    it('keeps_aspect_ratio_from_side_using_node_origin', 0, () => {
      const params: CalculateNodeResizeParams = {
        startRect: { x: 0, y: 0, width: 100, height: 50 },
        direction: ResizeDirection.Right,
        delta: { x: 20, y: 0 },
        keepAspectRatio: true,
      };
      const rect = calculateNodeResize(params);
      expect(rect.width).assertClose(120, 1e-9);
      expect(rect.height).assertClose(60, 1e-9);
      expect(rect.y).assertClose(0, 1e-9);
    });

    it('keeps_aspect_ratio_centered_for_center_origin', 0, () => {
      const rect = calculateNodeResize({
        startRect: { x: 50, y: 25, width: 100, height: 50 },
        direction: ResizeDirection.Right,
        delta: { x: 20, y: 0 },
        keepAspectRatio: true,
        origin: { x: 0.5, y: 0.5 },
      });
      expect(rect.width).assertClose(120, 1e-9);
      expect(rect.height).assertClose(60, 1e-9);
      expect(rect.x).assertClose(60, 1e-9);
      expect(rect.y).assertClose(30, 1e-9);
    });

    it('clamps_resize_to_coordinate_extent', 0, () => {
      const rect = calculateNodeResize({
        startRect: { x: 20, y: 10, width: 50, height: 30 },
        direction: ResizeDirection.BottomRight,
        delta: { x: 200, y: 100 },
        extent: { minX: 0, minY: 0, maxX: 120, maxY: 80 },
      });
      expect(rect.x).assertEqual(20);
      expect(rect.y).assertEqual(10);
      expect(rect.width).assertEqual(100);
      expect(rect.height).assertEqual(70);
    });

    it('clamps_top_left_resize_to_coordinate_extent', 0, () => {
      const rect = calculateNodeResize({
        startRect: { x: 20, y: 10, width: 50, height: 30 },
        direction: ResizeDirection.TopLeft,
        delta: { x: -100, y: -100 },
        extent: { minX: 0, minY: 0, maxX: 120, maxY: 80 },
      });
      expect(rect.x).assertEqual(0);
      expect(rect.y).assertEqual(0);
      expect(rect.width).assertEqual(70);
      expect(rect.height).assertEqual(40);
    });
  });
}
