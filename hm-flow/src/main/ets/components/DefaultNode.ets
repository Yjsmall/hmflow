import {
  FlowNodeData, FlowStore, HandleType, InternalNode, Position,
} from 'hm-core';
import { HandleComponent } from './HandleComponent';

/** Conventional data shape for the built-in default node. */
export interface LabelNodeData extends FlowNodeData {
  label?: string;
}

enum BuiltInNodeKind {
  Default,
  Input,
  Output,
  Group,
}

@ComponentV2
struct BuiltInNodeFrame {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;
  @Param kind: BuiltInNodeKind = BuiltInNodeKind.Default;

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

  private showsTarget(): boolean {
    return this.kind === BuiltInNodeKind.Default || this.kind === BuiltInNodeKind.Output;
  }

  private showsSource(): boolean {
    return this.kind === BuiltInNodeKind.Default || this.kind === BuiltInNodeKind.Input;
  }

  private isGroup(): boolean {
    return this.kind === BuiltInNodeKind.Group;
  }

  build() {
    Stack() {
      Column() {
        if (!this.isGroup()) {
          Text(this.label())
            .fontSize(12)
            .fontColor('#1a1a1a')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width(this.nodeWidth())
      .height(this.nodeHeight())
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.isGroup() ? '#40f0f0f0' :
        (this.node?.selected ?? false ? '#eef4ff' : '#ffffff'))
      .border({
        width: 1,
        color: this.node?.selected ?? false ? '#1a73e8' : '#c4c4c4',
        radius: 4,
      })

      if (this.node !== undefined && this.node.connectable && this.showsTarget()) {
        HandleComponent({
          store: this.store,
          nodeId: this.node.id,
          type: HandleType.Target,
          handlePosition: this.node.targetPosition ?? Position.Top,
          nodeWidth: this.nodeWidth(),
          nodeHeight: this.nodeHeight(),
        })
      }
      if (this.node !== undefined && this.node.connectable && this.showsSource()) {
        HandleComponent({
          store: this.store,
          nodeId: this.node.id,
          type: HandleType.Source,
          handlePosition: this.node.sourcePosition ?? Position.Bottom,
          nodeWidth: this.nodeWidth(),
          nodeHeight: this.nodeHeight(),
        })
      }
    }
    .width(this.nodeWidth())
    .height(this.nodeHeight())
  }
}

/** Built-in default node with target and source handles. */
@ComponentV2
export struct DefaultNode {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;

  build() {
    BuiltInNodeFrame({ store: this.store, node: this.node, kind: BuiltInNodeKind.Default })
  }
}

/** Built-in input node with a source handle only. */
@ComponentV2
export struct InputNode {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;

  build() {
    BuiltInNodeFrame({ store: this.store, node: this.node, kind: BuiltInNodeKind.Input })
  }
}

/** Built-in output node with a target handle only. */
@ComponentV2
export struct OutputNode {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;

  build() {
    BuiltInNodeFrame({ store: this.store, node: this.node, kind: BuiltInNodeKind.Output })
  }
}

/** Built-in group node: a translucent container without label or handles. */
@ComponentV2
export struct GroupNode {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;

  build() {
    BuiltInNodeFrame({ store: this.store, node: this.node, kind: BuiltInNodeKind.Group })
  }
}
