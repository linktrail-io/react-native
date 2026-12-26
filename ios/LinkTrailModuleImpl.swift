import Foundation
import LinkTrailSDK

/// Swift half of the LinkTrail TurboModule. The ObjC++ module (LinkTrailModule.mm)
/// cannot call the Swift-only LinkTrailSDK directly, so this class exposes an
/// @objc surface with dictionary payloads and closure-based promises.
@objc(LinkTrailModuleImpl)
public final class LinkTrailModuleImpl: NSObject {

  /// This package's version, sent in the `X-LinkTrail-SDK` header. Kept equal to package.json by a test.
  static let wrapperVersion = "0.3.0"

  public typealias Resolve = (Any?) -> Void
  /// `(code, message, userInfo)`; `userInfo` carries `statusCode`/`body` for `server` errors and
  /// `reason` for `invalidEvent` errors.
  public typealias Reject = (String, String, NSDictionary?) -> Void

  /// Event sinks wired up by the ObjC++ module to the codegen emitters.
  @objc public var onLink: ((NSDictionary) -> Void)?
  @objc public var onAttribution: ((NSDictionary) -> Void)?
  @objc public var onError: ((NSDictionary) -> Void)?

  private var sdk: LinkTrailSDK.LinkTrail? { LinkTrailSDK.LinkTrail.shared }

  // MARK: - Configuration

  @objc public func configure(
    _ apiKey: String,
    options: NSDictionary?,
    resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    // Before configure, so the very first request already reports the wrapper:
    // `X-LinkTrail-SDK: react-native/<package.json version>`.
    LinkTrailSDK.LinkTrail.setSDKIdentifier(platform: "react-native", version: Self.wrapperVersion)
    do {
      let sdk = try LinkTrailSDK.LinkTrail.configure(apiKey: apiKey, options: Self.parseOptions(options))
      sdk.onAttribution { [weak self] attribution in
        self?.onAttribution?(Self.attributionDict(attribution))
      }
      // Native `onLink` is registered only once a JS listener exists (startLinkDelivery), so a
      // saved deferred link stays saved natively until JS can actually receive it.
      if linkDeliveryStarted { registerOnLink(sdk) }
      sdk.onError { [weak self] error in
        self?.onError?(Self.errorPayload(error) as NSDictionary)
      }
      resolve(nil)
    } catch {
      Self.reject(reject, error)
    }
  }

  /// Called by JS when the first `onLink` listener subscribes. Registers the native `onLink`
  /// now (and on every later `configure`), so the native SDK hands over its saved deferred link
  /// only when there is a JS listener to receive it.
  @objc public func startLinkDelivery() {
    linkDeliveryStarted = true
    if let sdk { registerOnLink(sdk) }
  }

  /// The embedded native LinkTrail iOS SDK version, e.g. `"0.3.0"`.
  @objc public func nativeSdkVersion() -> String {
    LinkTrailSDK.LinkTrail.version
  }

  private var linkDeliveryStarted = false

  private func registerOnLink(_ sdk: LinkTrailSDK.LinkTrail) {
    sdk.onLink { [weak self] link, source in
      self?.onLink?([
        "link": Self.deepLinkDict(link),
        "source": Self.sourceName(source),
      ])
    }
  }

  // MARK: - Install / events

  @objc public func trackInstall(
    _ force: Bool,
    resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    guard let sdk = requireSDK(reject) else { return }
    Task {
      do {
        resolve(Self.attributionDict(try await sdk.trackInstall(force: force)))
      } catch {
        Self.reject(reject, error)
      }
    }
  }

  @objc public func trackInstallWithClickToken(
    _ clickToken: String,
    force: Bool,
    resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    guard let sdk = requireSDK(reject) else { return }
    Task {
      do {
        resolve(Self.attributionDict(try await sdk.trackInstall(clickToken: clickToken, force: force)))
      } catch {
        Self.reject(reject, error)
      }
    }
  }

