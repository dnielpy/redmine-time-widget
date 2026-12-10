import SwiftUI
import WidgetKit

@main
struct RedmineTimeWidgetBundle: WidgetBundle {
    var body: some Widget {
        HoursWidget()
        SmallHoursWidget<IconsStyle>()
        SmallHoursWidget<PercentStyle>()
        SmallHoursWidget<CaptionsStyle>()
        SmallHoursWidget<ListStyle>()
        SmallHoursWidget<ConcentricStyle>()
    }
}
