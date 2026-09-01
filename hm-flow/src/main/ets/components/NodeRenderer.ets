import { FlowStore, InternalNode } from 'hm-core';
import { NodeWrapper } from './NodeWrapper';

/** Renders all nodes inside the current viewport. */
@ComponentV2
export struct NodeRenderer {
  @Param store: FlowStore = new FlowStore();
  @Param nodeTypes: Record<string, WrappedBuilder<[InternalNode]>> = {};

  build() {
    Stack() {
      ForEach(
        this.store.visibleNodes,
        (node: InternalNode) => {
          NodeWrapper({ store: this.store, node, nodeTypes: this.nodeTypes })
        },
        (node: InternalNode) => node.id,
      )
    }
    .width('100%')
    .height('100%')
    // nodes sit above edges; only actual node content should be hit-tested
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
