import { EdgePathItem, FlowStore, InternalNode } from 'hm-core';
import { EdgeReconnectRenderer } from './EdgeRenderer';
import { FlowElementsRenderer } from './FlowElementsRenderer';
import { ConnectionLineComponent } from './ConnectionLineComponent';
import { NodeResizerRenderer } from './NodeResizer';

/**
 * The viewport: applies the store's transform to the flow content.
 *
 * Transform order is guaranteed by nesting instead of relying on ArkUI's
 * intra-component transform order:
 * - outer Stack: .offset(t.x, t.y)   (translate)
 * - inner Stack: .scale(zoom, center (0,0))
 * so screen = flow * zoom + t, matching d3's translate-then-scale semantics.
 */
@ComponentV2
export struct ViewportComponent {
  @Param store: FlowStore = new FlowStore();
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};
  @Param edgeTypes: Record<string, WrappedBuilder<[EdgePathItem]>> = {};
  @Param showNodeResizer: boolean = false;
  @Param nodeResizeMinWidth: number = 40;
  @Param nodeResizeMinHeight: number = 24;
  @Param nodeResizeMaxWidth: number = Number.MAX_VALUE;
  @Param nodeResizeMaxHeight: number = Number.MAX_VALUE;
  @Param nodeResizeKeepAspectRatio: boolean = false;

  build() {
    Stack() {
      Stack() {
        FlowElementsRenderer({
          store: this.store,
          nodeTypes: this.nodeTypes,
          edgeTypes: this.edgeTypes,
        })
        EdgeReconnectRenderer({ store: this.store })
        NodeResizerRenderer({
          store: this.store,
          resizerEnabled: this.showNodeResizer,
          minWidth: this.nodeResizeMinWidth,
          minHeight: this.nodeResizeMinHeight,
          maxWidth: this.nodeResizeMaxWidth,
          maxHeight: this.nodeResizeMaxHeight,
          keepAspectRatio: this.nodeResizeKeepAspectRatio,
        })
        ConnectionLineComponent({ store: this.store })
      }
      .width('100%')
      .height('100%')
      .scale({
        x: this.store.renderTransform.zoom,
        y: this.store.renderTransform.zoom,
        centerX: 0,
        centerY: 0,
      })
    }
    .offset({ x: this.store.renderTransform.x, y: this.store.renderTransform.y })
    .width('100%')
    .height('100%')
    .clip(true)
  }
}
