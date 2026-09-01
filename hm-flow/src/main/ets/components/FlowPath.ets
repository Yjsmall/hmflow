/**
 * Path wrapper for flow-space SVG commands.
 *
 * ArkUI Path.commands uses physical px while HmFlow coordinates use vp.
 * Scaling around the top-left keeps path geometry aligned with nodes on
 * devices of every pixel density.
 */
@ComponentV2
export struct FlowPath {
  @Param commands: string = '';
  @Param strokeColor: string = '#b1b1b7';
  @Param pathStrokeWidth: number = 1.5;

  private pathScale(): number {
    return this.getUIContext().vp2px(1);
  }

  build() {
    Path()
      .commands(this.commands)
      .width('100%')
      .height('100%')
      .scale({ x: this.pathScale(), y: this.pathScale(), centerX: 0, centerY: 0 })
      .stroke(this.strokeColor)
      .strokeWidth(this.pathStrokeWidth)
      .fillOpacity(0)
      .strokeLineCap(LineCapStyle.Round)
      .hitTestBehavior(HitTestMode.None)
  }
}
