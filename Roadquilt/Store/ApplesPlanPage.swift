import StoreKit
import SwiftUI

extension View {
    /// Apple's page for the plan, over this one.
    @ViewBuilder
    func applesPlanPage(_ page: Binding<PlanPage>, group: String) -> some View {
        #if DEBUG
        let comes = !Demo.hasNoPlanPage
        #else
        let comes = true
        #endif
        if comes { manageSubscriptionsSheet(isPresented: page.isOpen, subscriptionGroupID: group) } else { self }
    }
}
