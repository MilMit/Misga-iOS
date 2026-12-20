import IdentityLookup

final class MessageFilterExtension: ILMessageFilterExtension, ILMessageFilterQueryHandling {
    private let cache = (try? RuleStore()).map(FilterRulesCache.init)
    func handle(_ queryRequest: ILMessageFilterQueryRequest, context: ILMessageFilterExtensionContext,
                completion: @escaping (ILMessageFilterQueryResponse) -> Void) {
        let response = ILMessageFilterQueryResponse()
        let decision = cache?.current()?.evaluate(sender: queryRequest.sender ?? "", body: queryRequest.messageBody ?? "")
        switch decision?.action {
        case .junk: response.action = .junk
        case .promotion:
            if #available(iOS 14, *) { response.action = .promotion } else { response.action = .junk }
        case .transaction:
            if #available(iOS 14, *) { response.action = .transaction } else { response.action = .allow }
        default: response.action = .allow
        }
        completion(response)
    }
}
