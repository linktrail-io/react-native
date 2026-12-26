/**
 * Recommended event names for `LinkTrail.trackEvent`. They let the LinkTrail
 * dashboard offer ready-made funnels for your app. Guidance only: any other
 * name still works. Same list as the native SDKs' `LinkTrailEvents`.
 */
export const LinkTrailEvents = {
  /** An account is created. */
  signUp: 'sign_up',
  /** A returning user signs in. */
  login: 'login',
  /** Onboarding finished. */
  tutorialComplete: 'tutorial_complete',
  /** A free trial starts. `value` and `currency` are optional (the price after the trial). */
  startTrial: 'start_trial',
  /** A paid subscription starts or a trial converts. Counts as revenue only with `value` and `currency`. */
  subscribe: 'subscribe',
  /** A one-off payment succeeds. Counts as revenue only with `value` and `currency`. */
  purchase: 'purchase',
  /** An item is added to a cart. `value` and `currency` are optional. */
  addToCart: 'add_to_cart',
  /** Checkout starts. `value` and `currency` are optional. */
  beginCheckout: 'begin_checkout',
  /** A search is run. Never send the search text: it can be personal data. */
  search: 'search',
  /** Content is shared. */
  share: 'share',
} as const;
