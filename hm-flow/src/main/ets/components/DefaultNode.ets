import {
  FlowNodeData, FlowStore, HandleType, InternalNode, Position,
} from 'hm-core';
import { HandleComponent } from './HandleComponent';

/** Conventional data shape for the built-in default node. */
export interface LabelNodeData extends FlowNodeData {
  label?: string;
}

/**
 * Built-in node: a bordered box with a label, a target handle on the left
 * and a source handle on the right (mirrors React Flow's default node).
 */
@ComponentV2
export struct DefaultNode {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;

  private nodeWidth(): number {
    const node = this.node;
    if (node === undefined) {
      return 150;
    }
    const w = node.dimensionWidth;
    return w > 0 ? w : 150;
  }

  private nodeHeight(): number {
    const node = this.node;
    if (node === undefined) {
      return 40;
    }
    const h = node.dimensionHeight;
    return h > 0 ? h : 40;
  }

  private label(): string {
    if (this.node === undefined) {
      return '';
    }
    return (this.node.userNode.data as LabelNodeData).label ?? this.node.id;
  }

  build() {
    Stack() {
      Column() {
        Text(this.label())
          .fontSize(12)
          .fontColor('#1a1a1a')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width(this.nodeWidth())
      .height(this.nodeHeight())
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.node?.selected ?? false ? '#eef4ff' : '#ffffff')
      .border({
        width: 1,
        color: this.node?.selected ?? false ? '#1a73e8' : '#c4c4c4',
        radius: 4,
      })

      if (this.node !== undefined && this.node.connectable) {
        HandleComponent({
          store: this.store,
          nodeId: this.node.id,
          type: HandleType.Target,
          handlePosition: Position.Left,
          nodeWidth: this.nodeWidth(),
          nodeHeight: this.nodeHeight(),
        })
        HandleComponent({
          store: this.store,
          nodeId: this.node.id,
          type: HandleType.Source,
          handlePosition: Position.Right,
          nodeWidth: this.nodeWidth(),
          nodeHeight: this.nodeHeight(),
        })
      }
    }
    .width(this.nodeWidth())
    .height(this.nodeHeight())
  }
}
