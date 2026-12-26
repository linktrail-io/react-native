/* eslint-env jest */
import { LinkTrailEvents } from '../src/events';

// The list and its order are the contract shared with the native SDKs and the dashboard.
it('has exactly the recommended event names, in order', () => {
  expect(Object.entries(LinkTrailEvents)).toEqual([
    ['signUp', 'sign_up'],
    ['login', 'login'],
    ['tutorialComplete', 'tutorial_complete'],
    ['startTrial', 'start_trial'],
    ['subscribe', 'subscribe'],
    ['purchase', 'purchase'],
    ['addToCart', 'add_to_cart'],
    ['beginCheckout', 'begin_checkout'],
    ['search', 'search'],
    ['share', 'share'],
  ]);
});