  @objc public func trackEvent(
    _ name: String,
    value: NSNumber?,
    currency: String?,
    resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    guard let sdk = requireSDK(reject) else { return }
    Task {
      do {
        let result = try await sdk.trackEvent(name: name, value: value?.doubleValue, currency: currency)
        var dict: [String: Any] = ["attributed": result.attributed]
        if let id = result.id { dict["id"] = id }
        resolve(dict)
      } catch {
        Self.reject(reject, error)
      }
    }
  }

  // MARK: - Deep linking

  @objc public func handleDeepLink(
    _ urlString: String,
    resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    guard let sdk = requireSDK(reject) else { return }
    guard let url = URL(string: urlString) else {
      resolve(nil) // unparseable → not a LinkTrail link
      return
    }
    Task {
      do {
        resolve(Self.deepLinkDict(try await sdk.handleDeepLink(url)))
      } catch LinkTrailError.notALinkTrailURL {
        resolve(nil)
      } catch {
        Self.reject(reject, error)
      }
    }
  }

  @objc public func getLastAttribution(_ resolve: @escaping Resolve) {
    resolve(sdk?.lastAttribution.map(Self.attributionDict))
  }

  @objc public func getLastDeepLink(_ resolve: @escaping Resolve) {
    resolve(sdk?.lastDeepLink.map(Self.deepLinkDict))
  }

  // MARK: - ATT / SKAdNetwork

  @objc public func requestTrackingAuthorization(
    _ resolve: @escaping Resolve,
    reject: @escaping Reject
  ) {
    guard let sdk = requireSDK(reject) else { return }
    Task {
      resolve(await sdk.requestTrackingAuthorization())
    }
  }

  @objc public func registerForSKAdAttribution() {
    sdk?.registerForSKAdAttribution()
  }

  @objc public func updateConversionValue(_ value: Int, coarseValue: String?) {
    let coarse = coarseValue.flatMap(LinkTrailCoarseConversionValue.init(rawValue:))
    sdk?.updateConversionValue(value, coarseValue: coarse)
  }

  // MARK: - Consent

  @objc public func setConsent(_ granted: Bool) {
    sdk?.setConsent(granted)
  }

  // MARK: - Testing

  @objc public func resetForTesting() {
    LinkTrailSDK.LinkTrail.resetForTesting()
  }

  // MARK: - Helpers

  private func requireSDK(_ reject: Reject) -> LinkTrailSDK.LinkTrail? {
    guard let sdk else {
      reject("notConfigured", "LinkTrail is not configured. Call LinkTrail.configure(apiKey) first.", nil)
      return nil
    }
    return sdk
  }

  private static func parseOptions(_ dict: NSDictionary?) -> LinkTrailOptions {
    guard let dict else { return LinkTrailOptions() }
    let defaults = LinkTrailOptions()

    let defaultRetry = LinkTrailRetryPolicy.default
    var retryPolicy = defaultRetry
    if let retry = dict["retryPolicy"] as? NSDictionary {
      retryPolicy = LinkTrailRetryPolicy(
        maxAttempts: (retry["maxAttempts"] as? NSNumber)?.intValue ?? defaultRetry.maxAttempts,
        baseDelay: (retry["baseDelayMillis"] as? NSNumber).map { $0.doubleValue / 1000 } ?? defaultRetry.baseDelay,
        maxDelay: (retry["maxDelayMillis"] as? NSNumber).map { $0.doubleValue / 1000 } ?? defaultRetry.maxDelay
      )
    }

    return LinkTrailOptions(
      logEnabled: (dict["logEnabled"] as? NSNumber)?.boolValue ?? defaults.logEnabled,
      logLevel: logLevel(dict["logLevel"] as? String) ?? defaults.logLevel,
      requestTimeout: (dict["requestTimeoutMillis"] as? NSNumber).map { $0.doubleValue / 1000 } ?? defaults.requestTimeout,
      retryPolicy: retryPolicy,
      linkDomains: (dict["linkDomains"] as? [Any])?.compactMap { $0 as? String } ?? defaults.linkDomains,
      autoTrackInstall: (dict["autoTrackInstall"] as? NSNumber)?.boolValue ?? defaults.autoTrackInstall,
      clickTokenSource: clickTokenSource(dict["clickTokenSource"] as? String) ?? defaults.clickTokenSource,
      requireConsent: (dict["requireConsent"] as? NSNumber)?.boolValue ?? defaults.requireConsent,
      autoTrackAppOpen: (dict["autoTrackAppOpen"] as? NSNumber)?.boolValue ?? defaults.autoTrackAppOpen
    )
  }

