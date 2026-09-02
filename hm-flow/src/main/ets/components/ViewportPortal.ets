import { FlowStore } from 'hm-core';

/**
 * Renders custom content in flow coordinates. Content follows the same
 * translation and zoom as nodes and edges.
 */
@ComponentV2
export struct ViewportPortal {
  @Param store: FlowStore = new FlowStore();
  @Param content: WrappedBuilder<[]> | undefined = undefined;

  build() {
    Stack() {
      Stack() {
        if (this.content !== undefined) {
          this.content.builder()
        }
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
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
