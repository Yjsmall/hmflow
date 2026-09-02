import {
  EdgePathItem, FlowStore, InternalNode, Position,
} from 'hm-core';

@ComponentV2
export struct NodeToolbar {
  @Param store: FlowStore = new FlowStore();
  @Param node: InternalNode | undefined = undefined;
  @Param content: WrappedBuilder<[InternalNode]> | undefined = undefined;
  @Param toolbarPosition: Position = Position.Top;
  @Param toolbarOffset: number = 10;

  private screenLeft(): number {
    return (this.node?.positionAbsolute.x ?? 0) * this.store.renderTransform.zoom +
      this.store.renderTransform.x;
  }

  private screenTop(): number {
    return (this.node?.positionAbsolute.y ?? 0) * this.store.renderTransform.zoom +
      this.store.renderTransform.y;
  }

  private screenWidth(): number {
    return (this.node?.dimensionWidth ?? 0) * this.store.renderTransform.zoom;
  }

  private screenHeight(): number {
    return (this.node?.dimensionHeight ?? 0) * this.store.renderTransform.zoom;
  }

  private toolbarX(): number {
    switch (this.toolbarPosition) {
      case Position.Left:
        return this.screenLeft() - this.toolbarOffset;
      case Position.Right:
        return this.screenLeft() + this.screenWidth() + this.toolbarOffset;
      default:
        return this.screenLeft() + this.screenWidth() / 2;
    }
  }

  private toolbarY(): number {
    switch (this.toolbarPosition) {
      case Position.Top:
        return this.screenTop() - this.toolbarOffset;
      case Position.Bottom:
        return this.screenTop() + this.screenHeight() + this.toolbarOffset;
      default:
        return this.screenTop() + this.screenHeight() / 2;
    }
  }

  private translateX(): string {
    switch (this.toolbarPosition) {
      case Position.Left:
        return '-100%';
      case Position.Right:
        return '0%';
      default:
        return '-50%';
    }
  }

  private translateY(): string {
    switch (this.toolbarPosition) {
      case Position.Top:
        return '-100%';
      case Position.Bottom:
        return '0%';
      default:
        return '-50%';
    }
  }

  build() {
    Row() {
      if (this.node !== undefined && this.content !== undefined) {
        this.content.builder(this.node)
      }
    }
    .position({ x: this.toolbarX(), y: this.toolbarY() })
    .translate({ x: this.translateX(), y: this.translateY() })
    .padding(6)
    .backgroundColor('#ffffff')
    .border({ width: 1, color: '#d7d7dc' })
    .borderRadius(6)
    .shadow({ radius: 8, color: 'rgba(0, 0, 0, 0.14)', offsetY: 2 })
  }
}

@ComponentV2
export struct EdgeToolbar {
  @Param store: FlowStore = new FlowStore();
  @Param edge: EdgePathItem | undefined = undefined;
  @Param content: WrappedBuilder<[EdgePathItem]> | undefined = undefined;
  @Param offsetY: number = -10;

  build() {
    Row() {
      if (this.edge !== undefined && this.content !== undefined) {
        this.content.builder(this.edge)
      }
    }
    .position({
      x: (this.edge?.labelX ?? 0) * this.store.renderTransform.zoom +
        this.store.renderTransform.x,
      y: (this.edge?.labelY ?? 0) * this.store.renderTransform.zoom +
        this.store.renderTransform.y + this.offsetY,
    })
    .translate({ x: '-50%', y: '-100%' })
    .padding(6)
    .backgroundColor('#ffffff')
    .border({ width: 1, color: '#d7d7dc' })
    .borderRadius(6)
    .shadow({ radius: 8, color: 'rgba(0, 0, 0, 0.14)', offsetY: 2 })
  }
}

/** Screen-space portal counterpart: toolbars do not scale with the viewport. */
@ComponentV2
export struct ToolbarOverlay {
  @Param store: FlowStore = new FlowStore();
  @Param nodeContent: WrappedBuilder<[InternalNode]> | undefined = undefined;
  @Param edgeContent: WrappedBuilder<[EdgePathItem]> | undefined = undefined;
  @Param nodeToolbarPosition: Position = Position.Top;
  @Param nodeToolbarOffset: number = 10;

  @Computed
  get activeNode(): InternalNode | undefined {
    const selected = this.store.selectedNodes;
    return selected.length === 1 ? selected[0] : undefined;
  }

  @Computed
  get activeEdge(): EdgePathItem | undefined {
    const selected = this.store.edgePaths.filter(
      (edge: EdgePathItem) => edge.selected,
    );
    return selected.length === 1 ? selected[0] : undefined;
  }

  build() {
    Stack() {
      if (this.nodeContent !== undefined && this.activeNode !== undefined) {
        NodeToolbar({
          store: this.store,
          node: this.activeNode,
          content: this.nodeContent,
          toolbarPosition: this.nodeToolbarPosition,
          toolbarOffset: this.nodeToolbarOffset,
        })
      }
      if (this.edgeContent !== undefined && this.activeEdge !== undefined) {
        EdgeToolbar({
          store: this.store,
          edge: this.activeEdge,
          content: this.edgeContent,
        })
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