  private static func clickTokenSource(_ name: String?) -> LinkTrailClickTokenSource? {
    switch name {
    case "pasteButton": return .pasteButton
    case "automatic": return .automatic
    case "none": return LinkTrailClickTokenSource.none
    default: return nil
    }
  }

  private static func logLevel(_ name: String?) -> LinkTrailLogLevel? {
    switch name {
    case "debug": return .debug
    case "info": return .info
    case "warning": return .warning
    case "error": return .error
    case "none": return LinkTrailLogLevel.none
    default: return nil
    }
  }

  private static func sourceName(_ source: LinkTrailLinkSource) -> String {
    switch source {
    case .deferred: return "deferred"
    case .reengagement: return "reengagement"
    @unknown default: return "reengagement"
    }
  }

  private static func attributionDict(_ attribution: LinkTrailAttribution) -> NSDictionary {
    var dict: [String: Any] = ["attributed": attribution.attributed]
    if let id = attribution.id { dict["id"] = id }
    if let deepLink = attribution.deepLink { dict["deepLink"] = deepLinkDict(deepLink) }
    return dict as NSDictionary
  }

  private static func deepLinkDict(_ link: LinkTrailDeepLink) -> NSDictionary {
    var dict: [String: Any] = [
      "path": link.path,
      "hasRoutableDestination": link.hasRoutableDestination,
    ]
    if let slug = link.slug { dict["slug"] = slug }
    if let url = link.url { dict["url"] = url }
    if let deepLinkPath = link.deepLinkPath { dict["deepLinkPath"] = deepLinkPath }
    if let iosURL = link.iosURL { dict["iosUrl"] = iosURL }
    if let androidURL = link.androidURL { dict["androidUrl"] = androidURL }
    if let fallbackURL = link.fallbackURL { dict["fallbackUrl"] = fallbackURL }
    if let campaign = link.campaign { dict["campaign"] = campaign }
    if let channel = link.channel { dict["channel"] = channel }
    if let utm = link.utm { dict["utm"] = utm }
    if let customData = link.customData { dict["customData"] = customData }
    return dict as NSDictionary
  }

  /// camelCase codes matching the native `LinkTrailError` case names (wrapper-parity 0.1.1).
  static func errorCode(_ error: Error) -> String {
    guard let error = error as? LinkTrailError else { return "unknown" }
    switch error {
    case .invalidURL: return "invalidUrl"
    case .transport: return "transport"
    case .server: return "server"
    case .decoding: return "decoding"
    case .emptyResponse: return "emptyResponse"
    case .notALinkTrailURL: return "notALinkTrailUrl"
    case .missingAPIKey: return "missingApiKey"
    case .invalidAPIKey: return "invalidApiKey"
    case .invalidEvent: return "invalidEvent"
    @unknown default: return "unknown"
    }
  }

  /// `code`, the native message unchanged, `statusCode`/`body` for `server` errors and `reason`
  /// for `invalidEvent` errors.
  static func errorPayload(_ error: Error) -> [String: Any] {
    var payload: [String: Any] = [
      "code": errorCode(error),
      "message": error.localizedDescription,
    ]
    payload.merge(errorUserInfo(error)) { _, new in new }
    return payload
  }

  static func errorUserInfo(_ error: Error) -> [String: Any] {
    switch error as? LinkTrailError {
    case let .server(statusCode, body)?:
      var info: [String: Any] = ["statusCode": statusCode]
      if let body { info["body"] = body }
      return info
    case let .invalidEvent(reason)?:
      return ["reason": reason]
    default:
      return [:]
    }
  }

  private static func reject(_ reject: Reject, _ error: Error) {
    let info = errorUserInfo(error)
    reject(errorCode(error), error.localizedDescription, info.isEmpty ? nil : info as NSDictionary)
  }
}
