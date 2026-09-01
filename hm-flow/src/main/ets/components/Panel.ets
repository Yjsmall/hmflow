/** Positions screen-space content above the flow viewport. */
export enum PanelPosition {
  TopLeft = 'top-left',
  TopCenter = 'top-center',
  TopRight = 'top-right',
  CenterLeft = 'center-left',
  Center = 'center',
  CenterRight = 'center-right',
  BottomLeft = 'bottom-left',
  BottomCenter = 'bottom-center',
  BottomRight = 'bottom-right',
}

@ComponentV2
export struct FlowPanel {
  @Param content: WrappedBuilder<[]> | undefined = undefined;
  @Param panelPosition: PanelPosition = PanelPosition.TopLeft;
  @Param panelPadding: number = 12;

  private alignment(): Alignment {
    switch (this.panelPosition) {
      case PanelPosition.TopCenter:
        return Alignment.Top;
      case PanelPosition.TopRight:
        return Alignment.TopEnd;
      case PanelPosition.CenterLeft:
        return Alignment.Start;
      case PanelPosition.Center:
        return Alignment.Center;
      case PanelPosition.CenterRight:
        return Alignment.End;
      case PanelPosition.BottomLeft:
        return Alignment.BottomStart;
      case PanelPosition.BottomCenter:
        return Alignment.Bottom;
      case PanelPosition.BottomRight:
        return Alignment.BottomEnd;
      default:
        return Alignment.TopStart;
    }
  }

  build() {
    Stack({ alignContent: this.alignment() }) {
      Row() {
        if (this.content !== undefined) {
          this.content.builder()
        }
      }
      .margin(this.panelPadding)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
