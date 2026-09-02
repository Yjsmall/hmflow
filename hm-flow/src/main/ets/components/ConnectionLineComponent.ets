import {
  ConnectionLineType, FlowStore, getBezierPath, getSimpleBezierPath,
  getSmoothStepPath, getStraightPath, oppositePosition,
} from 'hm-core';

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
    const targetPosition = oppositePosition(c.fromPosition);
    switch (this.store.connectionLineType) {
      case ConnectionLineType.Straight:
        return getStraightPath({
          sourceX: c.fromX, sourceY: c.fromY, targetX: c.toX, targetY: c.toY,
        }).d;
      case ConnectionLineType.Step:
        return getSmoothStepPath({
          sourceX: c.fromX, sourceY: c.fromY, sourcePosition: c.fromPosition,
          targetX: c.toX, targetY: c.toY, targetPosition, borderRadius: 0,
        }).d;
      case ConnectionLineType.SmoothStep:
        return getSmoothStepPath({
          sourceX: c.fromX, sourceY: c.fromY, sourcePosition: c.fromPosition,
          targetX: c.toX, targetY: c.toY, targetPosition,
        }).d;
      case ConnectionLineType.SimpleBezier:
        return getSimpleBezierPath({
          sourceX: c.fromX, sourceY: c.fromY, sourcePosition: c.fromPosition,
          targetX: c.toX, targetY: c.toY, targetPosition,
        }).d;
      default:
        return getBezierPath({
          sourceX: c.fromX, sourceY: c.fromY, sourcePosition: c.fromPosition,
          targetX: c.toX, targetY: c.toY, targetPosition,
        }).d;
    }
  }

  private strokeColor(): string {
    const configured = this.store.connectionLineStyle?.strokeColor;
    if (configured !== undefined) {
      return configured;
    }
    const valid = this.store.connection.isValid;
    if (valid === true) {
      return '#1a73e8';
    }
    if (valid === false) {
      return '#d93025';
    }
    return '#9aa0a6';
  }

  private strokeDashArray(): number[] {
    const dashLength = this.store.connectionLineStyle?.dashLength;
    if (dashLength === undefined) {
      return [];
    }
    return [dashLength, this.store.connectionLineStyle?.dashGap ?? dashLength];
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
          .strokeWidth(this.store.connectionLineStyle?.strokeWidth ?? 1.5)
          .strokeDashArray(this.strokeDashArray())
          .fillOpacity(0)
          .strokeLineCap(LineCapStyle.Round)
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }
}
