import { FlowStore, getBezierPath, oppositePosition } from 'hm-core';

/**
 * The live connection line shown while dragging from a handle.
 * Rendered in flow coordinates inside the viewport.
 */
@ComponentV2
export struct ConnectionLineComponent {
  @Param store: FlowStore = new FlowStore();

  private pathScale(): number {
    return this.getUIContext().vp2px(1);
  }

  private connectionPath(): string {
    const c = this.store.connection;
    const result = getBezierPath({
      sourceX: c.fromX,
      sourceY: c.fromY,
      sourcePosition: c.fromPosition,
      targetX: c.toX,
      targetY: c.toY,
      targetPosition: oppositePosition(c.fromPosition),
    });
    return result.d;
  }

  private strokeColor(): string {
    const valid = this.store.connection.isValid;
    if (valid === true) {
      return '#1a73e8';
    }
    if (valid === false) {
      return '#d93025';
    }
    return '#9aa0a6';
  }

  build() {
    Stack() {
      if (this.store.connection.inProgress) {
        Path()
          .commands(this.connectionPath())
          .width('100%')
          .height('100%')
          .scale({ x: this.pathScale(), y: this.pathScale(), centerX: 0, centerY: 0 })
          .stroke(this.strokeColor())
          .strokeWidth(1.5)
          .fillOpacity(0)
          .strokeLineCap(LineCapStyle.Round)
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }
}
