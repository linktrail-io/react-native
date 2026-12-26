import type { LinkTrailErrorInfo } from './errors';

/**
 * The deep-link payload the SDK routes on. Returned by install attribution
 * (deferred deep linking), re-engagement opens, and link resolution.
 */
export interface LinkTrailDeepLink {
  /** The link's short slug. */
  slug?: string;
  /** The canonical public URL of the link. */
  url?: string;
  /** The in-app destination path, e.g. `/products/42`. */
  deepLinkPath?: string;
  iosUrl?: string;
  androidUrl?: string;
  fallbackUrl?: string;
  campaign?: string;
  channel?: string;
  /** UTM parameters carried by the link. */
  utm?: Record<string, string>;
  /**
   * Arbitrary key/value payload configured on the link. Values are always
   * strings: scalars arrive as text (`42`, `true`), and nested objects or
   * arrays arrive as compact JSON strings (`'{"a":1}'`) — `JSON.parse` them
   * if you need the structure. Same on iOS and Android.
   */
  customData?: Record<string, string>;
  /** The destination path to route to, defaulting to `/` when none is set. */
  path: string;
  /** Whether this link points at a specific destination (not the app root). */
  hasRoutableDestination: boolean;
}

/** Where a delivered deep link came from. */
export type LinkTrailLinkSource = 'deferred' | 'reengagement';

/** The result of recording an install or open and attributing it. */
export interface LinkTrailAttribution {
  /** Server-side event id for this install/open. */
  id?: number;
  /** Whether the event was matched to a click. */
  attributed: boolean;
  /** The resolved deep link to route on, when attributed. */
  deepLink?: LinkTrailDeepLink;
}

/** The acknowledgement returned when recording a custom event. */
export interface LinkTrailEventResult {
  id?: number;
  attributed: boolean;
}

/**
 * An error reported by the native SDK via the `onError` callback: `code`
 * (camelCase), the native `message`, `statusCode`/`body` for `server` errors
 * and `reason` for `invalidEvent` errors.
 */
export type LinkTrailErrorEvent = LinkTrailErrorInfo;

/** Severity levels for SDK logging, from most to least verbose. */
export type LinkTrailLogLevel = 'debug' | 'info' | 'warning' | 'error' | 'none';

/** Retry behavior for transient network failures (timeouts, 5xx, 429). */
export interface LinkTrailRetryPolicy {
  /** Total attempts including the first try (1 = no retry). Default 3. */
  maxAttempts?: number;
  /** Base delay for exponential backoff, in milliseconds. Default 500. */
  baseDelayMillis?: number;
  /** Upper bound on any single backoff delay, in milliseconds. Default 8000. */
  maxDelayMillis?: number;
}

/** Configuration for `LinkTrail.configure(...)`. */
export interface LinkTrailOptions {
  /** Master switch for native SDK logging. Default `false`. */
  logEnabled?: boolean;
  /** Minimum severity to emit when logging is enabled. Default `'info'`. */
  logLevel?: LinkTrailLogLevel;
  /** Per-request network timeout, in milliseconds. Default 15000. */
  requestTimeoutMillis?: number;
  /** Retry policy applied to transient network failures. */
  retryPolicy?: LinkTrailRetryPolicy;
  /**
   * Your custom link domains (e.g. `['go.acme.com']`). The SDK claims only
   * `https` links on `linktrail.io`, `lktr.cc` or one of these hosts (or a
   * subdomain of any). Any other URL (`mailto:`, OAuth callbacks,
   * `myapp://settings`) is ignored: `handleDeepLink` resolves `null`, with no
   * network call and no `onError`. **Custom link domains must be listed here.**
   * Custom-scheme LinkTrail links (`myapp://slug`) are no longer handled.
   */
  linkDomains?: string[];
  /**
   * Whether `configure` automatically sends the install event. Default `true`.
   * Set `false` to defer until consent, then call `trackInstall()` manually.
   */
  autoTrackInstall?: boolean;
  /**
   * Gate attribution/tracking behind user consent (GDPR / ePrivacy). Default
   * `true` — **deny-by-default**. While consent is unset or denied the SDK holds
   * the install and drops events, but deep links are still **routed** (`onLink`
   * fires) so the user reaches their destination. Call `setConsent(true)` to
   * release tracking. Set `false` to attribute at init without a consent step.
   */
  requireConsent?: boolean;
  /**
   * Reports each app open (the cold start and every return to the foreground) so
   * retention counts users who come back without a link. At most one request
   * per 15 minutes, only with tracking consent. Default `false`: nothing is sent.
   */
  autoTrackAppOpen?: boolean;
  /**
   * iOS only. How the SDK obtains the deferred-attribution click token from the
   * clipboard. `'pasteButton'` (default) reads it only when the user taps an
   * Apple paste control (no "Allow Paste" alert); `'automatic'` reads the
   * clipboard at install (shows the system "Allow Paste" alert); `'none'` never
   * touches the clipboard at all (no button, no alert) and relies on
   * probabilistic IP matching only. Ignored on Android (which uses the Play
   * Install Referrer).
   */
  clickTokenSource?: LinkTrailClickTokenSource;
  /**
   * React Native-only convenience: when `true` (the default), the wrapper
   * listens to the RN `Linking` API and forwards incoming URLs (including the
   * initial launch URL) to the native SDK, so you don't have to call
   * `handleDeepLink` yourself. Set `false` to forward URLs manually.
   */
  autoHandleLinks?: boolean;
}

/** Where the iOS SDK reads the deferred-attribution click token from. */
export type LinkTrailClickTokenSource = 'pasteButton' | 'automatic' | 'none';

/** SKAdNetwork 4.0+ coarse conversion value bucket (iOS only). */
export type LinkTrailCoarseConversionValue = 'low' | 'medium' | 'high';

/** A subscription returned by the event-listener APIs. */
export interface LinkTrailSubscription {
  remove(): void;
}
